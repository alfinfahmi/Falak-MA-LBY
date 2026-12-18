import 'tema_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:home_widget/home_widget.dart';
import '../models/kecamatan_model.dart';
import 'lokasi_cache_service.dart';
import 'hijri_service.dart';
import 'hisab_service.dart';
import 'prayer_settings_service.dart';
import '../widgets/kalender_cetak.dart';
import 'libur_nasional.dart';

/// Mengirim data ke 3 widget Android launcher (Jam, Waktu Shalat,
/// Kalender) -- lihat WIDGET_ANDROID.md untuk penjelasan lengkap.
///
/// PENTING soal keterbatasan: widget Android BUKAN tampilan live seperti
/// di dalam aplikasi. Data di sini hanya diperbarui saat aplikasi
/// dibuka/aktif (dipanggil dari initState Home) -- di antara waktu itu,
/// widget menampilkan data TERAKHIR yang tersimpan (statis), sampai
/// aplikasi dibuka lagi ATAU siklus refresh otomatis Android (minimal
/// ~30 menit, diatur di widget-info XML) memicu tampilan ulang data yang
/// sama. Jam WIB pada widget "Jam" dikecualikan dari batasan ini --
/// dirender pakai `TextClock` bawaan Android (native, selalu real-time
/// tanpa perlu Flutter aktif) supaya minimal WIB tetap akurat.
class HomeWidgetSyncService {
  HomeWidgetSyncService._();
  static final instance = HomeWidgetSyncService._();

  static const _namaProviderJam = 'WidgetJamProvider';
  // 15 Des 2026: 7 widget digabung jadi 4 (Jam, Waktu Shalat,
  // Kalender & Hitung Mundur, Kalender Bulan). Waktu Shalat = provider
  // Jadwal (gabungan Waktu Shalat Berikutnya + Jadwal Shalat), Kalender &
  // Hitung Mundur = provider Hitung (gabungan Tanggal Hari Ini), Jam =
  // gabungan Jam WIB & Istiwa' + Jam Istiwa'.
  static const _namaProviderJadwal = 'WidgetJadwalProvider';
  static const _namaProviderKalenderBulan = 'WidgetKalenderBulanProvider';
  static const _namaProviderHitung = 'WidgetHitungProvider';
  // 16 Des 2026: widget ke-5 "Tanggal" (Masehi & Hijriyah format angka).
  static const _namaProviderTanggal = 'WidgetTanggalProvider';
  static const _namaProviderRingkas = 'WidgetRingkasProvider';
  static const _namaProviderDua = 'WidgetDuaKolomProvider';
  static const _semuaProvider = [
    _namaProviderJam, _namaProviderJadwal, _namaProviderHitung, _namaProviderKalenderBulan, _namaProviderTanggal,
    _namaProviderRingkas, _namaProviderDua,
  ];

