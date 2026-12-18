import 'dart:math';

import 'hijri_service.dart' show KriteriaImkanRukyat;

/// Hasil lengkap satu perhitungan keadaan hilal dari SATU metode hisab --
/// bentuk data ini SENGAJA dibuat generik (bukan spesifik As-Syahru atau
/// Meeus) supaya metode hisab lain yang mungkin ditambahkan ke depannya
/// tinggal mengisi struktur yang sama ini, tanpa perlu ubah layar
/// laporan/tampilan perbandingan sama sekali.
class HasilHisabDetail {
  /// Nama metode untuk ditampilkan (mis. "Jean Meeus", "As-Syahru").
  final String namaMetode;
  final double tinggiHilalHakiki;
  final double tinggiHilalMari;
  final double elongasi;
  final double azimutMatahari;
  final double azimutBulan;
  final double lamaHilalJam;
  final double nurulHilal;
  final double ghurubMatahariJam;
  final double ghurubHilalJam;
  final double tinggiMatahariSaatTerbenam;
  final double deklinasiMatahari;
  final double sudutWaktuMatahari;
  final double bujurMatahari;
  final double bujurBulan;
  final double sudutWaktuBulan;
  final double deklinasiBulan;
  /// Selisih azimut matahari-bulan -- tandanya menunjukkan hilal miring
  /// ke utara (positif) atau selatan (negatif) dari matahari.
  final double jarakAzimutMatahariBulan;
  /// Tinggi hilal versi Kemenag bila metode punya HP bulan sendiri
  /// (Ephemeris). null = dihitung dari [tinggiHilalHakiki], lihat
  /// [tinggiHilalKemenag].
  final double? _tinggiKemenag;

  HasilHisabDetail({
    double? tinggiKemenag,
    required this.namaMetode,
    required this.tinggiHilalHakiki,
    required this.tinggiHilalMari,
    required this.elongasi,
    required this.azimutMatahari,
    required this.azimutBulan,
    required this.lamaHilalJam,
    required this.nurulHilal,
    required this.ghurubMatahariJam,
    required this.ghurubHilalJam,
    required this.tinggiMatahariSaatTerbenam,
    required this.deklinasiMatahari,
    required this.sudutWaktuMatahari,
    required this.bujurMatahari,
    required this.bujurBulan,
    required this.sudutWaktuBulan,
    required this.deklinasiBulan,
    required this.jarakAzimutMatahariBulan,
  }) : _tinggiKemenag = tinggiKemenag;

  /// Tinggi hilal VERSI KEMENAG, dipakai kriteria MABIMS (keputusan alfin
  /// 18 Des 2026: "Pakai Kemenag"): pusat bulan toposentrik + refraksi,
  /// elevasi 0 -- TANPA semidiameter & TANPA kerendahan ufuk. Divalidasi thd
  /// data hisab Kemenag Syawal & Zulhijah 1447 (Sabang 3,135° vs 3,131°;
  /// 6,950° vs 6,95°), lihat dokumentasi_hisab/EPHEMERIS_CATATAN.md.
  double get tinggiHilalKemenag => _tinggiKemenag ?? tinggiKemenagDariHakiki(tinggiHilalHakiki);

  /// Elongasi MAR'I (toposentrik) -- jarak sudut pusat bulan-matahari
  /// dilihat dari PENGAMAT di permukaan bumi, bukan dari pusat bumi.
  /// Ditambahkan atas koreksi pengguna ("perlu ditambahkan elongasi
  /// Hak/Mar"). Elongasi [elongasi] yang sudah ada = HAKIKI (geosentrik),
  /// dan tetap itu yang dipakai kriteria MABIMS 2021 (kriteria resmi
  /// memakai elongasi geosentrik).
  ///
  /// Cara hitung (sama untuk semua metode, cukup dari data yang sudah ada):
  ///   - tinggi bulan toposentrik = hakiki - parallaks, parallaks =
  ///     HP·cos(hakiki) dengan HP = 0,2666666/0,2725 (nilai yang sama
  ///     seperti di [koreksiHakikiKeMarI], supaya konsisten dgn tinggi mar'i);
  ///   - tinggi matahari = [tinggiMatahariSaatTerbenam] (parallaks
  ///     matahari ~9" diabaikan);
  ///   - cos E = sin hS·sin hB + cos hS·cos hB·cos(AzB − AzS);
  ///   - yang diambil hanya PENGURANGAN akibat parallaks (E dgn tinggi
  ///     hakiki − E dgn tinggi toposentrik), lalu dikurangkan dari
  ///     [elongasi] metode itu sendiri. Dengan begitu elongasi mar'i
  ///     selalu sejalan dgn elongasi hakiki metode yg sama, walau tiap
  ///     metode punya konvensi azimut/tinggi matahari sedikit berbeda
  ///     (Ephemeris: hasilnya identik dgn rumus langsung).
  double get elongasiMari {
    const hp = 0.266666666 / 0.2725;
    final hBulanToposentrik = tinggiHilalHakiki - hp * cos(tinggiHilalHakiki * pi / 180);
    final pengurangan = _elongasiHorizon(tinggiHilalHakiki) - _elongasiHorizon(hBulanToposentrik);
    return elongasi - pengurangan;
  }

