import 'hijri_service.dart' show KriteriaImkanRukyat;
import 'hisab_detail.dart';
import 'meeus_hisab_service.dart';
import 'hisab_tashilul_amtsilah_service.dart';

/// Adapter yang menjembatani `HisabTashilulAmtsilahService` (yg antarmukanya
/// berbasis tanggal Hijriah + tanggal-hisab, sesuai desain aslinya di kitab)
/// ke bentuk fungsi yang dipakai `_metodeList` di hisab_awal_bulan_screen.dart
/// & tabel_ijtimak_screen.dart (berbasis `ijtimakUtc`, konsisten dgn
/// As-Syahru/Meeus).
///
/// CATATAN PENTING (2 bug ditemukan & diperbaiki setelah laporan pengguna
/// ttg tinggi hilal ~24-32° yg tidak masuk akal):
/// 1. `tanggalHisab` BUKAN konstanta 30 -- bervariasi per bulan (kitab
///    klasik mengandalkan penghitung manusia memperkirakan tanggal awal
///    yg dekat ijtimak sesungguhnya). Diperbaiki via
///    `cariTanggalHisabOptimal()` (cari otomatis, bukan asumsi tetap).
/// 2. Konversi kalender tabular MANDIRI (jdnDariHijriah/hijriahDariJdn)
///    py drift beberapa hari dari hisab sesungguhnya -- BISA menyeberang
///    batas bulan scr keliru (bulan salah total, bukan cuma tanggal).
///    Diperbaiki via verifikasi: cek 3 bulan kandidat (tabular-1, tabular,
///    tabular+1), pilih yg jam-ijtimak-hasil-Tashilul-nya PALING DEKAT ke
///    [ijtimakUtc] yg diberikan (bukan percaya konversi tabular begitu saja).
class TashilulAmtsilahAdapter {
  TashilulAmtsilahAdapter._();

  static Future<void> muatData() => HisabTashilulAmtsilahService.instance.muatDataAwal();

  static bool get sudahSiap => HisabTashilulAmtsilahService.instance.sudahSiap;

  /// Tanggal Masehi (lokal, bagian HARI saja) utk "HARI IJTIMAK" -- dasar
  /// penentuan Awal Bulan (+1 hari kalau kriteria terpenuhi hari itu,
  /// +2/istikmal kalau belum, esok harinya dicoba lagi).
  ///
  /// KOREKSI PEMAHAMAN (meralat sesi sebelumnya yg SALAH mengartikan
  /// "selalu 29" sbg tanggal tabular TETAP terpisah dari tanggalHisab):
  /// "selalu 29" yg dimaksud adalah tanggal-29-Hijriyah yg SUDAH
  /// DITETAPKAN lewat rukyat/istikmal bulan SEBELUMNYA (urusan kalender
  /// aplikasi scr umum, BUKAN sesuatu yg Tashilul hitung ulang sendiri).
  /// Di METODE TASHIL sendiri: tanggalHisab (27/28/29/30) HANYALAH
  /// tanggal-hisab tempat ijtimak JATUH menurut perhitungan itu -- yg
  /// dihitung keadaan hilalnya adalah HARI IJTIMAK ITU SENDIRI (kalau
  /// ijtimak terjadi SEBELUM maghrib, rukyat BISA dicoba sore itu juga)
  /// dan, kalau belum memenuhi kriteria, keesokan harinya. Jadi baseline
  /// ini HARUS ikut tanggalHisab yg dipakai (manual ATAU otomatis) --
  /// BUKAN baseline tetap terpisah spt sesi sebelumnya.
  ///
  /// [ijtimakUtc] (BUKAN tahunH/bulanH mentah dari input pengguna) dipakai
  /// sbg sumber (tahunH,bulanH) via [_cariBulanTerbaik] yg SAMA PERSIS dgn
  /// [hitung] -- supaya baseline di sini TIDAK PERNAH beda bulan/tahun dari
  /// detail hilal yg ditampilkan (keduanya lewat verifikasi yg sama).
  ///
  /// Tanggal Masehi utk baseline Awal Bulan = LANGSUNG tanggal Masehi
  /// (konversi tabular murni, `jdnDariHijriah`) dari HARI KE-[tanggalHisab]
  /// bulan Hijriyah yg SEDANG BERJALAN (bulan sblm [bulanH]/[tahunH]
  /// target) -- BUKAN lewat jam ijtimak sama sekali. Ini PERSIS maksud
  /// "tanggalHisab (27/28/29/30) hanyalah tanggal hisab TEMPAT IJTIMAK
  /// JATUH": tanggalHisab=28 berarti ijtimak diuji seolah jatuh di hari
  /// Hijriyah ke-28 bulan berjalan, dst -- SETIAP tanggalHisab mewakili
  /// hari kalender Masehi yg BERBEDA (berurutan, 1 hari demi 1 hari),
  /// BUKAN titik acuan tabel utk 1 malam yg sama.
  static DateTime hariIjtimakLokal({
    required DateTime ijtimakUtc,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    int? tanggalHisabManual,
  }) {
    final (tahunH, bulanH) = _cariBulanTerbaik(
      ijtimakUtc: ijtimakUtc, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
    );
    final layanan = HisabTashilulAmtsilahService.instance;
    final tanggalHisab =
        tanggalHisabManual ?? layanan.cariTanggalHisabOptimal(tahunHijriah: tahunH, bulanTarget: bulanH);
    final bulanBerjalan = bulanH == 1 ? 12 : bulanH - 1;
    final tahunBerjalan = bulanH == 1 ? tahunH - 1 : tahunH;
    final jdnHariIjtimak = HisabTashilulAmtsilahService.jdnDariHijriah(
      tahunH: tahunBerjalan, bulanH: bulanBerjalan, tanggalH: tanggalHisab,
    );
    return HisabTashilulAmtsilahService.jdnKeMasehi(jdnHariIjtimak);
  }