  static const _namaBulanMasehi = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  static const _namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];
  static String _dua(int n) => n.toString().padLeft(2, '0');


  /// Sinkronkan SEMUA data widget sekaligus -- panggil ini dari Home
  /// setiap kali aplikasi dibuka/lokasi berubah (bukan tiap detik).
  Future<void> sinkronkanSemua({KecamatanModel? lokasi}) async {
    if (kIsWeb) return; // Widget launcher Android/iOS -- tidak relevan di web.
    // Utamakan lokasi kartu waktu shalat Beranda (GPS terkini / markaz
    // pilihan), agar widget sama persis dengan Beranda.
    lokasi ??= LokasiCacheService.instance.lokasiBeranda.value ??
        LokasiCacheService.instance.lokasiCache ??
        await LokasiCacheService.instance.ambilLokasi();
    if (lokasi == null || lokasi.utcOffset == null) return;

    // Data 100 hari ke depan dikirim lebih dulu: widget memakainya untuk
    // memperbarui diri sendiri (waktu shalat berikutnya, tanggal, kalender)
    // tanpa aplikasi dibuka -- lihat PenjadwalWidget di Kotlin.
    await _sinkronHarian(lokasi);
    await _sinkronJam(lokasi);
    await _sinkronShalat(lokasi);
    await _sinkronKalender(lokasi);
    await _sinkronJadwal(lokasi);
    await _sinkronKalenderBulan(lokasi);
  }

  /// "GMT+hh:mm" untuk jam Istiwa' di bujur [lng] dengan equation of
  /// time [eotMenit] (dibulatkan ke menit terdekat).
  @visibleForTesting
  static String zonaIstiwa(double lng, double eotMenit) {
    final total = (lng * 4 + eotMenit).round();
    final a = total.abs();
    return 'GMT${total < 0 ? '-' : '+'}${_dua(a ~/ 60)}:${_dua(a % 60)}';
  }

  /// Warna teks widget jam transparan ("#RRGGBB"), default putih.
  Future<String> warnaWidgetJam() async {
    if (kIsWeb) return '#FFFFFF';
    try {
      return await HomeWidget.getWidgetData<String>('widget_jam_warna', defaultValue: '#FFFFFF') ?? '#FFFFFF';
    } catch (_) {
      return '#FFFFFF';
    }
  }

  Future<void> simpanWarnaWidgetJam(String hex) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>('widget_jam_warna', hex);
      await _perbaruiWidgetBerlatar();
    } catch (_) {}
  }

  /// Latar widget berlatar (Waktu Shalat, Tanggal, Jadwal, Kalender Bulan):
  /// mode 'terang'/'gelap' dan opak 0..100 (0 = transparan). 15 Des 2026.
  Future<(String, int)> latarWidget() async {
    if (kIsWeb) return ('terang', 0);
    try {
      final m = await HomeWidget.getWidgetData<String>('widget_latar', defaultValue: 'terang') ?? 'terang';
      final o = int.tryParse(await HomeWidget.getWidgetData<String>('widget_latar_opak', defaultValue: '0') ?? '0') ?? 0;
      return (m, o);
    } catch (_) {
      return ('terang', 0);
    }
  }

  Future<void> simpanLatarWidget(String mode, int opak) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>('widget_latar', mode);
      await HomeWidget.saveWidgetData<String>('widget_latar_opak', '$opak');
      await _perbaruiWidgetBerlatar();
    } catch (_) {}
  }

  Future<void> _perbaruiWidgetBerlatar() async {
    for (final n in _semuaProvider) {
      await HomeWidget.updateWidget(androidName: n);
    }
  }

  /// Tanggal yang tampil di widget jam transparan: 'masehi', 'hijriah',
  /// atau 'keduanya' (permintaan alfin 8 Des 2026). Default keduanya.
  Future<String> tanggalWidgetJam() async {
    if (kIsWeb) return 'keduanya';
    try {
      return await HomeWidget.getWidgetData<String>('widget_jam_tanggal', defaultValue: 'keduanya') ?? 'keduanya';
    } catch (_) {
      return 'keduanya';
    }
  }

  Future<void> simpanTanggalWidgetJam(String mode) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>('widget_jam_tanggal', mode);
      await HomeWidget.updateWidget(androidName: _namaProviderJam);
      await HomeWidget.updateWidget(androidName: _namaProviderHitung);
    } catch (_) {}
  }

  /// Format jam widget Jam: WIB dan Istiwa' masing-masing mengikuti
  /// pengaturan 12/24 jamnya sendiri di Beranda (15 Des 2026).
  Future<void> simpanFormatJamWidget(bool format24, {bool? format24Istiwa}) async {
    if (kIsWeb) return;
    try {
      await HomeWidget.saveWidgetData<String>('widget_format_24', format24 ? '1' : '0');
      await HomeWidget.saveWidgetData<String>(
          'widget_format_24_istiwa', (format24Istiwa ?? TemaService.instance.format24JamIstiwa.value) ? '1' : '0');
      await HomeWidget.updateWidget(androidName: _namaProviderJam);
      await HomeWidget.updateWidget(androidName: _namaProviderJadwal);
    } catch (_) {}
  }

  Future<void> _sinkronJam(KecamatanModel lokasi) async {
    // Kirim OFFSET (menit) dari WIB/WITA/WIT ke Istiwa', BUKAN jam
    // Istiwa' itu sendiri -- offset ini berubah SANGAT lambat (orde
    // menit per hari, akibat equation of time), jadi tetap akurat
    // dipakai native Kotlin untuk hitung "WIB sekarang + offset" kapan
    // pun widget itu di-refresh Android, tanpa perlu Flutter aktif.
    // E harian dari rumus pukul 12.00 waktu daerah (sama dgn Beranda &
    // tabel waktu shalat). TextClock widget hanya bisa zona per menit,
    // jadi di widget selisihnya dibulatkan ke menit terdekat.
    final now = DateTime.now();
    final eot = HisabService.perataWaktuMenit(now, lokasi.utcOffset!);
    final offsetMenit = eot + (lokasi.lng / 15 - lokasi.utcOffset!) * 60;

    await HomeWidget.saveWidgetData<String>('jam_istiwa_offset_menit', offsetMenit.toString());
    await HomeWidget.saveWidgetData<String>('jam_lokasi_label', lokasi.kecamatan);
    await HomeWidget.saveWidgetData<String>(
        'widget_format_24', TemaService.instance.format24Jam.value ? '1' : '0');
    await HomeWidget.saveWidgetData<String>(
        'widget_format_24_istiwa', TemaService.instance.format24JamIstiwa.value ? '1' : '0');
    // Zona waktu Istiwa' untuk TextClock widget: UTC + bujur x 4 menit +
    // equation of time, dibulatkan ke menit (format "GMT+hh:mm").
    await HomeWidget.saveWidgetData<String>('istiwa_tz', zonaIstiwa(lokasi.lng, eot));
    await HomeWidget.updateWidget(androidName: _namaProviderJam);
    await HomeWidget.updateWidget(androidName: _namaProviderHitung);
    await HomeWidget.updateWidget(androidName: _namaProviderJadwal);
  }

  final _prayerSettings = PrayerSettingsService();

  Future<void> _sinkronShalat(KecamatanModel lokasi) async {
    try {
      final ihtiyath = await _prayerSettings.getIhtiyath();
      final sudutIsya = await _prayerSettings.getSudutIsya();
      final sudutSubuh = await _prayerSettings.getSudutSubuh();

      final hasil = HisabService.hitung(
        tanggal: DateTime.now(),
        lat: lokasi.lat, lng: lokasi.lng,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        utcOffset: lokasi.utcOffset!,
        sudutIsya: sudutIsya, sudutSubuh: sudutSubuh,
        ihtiyathMenit: ihtiyath,
      );
      final now = DateTime.now();
      final berikutnya = hasil.firstWhere(
        (e) => now.isBefore(e.waktuDaerah),
        orElse: () => hasil.last,
      );
      final jamStr = '${berikutnya.waktuDaerah.hour.toString().padLeft(2, '0')}:${berikutnya.waktuDaerah.minute.toString().padLeft(2, '0')}';

      await HomeWidget.saveWidgetData<String>('shalat_nama', berikutnya.nama);
      await HomeWidget.saveWidgetData<String>('shalat_jam', jamStr);
      await HomeWidget.saveWidgetData<String>('shalat_lokasi_label', lokasi.kecamatan);
      await HomeWidget.saveWidgetData<String>('shalat_zona', lokasi.zonaWaktu ?? 'WIB');
      await HomeWidget.updateWidget(androidName: _namaProviderJadwal);
    } catch (_) {
      // Diamkan -- widget tetap tampilkan data lama kalau hitung gagal.
    }
  }

  Future<void> _sinkronKalender(KecamatanModel lokasi) async {
    try {
      final hijri = HijriService.instance.konversi(
        DateTime.now(),
        lat: lokasi.lat, lng: lokasi.lng,
        utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
      );
      final pasaran = HijriService.hitungPasaran(DateTime.now());
      final now = DateTime.now();

      await HomeWidget.saveWidgetData<String>('kal_tanggal_masehi', '${now.day}/${now.month}/${now.year}');
      // Widget "Tanggal Hari Ini" gaya cetak (7 Des 2026): kotak hari
      // berwarna (Ahad merah, Jumat hijau) + angka besar.
      await HomeWidget.saveWidgetData<String>('kal_hari', _namaHari[now.weekday - 1]);
      await HomeWidget.saveWidgetData<String>('kal_angka', '${now.day}');
      await HomeWidget.saveWidgetData<String>('kal_bulan_tahun', '${_namaBulanMasehi[now.month - 1]} ${now.year}');
      // Libur nasional ikut merah seperti Ahad.
      await HomeWidget.saveWidgetData<String>('kal_jenis', (now.weekday == 7 || LiburNasional.tanggalMerah(now)) ? 'a' : (now.weekday == 5 ? 'j' : 'n'));
      await HomeWidget.saveWidgetData<String>('kal_tanggal_hijri', '${hijri.hari} ${hijri.namaBulanH} ${hijri.tahunH} H');
      await HomeWidget.saveWidgetData<String>('kal_pasaran', pasaran);
      await HomeWidget.updateWidget(androidName: _namaProviderHitung);
    } catch (_) {
      // Diamkan -- widget tetap tampilkan data lama kalau hitung gagal.
    }
  }

  /// Widget "Jadwal Shalat" -- daftar 8 waktu hari ini (Imsak s.d. Isya').
  /// Dikirim sebagai satu teks "Nama|HH:mm;Nama|HH:mm;..." supaya Kotlin
  /// cukup memecahnya, tanpa perlu tahu jumlah/urutan entri.
  Future<void> _sinkronJadwal(KecamatanModel lokasi) async {
    try {
      final ihtiyath = await _prayerSettings.getIhtiyath();
      final sudutIsya = await _prayerSettings.getSudutIsya();
      final sudutSubuh = await _prayerSettings.getSudutSubuh();
      final now = DateTime.now();
      final hasil = HisabService.hitung(
        tanggal: now,
        lat: lokasi.lat, lng: lokasi.lng,
        elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        utcOffset: lokasi.utcOffset!,
        sudutIsya: sudutIsya, sudutSubuh: sudutSubuh,
        ihtiyathMenit: ihtiyath,
      );
      final data = hasil
          .map((e) => '${e.nama}|${_dua(e.waktuDaerah.hour)}:${_dua(e.waktuDaerah.minute)}')
          .join(';');

      final hijri = HijriService.instance.konversi(
        now,
        lat: lokasi.lat, lng: lokasi.lng,
        utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
      );
      final tanggalLabel = '${_namaHari[now.weekday - 1]}, ${now.day} ${_namaBulanMasehi[now.month - 1].substring(0, 3)} '
          '${now.year} / ${hijri.hari} ${hijri.namaBulanH} ${hijri.tahunH}';

      await HomeWidget.saveWidgetData<String>('jadwal_data', data);
      await HomeWidget.saveWidgetData<String>('jadwal_tanggal', tanggalLabel);
      await HomeWidget.saveWidgetData<String>('jadwal_ymd', '${now.year}-${_dua(now.month)}-${_dua(now.day)}');
      await HomeWidget.saveWidgetData<String>('jadwal_lokasi', lokasi.kecamatan);
      await HomeWidget.saveWidgetData<String>('jadwal_zona', lokasi.zonaWaktu ?? 'WIB');
      await HomeWidget.updateWidget(androidName: _namaProviderJadwal);
    } catch (_) {
      // Diamkan -- widget tetap tampilkan data lama kalau hitung gagal.
    }
  }

  /// Widget "Kalender Bulan Ini" -- kisi 6x7 (Ahad di kolom pertama, sama
  /// seperti kalender di Home): tanggal Masehi + tanggal Hijriah kecil.
  /// Tiap sel dikirim "masehi,hijri,jenis,pasaran" (hijri dalam angka
  /// Arab; jenis: a=Ahad/libur nasional, j=Jumat, n=biasa; sel kosong = ",,"), 42 sel
  /// dipisah ";".
  /// Satu baris per hari: "yyyy-mm-dd#hariH#namaBulanH#tahunH#Nama|HH:mm;...#libur"
  /// untuk hari ini s.d. [hariHarian]-1 hari ke depan (kunci `harian_data`).
  /// Kolom terakhir = nama hari libur nasional / cuti bersama (boleh kosong).
  @visibleForTesting
  static String barisHarian(DateTime tanggal, TanggalHijriah h, List<WaktuShalatEntry> jadwal) {
    final libur = LiburNasional.pada(tanggal)?.label.replaceAll(RegExp(r'[#\n;|]'), ' ') ?? '';
    return '${tanggal.year}-${_dua(tanggal.month)}-${_dua(tanggal.day)}#${h.hari}#${h.namaBulanH}#${h.tahunH}#'
        '${jadwal.map((e) => '${e.nama}|${_dua(e.waktuDaerah.hour)}:${_dua(e.waktuDaerah.minute)}').join(';')}#$libur';
  }

  /// Jumlah hari data widget (18 Des 2026: 35 -> 100 hari, agar widget
  /// tetap benar lebih dari 3 bulan walau aplikasi tidak dibuka).
  static const hariHarian = 100;

  Future<void> _sinkronHarian(KecamatanModel lokasi) async {
    try {
      final ihtiyath = await _prayerSettings.getIhtiyath();
      final sudutIsya = await _prayerSettings.getSudutIsya();
      final sudutSubuh = await _prayerSettings.getSudutSubuh();
      final now = DateTime.now();
      final baris = <String>[];
      for (var i = 0; i < hariHarian; i++) {
        final t = DateTime(now.year, now.month, now.day + i);
        final jadwal = HisabService.hitung(
          tanggal: t,
          lat: lokasi.lat, lng: lokasi.lng,
          elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
          utcOffset: lokasi.utcOffset!,
          sudutIsya: sudutIsya, sudutSubuh: sudutSubuh,
          ihtiyathMenit: ihtiyath,
        );
        final h = HijriService.instance.konversi(
          t,
          lat: lokasi.lat, lng: lokasi.lng,
          utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        );
        baris.add(barisHarian(t, h, jadwal));
      }
      await HomeWidget.saveWidgetData<String>('harian_data', baris.join('\n'));
      await HomeWidget.saveWidgetData<String>('harian_lokasi', lokasi.kecamatan);
      await HomeWidget.saveWidgetData<String>('harian_zona', lokasi.zonaWaktu ?? 'WIB');
      await HomeWidget.updateWidget(androidName: _namaProviderTanggal);
      await HomeWidget.updateWidget(androidName: _namaProviderRingkas);
      await HomeWidget.updateWidget(androidName: _namaProviderDua);
    } catch (_) {}
  }

  Future<void> _sinkronKalenderBulan(KecamatanModel lokasi) async {
    final now = DateTime.now();
    // Bulan ini DAN bulan depan, disimpan per bulan ("kalbln_yyyymm"),
    // supaya saat ganti bulan widget langsung memakai data bulan baru.
    for (final bulan in [DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1)]) {
      await _sinkronSatuBulan(lokasi, bulan, utama: bulan.month == now.month);
    }
    await HomeWidget.updateWidget(androidName: _namaProviderKalenderBulan);
  }

  Future<void> _sinkronSatuBulan(KecamatanModel lokasi, DateTime bulan, {required bool utama}) async {
    try {
      final now = utama ? DateTime.now() : bulan;
      final hari1 = DateTime(now.year, now.month, 1);
      final jumlahHari = DateTime(now.year, now.month + 1, 0).day;
      final offsetAwal = hari1.weekday % 7; // Ahad = kolom 0
      final sel = <String>[];
      String? bulanHAwal, bulanHAkhir;
      int? tahunHAwal, tahunHAkhir;
      for (int i = 0; i < 42; i++) {
        final tgl = i - offsetAwal + 1;
        if (tgl < 1 || tgl > jumlahHari) {
          sel.add(',,');
          continue;
        }
        final tanggal = DateTime(now.year, now.month, tgl);
        final h = HijriService.instance.konversi(
          tanggal,
          lat: lokasi.lat, lng: lokasi.lng,
          utcOffset: lokasi.utcOffset!, elevasiM: (lokasi.elevasiM ?? 0).toDouble(),
        );
        bulanHAwal ??= h.namaBulanH;
        tahunHAwal ??= h.tahunH;
        bulanHAkhir = h.namaBulanH;
        tahunHAkhir = h.tahunH;
        // Libur nasional = merah seperti Ahad (jenis 'a').
        final jenis = (tanggal.weekday == 7 || LiburNasional.tanggalMerah(tanggal)) ? 'a' : (tanggal.weekday == 5 ? 'j' : 'n');
        sel.add('$tgl,${KalenderCetak.angkaArab(h.hari)},$jenis,${HijriService.hitungPasaran(tanggal)}');
      }
      final jumlahBaris = ((offsetAwal + jumlahHari) / 7).ceil();
      final subJudul = bulanHAwal == bulanHAkhir
          ? '$bulanHAwal $tahunHAwal H'
          : (tahunHAwal == tahunHAkhir
              ? '$bulanHAwal - $bulanHAkhir $tahunHAkhir H'
              : '$bulanHAwal $tahunHAwal - $bulanHAkhir $tahunHAkhir H');

      final judul = '${_namaBulanMasehi[now.month - 1]} ${now.year}';
      // Pemisah \u001F (unit separator) -- tidak muncul di teks mana pun.
      await HomeWidget.saveWidgetData<String>(
        'kalbln_${now.year}${_dua(now.month)}',
        [judul, subJudul, sel.join(';'), '$jumlahBaris', '$offsetAwal'].join('\u001F'),
      );
      if (utama) {
        await HomeWidget.saveWidgetData<String>('kalbln_judul', judul);
        await HomeWidget.saveWidgetData<String>('kalbln_sub', subJudul);
        await HomeWidget.saveWidgetData<String>('kalbln_sel', sel.join(';'));
        await HomeWidget.saveWidgetData<String>('kalbln_hari_ini', '${offsetAwal + now.day - 1}');
        await HomeWidget.saveWidgetData<String>('kalbln_baris', '$jumlahBaris');
      }
    } catch (_) {
      // Diamkan -- widget tetap tampilkan data lama kalau hitung gagal.
    }
  }
}