  double _elongasiHorizon(double tinggiBulan) {
    double r(double x) => x * pi / 180;
    final hS = tinggiMatahariSaatTerbenam;
    final cosE = sin(r(hS)) * sin(r(tinggiBulan)) +
        cos(r(hS)) * cos(r(tinggiBulan)) * cos(r(azimutBulan - azimutMatahari));
    return acos(cosE.clamp(-1.0, 1.0)) * 180 / pi;
  }

  /// Elongasi HAKIKI dihitung ulang dari koordinat horizon (tinggi hakiki
  /// + azimut) -- HANYA untuk uji konsistensi [elongasiMari] (selisihnya
  /// dgn [elongasi] menunjukkan apakah azimut/tinggi tiap metode sejalan).
  double get elongasiHakikiDariHorizon => _elongasiHorizon(tinggiHilalHakiki);

  /// Kriteria MABIMS 2021 dievaluasi terhadap tinggi hilal MAR'I (bukan
  /// hakiki) -- ini yang secara metodologis benar untuk kriteria imkan
  /// rukyat, karena MAR'I adalah tinggi yang sungguhan teramati mata.
  bool get memenuhiMabims2021 =>
      cekKriteriaImkanRukyat(KriteriaImkanRukyat.mabims2021,
          tinggiMari: tinggiHilalMari, tinggiKemenag: tinggiHilalKemenag, elongasi: elongasi);

  /// Usia hilal (jam) saat ghurub = jam ghurub - jam ijtimak, keduanya jam
  /// dinding lokal pada hari ijtimak lokal. Negatif kalau ghurub mendahului
  /// ijtimak.
  double usiaHilalJam({required DateTime ijtimakUtc, required int utcOffset}) {
    final l = ijtimakUtc.add(Duration(hours: utcOffset));
    return ghurubMatahariJam - (l.hour + l.minute / 60 + l.second / 3600);
  }

  /// Evaluasi kriteria imkan rukyat PILIHAN (bukan hanya MABIMS 2021).
  /// Satu sumber aturan: [cekKriteriaImkanRukyat]; tinggi = MAR'I.
  bool memenuhiKriteria(KriteriaImkanRukyat kriteria, {required double usiaHilalJam}) => cekKriteriaImkanRukyat(
        kriteria,
        tinggiMari: tinggiHilalMari,
        tinggiKemenag: tinggiHilalKemenag,
        elongasi: elongasi,
        usiaHilalJam: usiaHilalJam,
      );

  /// Kemiringan garis Matahari-Bulan dari arah tegak lurus ufuk (derajat):
  /// atan(|kedudukan| : tinggi mar'i). 0 = bulan tepat di atas matahari,
  /// sehingga lengkung cahaya hilal di bawah & tanduknya menghadap ke atas.
  double get kemiringanHilal {
    final h = tinggiHilalMari.abs() < 1e-6 ? 1e-6 : tinggiHilalMari.abs();
    return atan(jarakAzimutMatahariBulan.abs() / h) * 180 / pi;
  }

  /// Keadaan hilal, kaidah umum metode Ephemeris (NU Online, "Mengenal
  /// Data Ephemeris"): tan KH = letak hilal dari matahari : tinggi hilal
  /// mar'i. KH < 5° = Terlentang; KH > 85° = Tegak lurus; selain itu miring
  /// mengikuti arah kedudukan hilal dari matahari. Thulus Syamsi Rajab 1448:
  /// kedudukan 0°23'16" : mar'i 5°05'24" -> KH ~4,4° -> Terlentang (cocok).
  static const double batasTerlentang = 5;
  static const double batasTegakLurus = 85;
  String get keadaanHilalArah {
    if (kemiringanHilal < batasTerlentang) return 'Terlentang';
    if (kemiringanHilal > batasTegakLurus) return 'Tegak lurus';
    return jarakAzimutMatahariBulan >= 0 ? 'Miring ke Utara' : 'Miring ke Selatan';
  }
}