  /// Usia hilal (jam) saat ghurub HARI HISAB Tashil -- dihitung LINTAS
  /// HARI (hari hisab Tashil bisa beda dgn hari ijtimak lokal), bukan
  /// sekadar jam ghurub - jam ijtimak pada hari yg sama. Negatif = ghurub
  /// sebelum ijtimak. Dipakai Tabel Ijtimak & Kalender supaya syarat
  /// "usia hilal > 0" kriteria imkan rukyat sama dgn layar Hisab.
  static double usiaHilalJam({
    required HasilHisabDetail hasil,
    required DateTime ijtimakUtc,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    int? tanggalHisabManual,
  }) {
    final hari = hariIjtimakLokal(
      ijtimakUtc: ijtimakUtc, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
      tanggalHisabManual: tanggalHisabManual,
    );
    final ghurub = DateTime.utc(hari.year, hari.month, hari.day)
        .add(Duration(seconds: (hasil.ghurubMatahariJam * 3600).round()));
    final l = ijtimakUtc.add(Duration(hours: utcOffset));
    final ijtimakDinding = DateTime.utc(l.year, l.month, l.day, l.hour, l.minute, l.second);
    return ghurub.difference(ijtimakDinding).inSeconds / 3600;
  }

  /// Cocok dgn tipe `HasilHisabDetail Function({required DateTime ijtimakUtc,
  /// required double lat, required double lng, required double elevasiM,
  /// required int utcOffset})` yg dipakai `_metodeList`.
  ///
  /// [tanggalHisabManual] OPSIONAL (28/29/30) -- kalau diisi, MELEWATI
  /// pencarian otomatis ([cariTanggalHisabOptimal]) dan langsung memakai
  /// tanggal tsb utk perhitungan detail (persis spt cara manual isi sel
  /// C7 di file Excel sumbernya). Pencarian bulan/tahun (`_cariBulanTerbaik`)
  /// TETAP otomatis spt biasa -- override ini HANYA memengaruhi tanggal
  /// hisab yg dipakai utk detail perhitungan bulan yg SUDAH ditentukan.
  /// Kalau null (bawaan), tetap pakai pencarian otomatis spt sebelumnya.
  static HasilHisabDetail hitung({
    required DateTime ijtimakUtc,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    int? tanggalHisabManual,
  }) {
    final (tahunH, bulanH) = _cariBulanTerbaik(
      ijtimakUtc: ijtimakUtc, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
    );
    final layanan = HisabTashilulAmtsilahService.instance;
    final tanggalHisab = tanggalHisabManual ?? layanan.cariTanggalHisabOptimal(tahunHijriah: tahunH, bulanTarget: bulanH);
    return layanan.hitungLengkapSync(
      tahunHijriah: tahunH, bulanTarget: bulanH, tanggalHisab: tanggalHisab,
      lintang: lat, bujurLokasi: lng, zonaWaktuJam: utcOffset.toDouble(), elevasiMeter: elevasiM,
    );
  }

