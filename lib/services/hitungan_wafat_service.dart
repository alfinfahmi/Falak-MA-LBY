import 'hijri_service.dart';

/// Hitungan selamatan/peringatan wafat (tradisi Jawa): 3, 7, 40, 100 hari,
/// pendak pisan, pendak pindo, nyewu (permintaan alfin 8 Des 2026).
///
/// Hari wafat dihitung sebagai hari ke-1. Selisih hari dipilih agar cocok
/// dengan rumus hari-pasaran yang dikenal luas:
///   3 hari   = lusarlu   (hari ke-3, pasaran ke-3)  -> +2
///   7 hari   = tusaro    (hari ke-7, pasaran ke-2)  -> +6
///   40 hari  = masarma   (hari ke-5, pasaran ke-5)  -> +39
///   100 hari = rosarma   (hari ke-2, pasaran ke-5)  -> +99
///   pendak 1 = patsarpat (hari ke-4, pasaran ke-4)  -> +353 (1 tahun qamariyah)
///   pendak 2 = jisarlu   (hari ke-1, pasaran ke-3)  -> +707
///   nyewu    = nemsarma  (hari ke-6, pasaran ke-5)  -> +999
/// "Hari ke-n" dan "pasaran ke-n" dihitung dari hari & pasaran wafat
/// (hari/pasaran wafat = ke-1).
class AcaraWafat {
  final String nama;
  final String keterangan;
  final int selisihHari;
  final String rumus;
  const AcaraWafat(this.nama, this.keterangan, this.selisihHari, this.rumus);
}

class HasilAcaraWafat {
  final AcaraWafat acara;
  final DateTime tanggal;
  final String hari;
  final String pasaran;
  const HasilAcaraWafat(this.acara, this.tanggal, this.hari, this.pasaran);
}

class HitunganWafatService {
  static const daftarAcara = <AcaraWafat>[
    AcaraWafat('Nelung dina', '3 hari', 2, 'lusarlu'),
    AcaraWafat('Mitung dina', '7 hari', 6, 'tusaro'),
    AcaraWafat('Matang puluh', '40 hari', 39, 'masarma'),
    AcaraWafat('Nyatus', '100 hari', 99, 'rosarma'),
    AcaraWafat('Pendak pisan', '1 tahun', 353, 'patsarpat'),
    AcaraWafat('Pendak pindo', '2 tahun', 707, 'jisarlu'),
    AcaraWafat('Nyewu', '1000 hari', 999, 'nemsarma'),
  ];

  /// Senin=1 ... Ahad=7 (DateTime.weekday).
  static const namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];

  static String hariDari(DateTime t) => namaHari[t.weekday - 1];

  /// [setelahMaghrib]: wafat setelah Maghrib terhitung hari berikutnya
  /// (pergantian hari Hijriah/Jawa saat Maghrib).
  static DateTime hariWafatEfektif(DateTime tanggalWafat, {bool setelahMaghrib = false}) {
    final t = DateTime(tanggalWafat.year, tanggalWafat.month, tanggalWafat.day);
    return setelahMaghrib ? DateTime(t.year, t.month, t.day + 1) : t;
  }

  static List<HasilAcaraWafat> hitung(DateTime tanggalWafat, {bool setelahMaghrib = false}) {
    final awal = hariWafatEfektif(tanggalWafat, setelahMaghrib: setelahMaghrib);
    return [
      for (final a in daftarAcara)
        () {
          // Tambah hari kalender (bukan Duration) agar aman dari DST.
          final t = DateTime(awal.year, awal.month, awal.day + a.selisihHari);
          return HasilAcaraWafat(a, t, hariDari(t), HijriService.hitungPasaran(t));
        }(),
    ];
  }
}
