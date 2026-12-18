import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/kecamatan_model.dart';
import 'adzan_notification_service.dart';
import 'hijri_service.dart';
import 'kegiatan_service.dart';
import 'lokasi_cache_service.dart';

/// Pengingat puasa sunnah & hari besar Islam (18 Des 2026, permintaan
/// alfin). Opsional: bawaan MATI sampai pengguna menyalakannya.
///
/// Tanggal Hijriah diambil dari [HijriService] (kalender aplikasi, metode
/// & kriteria aktif, lokasi Beranda), jadi PERKIRAAN hisab: awal Ramadhan,
/// Syawal dan Dzulhijjah tetap mengikuti penetapan resmi (sidang isbat).
///
/// Pengingat utama berbunyi MALAM SEBELUMNYA (bawaan 20.00), karena malam
/// mendahului siang dalam penanggalan Hijriah dan niat puasa dipasang
/// malam hari. Pilihan tambahan: pengingat sahur untuk puasa.

/// Jenis acara.
enum JenisAcara { puasa, hariBesar }

/// Satu pilihan pengingat yang bisa dinyalakan/dimatikan pengguna.
class PilihanPengingat {
  final String kunci;
  final String nama;
  final String keterangan;
  final JenisAcara jenis;
  final bool bawaan;
  const PilihanPengingat(this.kunci, this.nama, this.keterangan, this.jenis, {this.bawaan = true});
}

/// Satu acara pada satu tanggal.
class AcaraIbadah {
  final String kunci; // kunci PilihanPengingat
  final String nama; // mis. "Puasa Arafah"
  final JenisAcara jenis;
  const AcaraIbadah(this.kunci, this.nama, this.jenis);
}

/// Satu notifikasi yang akan dijadwalkan.
class PengingatTerjadwal {
  final int id;
  final DateTime waktu; // waktu lokal HP
  final DateTime tanggalAcara;
  final String judul;
  final String isi;
  final bool sahur;
  const PengingatTerjadwal(this.id, this.waktu, this.tanggalAcara, this.judul, this.isi, {this.sahur = false});
}

class PengingatIbadahService {
  PengingatIbadahService._();
  static final instance = PengingatIbadahService._();

  static const daftarPilihan = <PilihanPengingat>[
    // ---- Puasa sunnah ----
    PilihanPengingat('senin_kamis', 'Puasa Senin & Kamis', 'Setiap Ahad malam & Rabu malam', JenisAcara.puasa,
        bawaan: false),
    PilihanPengingat('ayyamul_bidh', 'Puasa Ayyamul Bidh', 'Tanggal 13, 14, 15 tiap bulan Hijriah', JenisAcara.puasa),
    PilihanPengingat('tasua_asyura', "Puasa Tasu'a & Asyura", '9 & 10 Muharram', JenisAcara.puasa),
    PilihanPengingat('syawal', 'Puasa 6 hari Syawal', 'Mulai 2 Syawal', JenisAcara.puasa),
    PilihanPengingat('awal_dzulhijjah', 'Puasa awal Dzulhijjah', '1 s.d. 7 Dzulhijjah', JenisAcara.puasa,
        bawaan: false),
    PilihanPengingat('tarwiyah_arafah', 'Puasa Tarwiyah & Arafah', '8 & 9 Dzulhijjah', JenisAcara.puasa),
    // ---- Hari besar ----
    PilihanPengingat('tahun_baru', 'Tahun Baru Islam', '1 Muharram', JenisAcara.hariBesar),
    PilihanPengingat('maulid', 'Maulid Nabi Muhammad SAW', '12 Rabiul Awwal', JenisAcara.hariBesar),
    PilihanPengingat('isra_miraj', "Isra' Mi'raj", '27 Rajab', JenisAcara.hariBesar),
    PilihanPengingat('nisfu_syaban', "Malam Nisfu Sya'ban", "Malam 15 Sya'ban", JenisAcara.hariBesar),
    PilihanPengingat('ramadhan', 'Awal Ramadhan', '1 Ramadhan', JenisAcara.hariBesar),
    PilihanPengingat('nuzulul_quran', "Nuzulul Qur'an", '17 Ramadhan', JenisAcara.hariBesar),
    PilihanPengingat('lailatul_qadar', '10 malam terakhir Ramadhan', 'Mulai malam 21 Ramadhan', JenisAcara.hariBesar),
    PilihanPengingat('idul_fitri', 'Idul Fitri', '1 Syawal', JenisAcara.hariBesar),
    PilihanPengingat('idul_adha', 'Idul Adha & hari tasyrik', '10 Dzulhijjah (tasyrik 11-13: haram puasa)',
        JenisAcara.hariBesar),
  ];

