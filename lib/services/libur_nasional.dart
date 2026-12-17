/// Hari libur nasional & cuti bersama Indonesia, sesuai SKB 3 Menteri
/// (Menteri Agama, Menteri Ketenagakerjaan, Menteri PANRB).
///
/// Permintaan alfin (17 Des 2026): kalender aplikasi menampilkan hari
/// libur nasional. Tanggal libur nasional ditampilkan merah seperti Ahad,
/// cuti bersama diberi tanda tersendiri.
///
/// Sumber:
/// - 2025: SKB No. 1017/2024, 2/2024, 2/2024 + perubahan SKB No. 933/2025,
///   1/2025, 3/2025 (7 Agt 2025: 18 Agustus jadi cuti bersama).
/// - 2026: SKB No. 1497/2025, 2/2025, 5/2025 (19 Sep 2025). Idulfitri
///   21-22 Maret sesuai sidang isbat 1 Syawal 1447 H.
/// - 2027: SKB No. 1205/2026, 3/2026, 2/2026 (15 Sep 2026).
///
/// Tanggal Idulfitri/Iduladha mengikuti SKB; bila sidang isbat Kemenag
/// menetapkan lain, data ini perlu diperbarui. Tahun yang belum ada SKB-nya
/// tidak ditandai sama sekali (lebih baik kosong daripada menebak).
library;

enum JenisLibur { nasional, cutiBersama }

class HariLibur {
  const HariLibur(this.nama, this.jenis);
  final String nama;
  final JenisLibur jenis;

  bool get cutiBersama => jenis == JenisLibur.cutiBersama;

  /// Label lengkap untuk detail hari, mis. "Cuti Bersama Idulfitri 1447 H".
  String get label => cutiBersama ? 'Cuti Bersama $nama' : nama;
}

class LiburNasional {
  LiburNasional._();

  /// Tahun yang datanya tersedia.
  static const tahunTersedia = [2025, 2026, 2027];

  static const _n = JenisLibur.nasional;
  static const _c = JenisLibur.cutiBersama;