  /// Cari (tahunH,bulanH) yg PALING SESUAI dgn [ijtimakUtc] -- tebakan awal
  /// dari konversi tabular, lalu diverifikasi (& dikoreksi kalau perlu)
  /// dgn membandingkan jam-ijtimak-hasil-Tashilul thd 3 kandidat bulan
  /// (tabular-1, tabular, tabular+1), pilih yg SELISIHNYA PALING KECIL.
  static (int, int) _cariBulanTerbaik({
    required DateTime ijtimakUtc,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
  }) {
    final tanggalSetelahIjtimak = ijtimakUtc.add(Duration(hours: utcOffset + 6));
    final jdn = HisabTashilulAmtsilahService.masehiKeJdn(tanggalSetelahIjtimak);
    final tebakan = HisabTashilulAmtsilahService.hijriahDariJdn(jdn);

    (int, int) geserBulan(int tahunH, int bulanH, int geser) {
      var b = bulanH + geser;
      var t = tahunH;
      if (b < 1) { b += 12; t -= 1; }
      if (b > 12) { b -= 12; t += 1; }
      return (t, b);
    }

    (int, int)? terbaik;
    Duration? selisihTerbaik;
    for (final geser in [-1, 0, 1]) {
      final (t, b) = geserBulan(tebakan.tahunH, tebakan.bulanH, geser);
      if (t < HisabTashilulAmtsilahService.tahunHijriahMinimum ||
          t > HisabTashilulAmtsilahService.tahunHijriahMaksimum) {
        continue;
      }
      try {
        final ijtimakKandidat = cariIjtimakUtc(
          tahunH: t, bulanH: b, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
        );
        final selisih = ijtimakKandidat.difference(ijtimakUtc).abs();
        if (selisihTerbaik == null || selisih < selisihTerbaik) {
          terbaik = (t, b);
          selisihTerbaik = selisih;
        }
      } catch (_) {
        // Kandidat ini gagal (mis. di luar rentang tabel) -- lewati.
      }
    }
    return terbaik ?? (tebakan.tahunH, tebakan.bulanH);
  }

  /// Jam ijtimak (desimal, zona lokal [utcOffset]) MURNI hasil Tashilul
  /// Amtsilah sendiri -- dipakai layar Tabel Ijtimak (kolom perbandingan)
  /// & pencarian bulan terbaik di atas. TERPISAH dari [hitung].
  static double hitungJamIjtimakSaja({
    required int tahunH,
    required int bulanH,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    int? tanggalHisabManual,
  }) {
    final layanan = HisabTashilulAmtsilahService.instance;
    final tanggalHisab = tanggalHisabManual ?? layanan.cariTanggalHisabOptimal(tahunHijriah: tahunH, bulanTarget: bulanH);
    return layanan.hitungJamIjtimakSync(
      tahunHijriah: tahunH, bulanTarget: bulanH, tanggalHisab: tanggalHisab,
      lintang: lat, bujurLokasi: lng, zonaWaktuJam: utcOffset.toDouble(), elevasiMeter: elevasiM,
    );
  }

  /// Ijtimak sbg DateTime UTC penuh, SEPENUHNYA MANDIRI hasil Tashilul
  /// Amtsilah sendiri -- tanggal dari konversi kalender tabular sendiri
  /// (`jdnDariHijriah`), jam dari [hitungJamIjtimakSaja]. Dipakai layar
  /// Tabel Ijtimak & pencarian bulan terbaik di atas.
  static DateTime cariIjtimakUtc({
    required int tahunH,
    required int bulanH,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    int? tanggalHisabManual,
  }) {
    final jdnAwalBulanIni = HisabTashilulAmtsilahService.jdnDariHijriah(
      tahunH: tahunH, bulanH: bulanH, tanggalH: 1,
    );
    final tanggalMasehi = HisabTashilulAmtsilahService.jdnKeMasehi(jdnAwalBulanIni);

    final jamLokal = hitungJamIjtimakSaja(
      tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
      tanggalHisabManual: tanggalHisabManual,
    );
    // Sampai detik (dulu dibulatkan ke menit). 13 Des 2026: tab Tashil di
    // Hisab Awal Bulan kini memakai ijtimak kitab ini (keputusan alfin).
    final detikLokal = (jamLokal * 3600).round();
    // Tabel Tashil memberi JAM ijtimak; TANGGAL-nya dulu ditaksir dari
    // kalender tabular (1 bulanH - 1 hari), yang bisa meleset sehari
    // (laporan alfin 7 Des 2026: ijtimak Rajab 1448 tampil 10/12 padahal
    // 9/12). Sekarang tanggal dipilih yang membuat ijtimak Tashil paling
    // dekat dengan ijtimak Meeus bab 49 -- jamnya tetap murni Tashil.
    final acuan = MeeusHisabService.cariIjtimakUtc(tahunH: tahunH, bulanH: bulanH);
    final tebakan = tanggalMasehi.subtract(const Duration(days: 1));
    DateTime? terbaik;
    for (var geser = -3; geser <= 2; geser++) {
      final t = tebakan.add(Duration(days: geser));
      final kandidat = DateTime.utc(t.year, t.month, t.day).add(Duration(seconds: detikLokal)).subtract(Duration(hours: utcOffset));
      if (terbaik == null || kandidat.difference(acuan).abs() < terbaik.difference(acuan).abs()) {
        terbaik = kandidat;
      }
    }
    return terbaik!;
  }

