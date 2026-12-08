import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:home_widget/home_widget.dart';
import '../models/kecamatan_model.dart';
import 'lokasi_cache_service.dart';
import 'hijri_service.dart';
import 'hisab_service.dart';
import 'prayer_settings_service.dart';
import '../widgets/kalender_cetak.dart';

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
  static const _namaProviderShalat = 'WidgetShalatProvider';
  static const _namaProviderKalender = 'WidgetKalenderProvider';
  // Dua widget tambahan (koreksi pengguna: pilihan widget seperti aplikasi
  // lain -- jadwal shalat lengkap & kalender bulanan).
  static const _namaProviderJadwal = 'WidgetJadwalProvider';
  static const _namaProviderKalenderBulan = 'WidgetKalenderBulanProvider';
  static const _namaProviderIstiwa = 'WidgetIstiwaProvider';

  static const _namaBulanMasehi = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];
  static const _namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];
  static String _dua(int n) => n.toString().padLeft(2, '0');

  static double _sind(double x) => sin(x * pi / 180);
  static double _cosd(double x) => cos(x * pi / 180);
  static double _tand(double x) => tan(x * pi / 180);

  static double _julianDay(DateTime utc) {
    final y = utc.year, m = utc.month;
    final d = utc.day + (utc.hour + utc.minute / 60 + utc.second / 3600) / 24;
    int yy = y, mm = m;
    if (mm <= 2) { yy -= 1; mm += 12; }
    final a = (yy / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (yy + 4716)).floor() + (30.6001 * (mm + 1)).floor() + d + b - 1524.5;
  }

  /// Equation of time (menit) -- rumus sama yang sudah tervalidasi di
  /// seluruh aplikasi (lihat waktu_clock_widget.dart untuk penjelasan).
  static double _equationOfTimeMenit(double jd) {
    final t = (jd - 2451545.0) / 36525.0;
    final l0 = (280.46646 + 36000.76983 * t + 0.0003032 * t * t) % 360;
    final m = (357.52911 + 35999.05029 * t - 0.0001537 * t * t) % 360;
    final eps0 = 23 + (26 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60) / 60;
    final e = 0.016708634 - 0.000042037 * t - 0.0000001267 * t * t;
    final y = pow(_tand(eps0 / 2), 2).toDouble();
    final eot = y * _sind(2 * l0) -
        2 * e * _sind(m) +
        4 * e * y * _sind(m) * _cosd(2 * l0) -
        0.5 * y * y * _sind(4 * l0) -
        1.25 * e * e * _sind(2 * m);
    return eot * 180 / pi * 4;
  }

  /// Sinkronkan SEMUA data widget sekaligus -- panggil ini dari Home
  /// setiap kali aplikasi dibuka/lokasi berubah (bukan tiap detik).
  Future<void> sinkronkanSemua() async {
    if (kIsWeb) return; // Widget launcher Android/iOS -- tidak relevan di web.
    final lokasi = LokasiCacheService.instance.lokasiCache ?? await LokasiCacheService.instance.ambilLokasi();
    if (lokasi == null || lokasi.utcOffset == null) return;

    // Data 35 hari ke depan dikirim lebih dulu: widget memakainya untuk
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
      await HomeWidget.updateWidget(androidName: _namaProviderJam);
      await HomeWidget.updateWidget(androidName: _namaProviderIstiwa);
    } catch (_) {}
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
      await HomeWidget.updateWidget(androidName: _namaProviderIstiwa);
    } catch (_) {}
  }

  Future<void> _sinkronJam(KecamatanModel lokasi) async {
    // Kirim OFFSET (menit) dari WIB/WITA/WIT ke Istiwa', BUKAN jam
    // Istiwa' itu sendiri -- offset ini berubah SANGAT lambat (orde
    // menit per hari, akibat equation of time), jadi tetap akurat
    // dipakai native Kotlin untuk hitung "WIB sekarang + offset" kapan
    // pun widget itu di-refresh Android, tanpa perlu Flutter aktif.
    final now = DateTime.now();
    final jd = _julianDay(now.toUtc());
    final eot = _equationOfTimeMenit(jd);
    final offsetMenit = eot + (lokasi.lng / 15 - lokasi.utcOffset!) * 60;

    await HomeWidget.saveWidgetData<String>('jam_istiwa_offset_menit', offsetMenit.toString());
    await HomeWidget.saveWidgetData<String>('jam_lokasi_label', lokasi.kecamatan);
    // Zona waktu Istiwa' untuk TextClock widget: UTC + bujur x 4 menit +
    // equation of time, dibulatkan ke menit (format "GMT+hh:mm").
    await HomeWidget.saveWidgetData<String>('istiwa_tz', zonaIstiwa(lokasi.lng, eot));
    await HomeWidget.updateWidget(androidName: _namaProviderJam);
    await HomeWidget.updateWidget(androidName: _namaProviderIstiwa);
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
      await HomeWidget.updateWidget(androidName: _namaProviderShalat);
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
      await HomeWidget.saveWidgetData<String>('kal_jenis', now.weekday == 7 ? 'a' : (now.weekday == 5 ? 'j' : 'n'));
      await HomeWidget.saveWidgetData<String>('kal_tanggal_hijri', '${hijri.hari} ${hijri.namaBulanH} ${hijri.tahunH} H');
      await HomeWidget.saveWidgetData<String>('kal_pasaran', pasaran);
      await HomeWidget.updateWidget(androidName: _namaProviderKalender);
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
  /// Arab; jenis: a=Ahad, j=Jumat, n=biasa; sel kosong = ",,"), 42 sel
  /// dipisah ";".
  /// Satu baris per hari: "yyyy-mm-dd#hariH#namaBulanH#tahunH#Nama|HH:mm;..."
  /// untuk hari ini s.d. 34 hari ke depan (kunci `harian_data`).
  @visibleForTesting
  static String barisHarian(DateTime tanggal, TanggalHijriah h, List<WaktuShalatEntry> jadwal) =>
      '${tanggal.year}-${_dua(tanggal.month)}-${_dua(tanggal.day)}#${h.hari}#${h.namaBulanH}#${h.tahunH}#'
      '${jadwal.map((e) => '${e.nama}|${_dua(e.waktuDaerah.hour)}:${_dua(e.waktuDaerah.minute)}').join(';')}';

  Future<void> _sinkronHarian(KecamatanModel lokasi) async {
    try {
      final ihtiyath = await _prayerSettings.getIhtiyath();
      final sudutIsya = await _prayerSettings.getSudutIsya();
      final sudutSubuh = await _prayerSettings.getSudutSubuh();
      final now = DateTime.now();
      final baris = <String>[];
      for (var i = 0; i < 35; i++) {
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
        final jenis = tanggal.weekday == 7 ? 'a' : (tanggal.weekday == 5 ? 'j' : 'n');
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