/// Koreksi tinggi hilal HAKIKI (geometris) jadi MAR'I (refraksi atmosfer +
/// paralaks bulan + kerendahan ufuk akibat elevasi) -- rumus UNIVERSAL,
/// bukan spesifik satu metode hisab, jadi dipakai bersama oleh
/// AsSyahruService & MeeusHisabService supaya keduanya bisa dibandingkan
/// setara (beda-nya cuma cara menghitung posisi bulan/mataharinya, bukan
/// cara koreksi refraksinya). Rumus persis direplikasi dari
/// AS_-_SYAHRU_MANUAL.xlsm (sel B36-B37), sudah divalidasi terhadap kasus
/// uji di file itu.
double koreksiHakikiKeMarI(double hakikiDerajat, double elevasiM) {
  double tand(double x) => tan(x * pi / 180);
  double cosd(double x) => cos(x * pi / 180);

  final b36 = hakikiDerajat - (0.266666666 / 0.2725) * cosd(hakikiDerajat) + 0.266666666;
  return b36 + (0.0167 / tand(b36 + 7.31 / (b36 + 4.4))) + 0.0293 * sqrt(elevasiM.clamp(0, double.infinity));
}

/// Tinggi hilal versi Kemenag dari tinggi HAKIKI (geosentrik): dikurangi
/// paralaks (HP sama dgn [koreksiHakikiKeMarI]) lalu ditambah refraksi
/// Bennett -- tanpa semidiameter & dip. Dipakai semua metode kecuali yg
/// punya HP sendiri (Ephemeris).
double tinggiKemenagDariHakiki(double hakikiDerajat, {double hpDerajat = 0.266666666 / 0.2725}) {
  final topo = hakikiDerajat - hpDerajat * cos(hakikiDerajat * pi / 180);
  return topo + refraksiBennett(topo);
}

/// Refraksi Bennett (derajat) utk tinggi [h] tanpa refraksi. Di bawah -2°
/// dianggap 0 (rumus tak berlaku; hilal jelas tidak memenuhi kriteria).
double refraksiBennett(double h) {
  if (h < -2) return 0;
  return 0.0167 / tan((h + 7.31 / (h + 4.4)) * pi / 180);
}

/// SATU-SATUNYA tempat aturan kriteria imkan rukyat di aplikasi (dipakai
/// layar Hisab, Tabel Ijtimak, Kalender, Detail, widget lewat HijriService).
///
/// MABIMS 2021 (keputusan resmi, dipakai Kemenag sejak 2022): tinggi hilal
/// MINIMAL 3° dan elongasi MINIMAL 6,4° -> `>=` (nilai tepat 3,000° /
/// 6,400° sudah memenuhi). Tinggi = VERSI KEMENAG [tinggiKemenag] (pusat
/// toposentrik + refraksi, keputusan alfin 18 Des 2026; bila null dipakai
/// [tinggiMari]), elongasi = hakiki (geosentrik). Kriteria Irtifa 2° tetap
/// memakai tinggi mar'i.
///
/// Semua kriteria juga mensyaratkan ijtimak SEBELUM ghurub (usia hilal > 0),
/// sama dgn mesin Python (`umur > 0`). [usiaHilalJam] null = syarat ini
/// tidak dicek (pemanggil yg tidak punya data usia hilal).
bool cekKriteriaImkanRukyat(
  KriteriaImkanRukyat kriteria, {
  required double tinggiMari,
  double? tinggiKemenag,
  required double elongasi,
  double? usiaHilalJam,
}) {
  if (usiaHilalJam != null && usiaHilalJam <= 0) return false;
  final usia = usiaHilalJam ?? double.infinity;
  return switch (kriteria) {
    KriteriaImkanRukyat.mabims2021 => (tinggiKemenag ?? tinggiMari) >= 3.0 && elongasi >= 6.4,
    KriteriaImkanRukyat.irtifa2UsiaHilal6Jam => tinggiMari >= 2.0 && usia >= 6.0,
    KriteriaImkanRukyat.irtifa2UsiaHilal8Jam => tinggiMari >= 2.0 && usia >= 8.0,
    KriteriaImkanRukyat.irtifa2Saja => tinggiMari >= 2.0,
  };
}