  /// Kesimpulan hisab awal bulan metode Tashil utk satu bulan (dipakai layar
  /// Hisab Awal Bulan & unit test) -- dulu logika ini tertanam di dalam
  /// build() layar sehingga tidak bisa diuji.
  ///
  /// [tanggalHisabManual] null = "Otomatis": mulai dari
  /// [HisabTashilulAmtsilahService.cariTanggalHisabOptimal], lalu digeser
  /// sampai ghurub hari hisab = GHURUB PERTAMA SETELAH IJTIMAK (tidak
  /// "Belum Ijtimak", tidak "Terlalu Lambat"). Pilihan manual 27-30 dipakai
  /// apa adanya; bila terlalu lambat (usia hilal >= 24 jam, mis. pilihan
  /// 30) awal bulan dihitung ulang dari ghurub pertama setelah ijtimak.
  static KesimpulanTashil kesimpulan({
    required int tahunH,
    required int bulanH,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    required KriteriaImkanRukyat kriteria,
    int? tanggalHisabManual,
  }) {
    if (tanggalHisabManual != null) {
      return _kesimpulanUntuk(
        tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elevasiM,
        utcOffset: utcOffset, kriteria: kriteria, tanggalHisab: tanggalHisabManual, otomatis: false,
      );
    }
    // Otomatis: tebakan awal = tanggal optimal (dekat ijtimak rata-rata),
    // lalu digeser ke ghurub pertama setelah ijtimak.
    var t = HisabTashilulAmtsilahService.instance
        .cariTanggalHisabOptimal(tahunHijriah: tahunH, bulanTarget: bulanH);
    final dicoba = <int>{};
    KesimpulanTashil? cadangan;
    while (t >= 25 && t <= 30 && dicoba.add(t)) {
      final k = _kesimpulanUntuk(
        tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elevasiM,
        utcOffset: utcOffset, kriteria: kriteria, tanggalHisab: t, otomatis: true,
      );
      if (!k.belumIjtimak && !k.terlambat) return k;
      // Simpan cadangan; hasil "terlalu lambat" tetap punya awal bulan yg
      // benar, jadi lebih baik daripada "belum ijtimak".
      if (cadangan == null || (cadangan.belumIjtimak && !k.belumIjtimak)) cadangan = k;
      t = k.belumIjtimak ? t + 1 : k.tanggalKoreksi!;
    }
    return cadangan ??
        _kesimpulanUntuk(
          tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elevasiM,
          utcOffset: utcOffset, kriteria: kriteria,
          tanggalHisab: HisabTashilulAmtsilahService.instance
              .cariTanggalHisabOptimal(tahunHijriah: tahunH, bulanTarget: bulanH),
          otomatis: true,
        );
  }