  /// Acara pada satu hari (aturan murni, tanpa pengaturan pengguna).
  ///
  /// [weekday] mengikuti DateTime (1 = Senin ... 7 = Ahad).
  /// Hari yang HARAM berpuasa (1 Syawal, 10-13 Dzulhijjah) dan bulan
  /// Ramadhan (puasa wajib) tidak diberi pengingat puasa sunnah.
  static List<AcaraIbadah> acaraPada({required int hari, required int bulanH, required int weekday}) {
    final hasil = <AcaraIbadah>[];
    void p(String k, String nama) => hasil.add(AcaraIbadah(k, nama, JenisAcara.puasa));
    void h(String k, String nama) => hasil.add(AcaraIbadah(k, nama, JenisAcara.hariBesar));

    final haramPuasa = (bulanH == 10 && hari == 1) || (bulanH == 12 && hari >= 10 && hari <= 13);
    final ramadhan = bulanH == 9;

    if (!haramPuasa && !ramadhan) {
      if (bulanH == 1 && hari == 9) p('tasua_asyura', "Puasa Tasu'a");
      if (bulanH == 1 && hari == 10) p('tasua_asyura', 'Puasa Asyura');
      if (bulanH == 12 && hari >= 1 && hari <= 7) p('awal_dzulhijjah', 'Puasa awal Dzulhijjah (hari ke-$hari)');
      if (bulanH == 12 && hari == 8) p('tarwiyah_arafah', 'Puasa Tarwiyah');
      if (bulanH == 12 && hari == 9) p('tarwiyah_arafah', 'Puasa Arafah');
      if (bulanH == 10 && hari == 2) p('syawal', 'Mulai puasa 6 hari Syawal');
      if (hari >= 13 && hari <= 15) p('ayyamul_bidh', 'Puasa Ayyamul Bidh (tanggal $hari)');
      if (weekday == DateTime.monday) p('senin_kamis', 'Puasa Senin');
      if (weekday == DateTime.thursday) p('senin_kamis', 'Puasa Kamis');
    }

    if (bulanH == 1 && hari == 1) h('tahun_baru', 'Tahun Baru Islam');
    if (bulanH == 3 && hari == 12) h('maulid', 'Maulid Nabi Muhammad SAW');
    if (bulanH == 7 && hari == 27) h('isra_miraj', "Isra' Mi'raj Nabi Muhammad SAW");
    if (bulanH == 8 && hari == 15) h('nisfu_syaban', "Nisfu Sya'ban (malam ini malam nisfu)");
    if (bulanH == 9 && hari == 1) h('ramadhan', 'Awal Ramadhan (mulai puasa wajib)');
    if (bulanH == 9 && hari == 17) h('nuzulul_quran', "Nuzulul Qur'an");
    if (bulanH == 9 && hari == 21) h('lailatul_qadar', 'Mulai 10 malam terakhir Ramadhan (malam ini malam 21)');
    if (bulanH == 10 && hari == 1) h('idul_fitri', 'Idul Fitri (malam takbiran)');
    if (bulanH == 12 && hari == 10) h('idul_adha', 'Idul Adha (malam takbiran)');
    if (bulanH == 12 && hari == 11) h('idul_adha', 'Hari tasyrik, haram berpuasa');
    return hasil;
  }

  /// Bulan yang awalnya ditetapkan resmi lewat sidang isbat.
  static bool _perluIsbat(int hari, int bulanH) =>
      (bulanH == 9 && hari == 1) || (bulanH == 10 && hari <= 2) || (bulanH == 12 && hari >= 8 && hari <= 11);

  // ---------------- Pengaturan ----------------

  static const _boxName = 'pengingat_ibadah';
  static const _keyAktif = 'aktif';
  static const _keyJamMalam = 'jam_malam'; // menit sejak 00.00
  static const _keySahur = 'sahur';
  static const _keyJamSahur = 'jam_sahur';