  /// Kunci "yyyy-mm-dd".
  static const Map<String, HariLibur> _data = {
    // ===== 2025 =====
    '2025-01-01': HariLibur('Tahun Baru 2025 Masehi', _n),
    '2025-01-27': HariLibur("Isra Mi'raj Nabi Muhammad SAW", _n),
    '2025-01-28': HariLibur('Tahun Baru Imlek 2576 Kongzili', _c),
    '2025-01-29': HariLibur('Tahun Baru Imlek 2576 Kongzili', _n),
    '2025-03-28': HariLibur('Hari Suci Nyepi (Tahun Baru Saka 1947)', _c),
    '2025-03-29': HariLibur('Hari Suci Nyepi (Tahun Baru Saka 1947)', _n),
    '2025-03-31': HariLibur('Idulfitri 1446 H', _n),
    '2025-04-01': HariLibur('Idulfitri 1446 H', _n),
    '2025-04-02': HariLibur('Idulfitri 1446 H', _c),
    '2025-04-03': HariLibur('Idulfitri 1446 H', _c),
    '2025-04-04': HariLibur('Idulfitri 1446 H', _c),
    '2025-04-07': HariLibur('Idulfitri 1446 H', _c),
    '2025-04-18': HariLibur('Wafat Yesus Kristus', _n),
    '2025-04-20': HariLibur('Kebangkitan Yesus Kristus (Paskah)', _n),
    '2025-05-01': HariLibur('Hari Buruh Internasional', _n),
    '2025-05-12': HariLibur('Hari Raya Waisak 2569 BE', _n),
    '2025-05-13': HariLibur('Hari Raya Waisak 2569 BE', _c),
    '2025-05-29': HariLibur('Kenaikan Yesus Kristus', _n),
    '2025-05-30': HariLibur('Kenaikan Yesus Kristus', _c),
    '2025-06-01': HariLibur('Hari Lahir Pancasila', _n),
    '2025-06-06': HariLibur('Iduladha 1446 H', _n),
    '2025-06-09': HariLibur('Iduladha 1446 H', _c),
    '2025-06-27': HariLibur('Tahun Baru Islam 1447 H', _n),
    '2025-08-17': HariLibur('Proklamasi Kemerdekaan RI', _n),
    '2025-08-18': HariLibur('Proklamasi Kemerdekaan RI', _c),
    '2025-09-05': HariLibur('Maulid Nabi Muhammad SAW', _n),
    '2025-12-25': HariLibur('Kelahiran Yesus Kristus', _n),
    '2025-12-26': HariLibur('Kelahiran Yesus Kristus', _c),

    // ===== 2026 =====
    '2026-01-01': HariLibur('Tahun Baru 2026 Masehi', _n),
    '2026-01-16': HariLibur("Isra Mi'raj Nabi Muhammad SAW", _n),
    '2026-02-16': HariLibur('Tahun Baru Imlek 2577 Kongzili', _c),
    '2026-02-17': HariLibur('Tahun Baru Imlek 2577 Kongzili', _n),
    '2026-03-18': HariLibur('Hari Suci Nyepi (Tahun Baru Saka 1948)', _c),
    '2026-03-19': HariLibur('Hari Suci Nyepi (Tahun Baru Saka 1948)', _n),
    '2026-03-20': HariLibur('Idulfitri 1447 H', _c),
    '2026-03-21': HariLibur('Idulfitri 1447 H', _n),
    '2026-03-22': HariLibur('Idulfitri 1447 H', _n),
    '2026-03-23': HariLibur('Idulfitri 1447 H', _c),
    '2026-03-24': HariLibur('Idulfitri 1447 H', _c),
    '2026-04-03': HariLibur('Wafat Yesus Kristus', _n),
    '2026-04-05': HariLibur('Kebangkitan Yesus Kristus (Paskah)', _n),
    '2026-05-01': HariLibur('Hari Buruh Internasional', _n),
    '2026-05-14': HariLibur('Kenaikan Yesus Kristus', _n),
    '2026-05-15': HariLibur('Kenaikan Yesus Kristus', _c),
    '2026-05-27': HariLibur('Iduladha 1447 H', _n),
    '2026-05-28': HariLibur('Iduladha 1447 H', _c),
    '2026-05-31': HariLibur('Hari Raya Waisak 2570 BE', _n),
    '2026-06-01': HariLibur('Hari Lahir Pancasila', _n),
    '2026-06-16': HariLibur('Tahun Baru Islam 1448 H', _n),
    '2026-08-17': HariLibur('Proklamasi Kemerdekaan RI', _n),
    '2026-08-25': HariLibur('Maulid Nabi Muhammad SAW', _n),
    '2026-12-24': HariLibur('Kelahiran Yesus Kristus', _c),
    '2026-12-25': HariLibur('Kelahiran Yesus Kristus', _n),

    // ===== 2027 =====
    '2027-01-01': HariLibur('Tahun Baru 2027 Masehi', _n),
    '2027-01-05': HariLibur("Isra Mi'raj Nabi Muhammad SAW 1448 H", _n),
    '2027-02-05': HariLibur('Tahun Baru Imlek 2578 Kongzili', _c),
    '2027-02-06': HariLibur('Tahun Baru Imlek 2578 Kongzili', _n),
    '2027-03-08': HariLibur('Hari Suci Nyepi (Tahun Baru Saka 1949)', _n),
    '2027-03-09': HariLibur('Idulfitri 1448 H', _c),
    '2027-03-10': HariLibur('Idulfitri 1448 H', _n),
    '2027-03-11': HariLibur('Idulfitri 1448 H', _n),
    '2027-03-12': HariLibur('Idulfitri 1448 H', _c),
    '2027-03-15': HariLibur('Idulfitri 1448 H', _c),
    '2027-03-25': HariLibur('Wafat Yesus Kristus', _c),
    '2027-03-26': HariLibur('Wafat Yesus Kristus', _n),
    '2027-03-28': HariLibur('Kebangkitan Yesus Kristus (Paskah)', _n),
    '2027-05-01': HariLibur('Hari Buruh Internasional', _n),
    '2027-05-06': HariLibur('Kenaikan Yesus Kristus', _n),
    '2027-05-17': HariLibur('Iduladha 1448 H', _n),
    '2027-05-18': HariLibur('Iduladha 1448 H', _c),
    '2027-05-19': HariLibur('Hari Raya Waisak 2571 BE', _c),
    '2027-05-20': HariLibur('Hari Raya Waisak 2571 BE', _n),
    '2027-06-01': HariLibur('Hari Lahir Pancasila', _n),
    '2027-06-06': HariLibur('Tahun Baru Islam 1449 H', _n),
    '2027-08-15': HariLibur('Maulid Nabi Muhammad SAW', _n),
    '2027-08-17': HariLibur('Proklamasi Kemerdekaan RI', _n),
    '2027-12-24': HariLibur('Kelahiran Yesus Kristus', _c),
    '2027-12-25': HariLibur('Kelahiran Yesus Kristus', _n),
    '2027-12-26': HariLibur("Isra Mi'raj Nabi Muhammad SAW 1449 H", _n),
  };

  static String _kunci(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  /// Libur nasional / cuti bersama pada tanggal [t], atau null.
  static HariLibur? pada(DateTime t) => _data[_kunci(t)];

  /// Tanggal merah (libur nasional, bukan cuti bersama).
  static bool tanggalMerah(DateTime t) => pada(t)?.jenis == JenisLibur.nasional;

  /// Semua libur dalam satu bulan Masehi, urut tanggal.
  static List<(DateTime, HariLibur)> dalamBulan(int tahun, int bulan) {
    final hasil = <(DateTime, HariLibur)>[];
    final jumlah = DateTime(tahun, bulan + 1, 0).day;
    for (var d = 1; d <= jumlah; d++) {
      final t = DateTime(tahun, bulan, d);
      final l = pada(t);
      if (l != null) hasil.add((t, l));
    }
    return hasil;
  }

  /// Semua data mentah (untuk uji).
  static Map<String, HariLibur> get semua => _data;
}