  static KesimpulanTashil _kesimpulanUntuk({
    required int tahunH,
    required int bulanH,
    required double lat,
    required double lng,
    required double elevasiM,
    required int utcOffset,
    required KriteriaImkanRukyat kriteria,
    required int tanggalHisab,
    required bool otomatis,
  }) {
    // Ijtimak MURNI rumus kitab, ikut tanggal hisab (keputusan alfin 13 Des).
    final ijtimakUtc = cariIjtimakUtc(
      tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, elevasiM: elevasiM,
      utcOffset: utcOffset, tanggalHisabManual: tanggalHisab,
    );
    final l = ijtimakUtc.add(Duration(hours: utcOffset));
    final ijtimakDinding = DateTime.utc(l.year, l.month, l.day, l.hour, l.minute, l.second);

    HasilHisabDetail hitungT(int t) => hitung(
          ijtimakUtc: ijtimakUtc, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
          tanggalHisabManual: t,
        );
    DateTime hariT(int t) => hariIjtimakLokal(
          ijtimakUtc: ijtimakUtc, lat: lat, lng: lng, elevasiM: elevasiM, utcOffset: utcOffset,
          tanggalHisabManual: t,
        );
    DateTime ghurubT(DateTime hari, HasilHisabDetail h) => DateTime.utc(hari.year, hari.month, hari.day)
        .add(Duration(seconds: (h.ghurubMatahariJam * 3600).round()));

    final hasil = hitungT(tanggalHisab);
    final hariHisab = hariT(tanggalHisab);
    // Usia hilal = ghurub hari hisab - ijtimak (jam dinding lokal, lintas hari).
    final usiaHilal = ghurubT(hariHisab, hasil).difference(ijtimakDinding).inSeconds / 3600;
    final memenuhiHariHisab = hasil.memenuhiKriteria(kriteria, usiaHilalJam: usiaHilal);
    final selisihBujur = ((hasil.bujurBulan - hasil.bujurMatahari + 180) % 360) - 180;
    final belumIjtimak = usiaHilal < 0 || selisihBujur < 0;

    // Terlalu lambat: ghurub sehari sebelum hari hisab pun sudah setelah
    // ijtimak (usia hilal >= 24 jam) -> yg diukur sudah hilal hari kedua.
    // Awal bulan dihitung ulang dari ghurub PERTAMA setelah ijtimak.
    HasilHisabDetail? hasilKoreksi;
    DateTime? hariKoreksi;
    int? tanggalKoreksi;
    var memenuhiKoreksi = false;
    if (!belumIjtimak && usiaHilal >= 24) {
      var t = tanggalHisab - (usiaHilal / 24).floor();
      if (t < 27) t = 27;
      while (t < tanggalHisab && ghurubT(hariT(t), hitungT(t)).isBefore(ijtimakDinding)) {
        t++;
      }
      if (t < tanggalHisab) {
        tanggalKoreksi = t;
        hariKoreksi = hariT(t);
        hasilKoreksi = hitungT(t);
        memenuhiKoreksi = hasilKoreksi.memenuhiKriteria(kriteria,
            usiaHilalJam: ghurubT(hariKoreksi, hasilKoreksi).difference(ijtimakDinding).inSeconds / 3600);
      }
    }
    final memenuhi = hariKoreksi != null ? memenuhiKoreksi : memenuhiHariHisab;
    final dasar = hariKoreksi ?? hariHisab;
    return KesimpulanTashil(
      ijtimakUtc: ijtimakUtc,
      tanggalHisab: tanggalHisab,
      otomatis: otomatis,
      hasil: hasil,
      hariHisab: hariHisab,
      usiaHilalJam: usiaHilal,
      memenuhiHariHisab: memenuhiHariHisab,
      belumIjtimak: belumIjtimak,
      tanggalKoreksi: tanggalKoreksi,
      hariKoreksi: hariKoreksi,
      hasilKoreksi: hasilKoreksi,
      memenuhi: memenuhi,
      awalBulan: belumIjtimak ? null : dasar.add(Duration(days: memenuhi ? 1 : 2)),
    );
  }
}

/// Hasil [TashilulAmtsilahAdapter.kesimpulan].
class KesimpulanTashil {
  final DateTime ijtimakUtc;
  /// Tanggal hisab (27-30) yg dipakai utk detail hilal.
  final int tanggalHisab;
  /// true = dipilih otomatis (bukan pilihan manual pengguna).
  final bool otomatis;
  final HasilHisabDetail hasil;
  /// Hari Masehi (lokal) tanggal hisab di atas.
  final DateTime hariHisab;
  final double usiaHilalJam;
  final bool memenuhiHariHisab;
  /// Ghurub hari hisab masih sebelum ijtimak (tanggal hisab terlalu awal).
  final bool belumIjtimak;
  /// Terisi bila tanggal hisab TERLALU LAMBAT: tanggal hisab ghurub
  /// pertama setelah ijtimak, harinya, dan keadaan hilalnya.
  final int? tanggalKoreksi;
  final DateTime? hariKoreksi;
  final HasilHisabDetail? hasilKoreksi;
  /// Kriteria terpenuhi pada ghurub yg menjadi dasar awal bulan.
  final bool memenuhi;
  /// Tanggal 1 bulan baru; null kalau [belumIjtimak].
  final DateTime? awalBulan;

  const KesimpulanTashil({
    required this.ijtimakUtc,
    required this.tanggalHisab,
    required this.otomatis,
    required this.hasil,
    required this.hariHisab,
    required this.usiaHilalJam,
    required this.memenuhiHariHisab,
    required this.belumIjtimak,
    required this.tanggalKoreksi,
    required this.hariKoreksi,
    required this.hasilKoreksi,
    required this.memenuhi,
    required this.awalBulan,
  });

  bool get terlambat => hariKoreksi != null;
}