  Future<Box> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox(_boxName);
    return Hive.box(_boxName);
  }

  Future<bool> isAktif() async => (await _box()).get(_keyAktif, defaultValue: false) as bool;
  Future<int> getJamMalam() async => (await _box()).get(_keyJamMalam, defaultValue: 20 * 60) as int;
  Future<bool> isSahur() async => (await _box()).get(_keySahur, defaultValue: false) as bool;
  Future<int> getJamSahur() async => (await _box()).get(_keyJamSahur, defaultValue: 3 * 60) as int;
  Future<bool> isPilihanAktif(PilihanPengingat p) async =>
      (await _box()).get('p_${p.kunci}', defaultValue: p.bawaan) as bool;

  Future<void> setJamMalam(int menit) async => (await _box()).put(_keyJamMalam, menit);
  Future<void> setSahur(bool v) async => (await _box()).put(_keySahur, v);
  Future<void> setJamSahur(int menit) async => (await _box()).put(_keyJamSahur, menit);
  Future<void> setPilihan(PilihanPengingat p, bool v) async => (await _box()).put('p_${p.kunci}', v);

  /// Nyalakan (minta izin notifikasi dulu). Mengembalikan false bila izin
  /// ditolak.
  Future<bool> aktifkan() async {
    if (kIsWeb) return false;
    final izin = await KegiatanService.instance.mintaIzin();
    if (!izin) return false;
    await (await _box()).put(_keyAktif, true);
    await jadwalkanUlang();
    return true;
  }

  Future<void> matikan() async {
    await (await _box()).put(_keyAktif, false);
    await _batalkanSemua();
  }

  // ---------------- Penjadwalan ----------------

  /// Rentang id notifikasi khusus fitur ini: di atas id kegiatan
  /// (1.000.000.000-1.999.999.999) dan di luar id adzan (< 1.000.000.000).
  static const idAwal = 2100000000;
  static const _idAkhir = 2100010000;
  static const jumlahHari = 60;

  final _plugin = FlutterLocalNotificationsPlugin();
  KecamatanModel? _lokasiTerakhir;

  static String _dua(int n) => n.toString().padLeft(2, '0');
  static const _namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];

  /// Susun daftar pengingat [jumlahHari] hari ke depan (juga dipakai
  /// pratinjau di layar pengaturan).
  Future<List<PengingatTerjadwal>> susunJadwal(KecamatanModel lokasi, {int hari = jumlahHari}) async {
    if (lokasi.utcOffset == null) return const [];
    final aktif = <String>{
      for (final p in daftarPilihan)
        if (await isPilihanAktif(p)) p.kunci
    };
    if (aktif.isEmpty) return const [];
    final jamMalam = await getJamMalam();
    final sahur = await isSahur();
    final jamSahur = await getJamSahur();
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final hasil = <PengingatTerjadwal>[];

    TanggalHijriah? acuan;
    var dAcuan = 0;
    for (var d = 0; d <= hari; d++) {
      final tgl = DateTime(hariIni.year, hariIni.month, hariIni.day + d);
      // Hemat hitungan: di tengah bulan cukup tambah hari dari tanggal
      // acuan; konversi penuh hanya menjelang pergantian bulan (>= 29).
      if (acuan == null || acuan.hari + (d - dAcuan) >= 29) {
        acuan = HijriService.instance.konversi(tgl,
            lat: lokasi.lat, lng: lokasi.lng, utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble());
        dAcuan = d;
      }
      final h = (hari: acuan.hari + (d - dAcuan), bulanH: acuan.bulanH, tahunH: acuan.tahunH, namaBulanH: acuan.namaBulanH);
      if (d == 0) continue; // pengingat untuk hari ini sudah lewat malamnya

      final acara = acaraPada(hari: h.hari, bulanH: h.bulanH, weekday: tgl.weekday)
          .where((a) => aktif.contains(a.kunci))
          .toList();
      if (acara.isEmpty) continue;

      final tglLabel = '${_namaHari[tgl.weekday - 1]}, ${h.hari} ${h.namaBulanH} ${h.tahunH} H '
          '(${tgl.day}/${tgl.month}/${tgl.year})';
      final isbat = _perluIsbat(h.hari, h.bulanH)
          ? ' Tanggal ini perkiraan hisab, ikuti penetapan resmi (sidang isbat).'
          : '';
      final puasa = acara.where((a) => a.jenis == JenisAcara.puasa).map((a) => a.nama).toList();
      final besar = acara.where((a) => a.jenis == JenisAcara.hariBesar).map((a) => a.nama).toList();

      final judul = 'Besok: ${(puasa.isNotEmpty ? puasa : besar).join(' & ')}';
      final semua = [...puasa, ...besar].join(', ');
      final isi = puasa.isNotEmpty
          ? 'Besok $tglLabel: $semua. Jangan lupa niat & sahur.$isbat'
          : 'Besok $tglLabel: $semua.$isbat';

      final malam = DateTime(tgl.year, tgl.month, tgl.day - 1, jamMalam ~/ 60, jamMalam % 60);
      if (malam.isAfter(now)) hasil.add(PengingatTerjadwal(idAwal + d * 2, malam, tgl, judul, isi));

      if (sahur && puasa.isNotEmpty) {
        final waktuSahur = DateTime(tgl.year, tgl.month, tgl.day, jamSahur ~/ 60, jamSahur % 60);
        if (waktuSahur.isAfter(now)) {
          hasil.add(PengingatTerjadwal(idAwal + d * 2 + 1, waktuSahur, tgl, 'Waktunya sahur: ${puasa.join(' & ')}',
              'Hari ini $tglLabel: ${puasa.join(', ')}.$isbat',
              sahur: true));
        }
      }
    }
    hasil.sort((a, b) => a.waktu.compareTo(b.waktu));
    return hasil;
  }

  Future<void> _batalkanSemua() async {
    if (kIsWeb) return;
    try {
      await AdzanNotificationService.instance.initialize();
      final tertunda = await _plugin.pendingNotificationRequests();
      for (final p in tertunda) {
        if (p.id >= idAwal && p.id < _idAkhir) await _plugin.cancel(p.id);
      }
    } catch (_) {}
  }

  /// Jadwalkan ulang semua pengingat (no-op bila fitur mati). Dipanggil
  /// setiap Beranda menghitung waktu shalat dan setiap pengaturan diubah.
  Future<void> jadwalkan(KecamatanModel lokasi) async {
    _lokasiTerakhir = lokasi;
    if (kIsWeb) return;
    if (!await isAktif()) return;
    await AdzanNotificationService.instance.initialize();
    await _batalkanSemua();
    var jadwal = await susunJadwal(lokasi);
    // iPhone membatasi 64 notifikasi tertunda untuk seluruh aplikasi.
    if (defaultTargetPlatform == TargetPlatform.iOS && jadwal.length > 12) jadwal = jadwal.sublist(0, 12);

    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final bolehTepat = await android?.canScheduleExactNotifications() ?? true;
    for (final j in jadwal) {
      try {
        await _plugin.zonedSchedule(
          j.id,
          j.judul,
          j.isi,
          tz.TZDateTime.from(j.waktu, tz.local),
          NotificationDetails(
            android: AndroidNotificationDetails(
              'pengingat_ibadah',
              'Pengingat Puasa Sunnah & Hari Besar',
              channelDescription: 'Pengingat puasa sunnah dan hari besar Islam',
              importance: Importance.high,
              priority: Priority.high,
              category: AndroidNotificationCategory.reminder,
              styleInformation: BigTextStyleInformation(j.isi),
            ),
            iOS: const DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
          ),
          androidScheduleMode:
              bolehTepat ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        // Satu jadwal gagal tidak menggagalkan yang lain.
      }
    }
  }

  KecamatanModel? get lokasiTerakhir => _lokasiTerakhir ?? LokasiCacheService.instance.lokasiBeranda.value;

  Future<void> jadwalkanUlang() async {
    final l = lokasiTerakhir;
    if (l != null) await jadwalkan(l);
  }

  /// Notifikasi contoh, langsung tampil.
  Future<void> uji() async {
    if (kIsWeb) return;
    await AdzanNotificationService.instance.initialize();
    await _plugin.show(
      idAwal + 9999,
      'Contoh: Besok Puasa Ayyamul Bidh',
      'Begini tampilan pengingat puasa sunnah & hari besar Islam.',
      const NotificationDetails(
        android: AndroidNotificationDetails('pengingat_ibadah', 'Pengingat Puasa Sunnah & Hari Besar',
            channelDescription: 'Pengingat puasa sunnah dan hari besar Islam',
            importance: Importance.high, priority: Priority.high),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      ),
    );
  }

  static String formatJam(int menit) => '${_dua(menit ~/ 60)}.${_dua(menit % 60)}';
}
