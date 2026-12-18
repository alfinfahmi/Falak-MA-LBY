import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/libur_nasional.dart';

void main() {
  test('jumlah libur nasional & cuti bersama per tahun sesuai SKB', () {
    // Hari (bukan entri): 2025 = 17 libur + 11 cuti (termasuk 18 Agustus),
    // 2026 = 17 libur + 8 cuti, 2027 = 18 libur + 8 cuti.
    int hitung(int tahun, JenisLibur j) => LiburNasional.semua.entries
        .where((e) => e.key.startsWith('$tahun-') && e.value.jenis == j)
        .length;
    expect(hitung(2025, JenisLibur.nasional), 17);
    expect(hitung(2025, JenisLibur.cutiBersama), 11);
    expect(hitung(2026, JenisLibur.nasional), 17);
    expect(hitung(2026, JenisLibur.cutiBersama), 8);
    expect(hitung(2027, JenisLibur.nasional), 18);
    expect(hitung(2027, JenisLibur.cutiBersama), 8);
  });

  test('semua kunci tanggal valid', () {
    for (final k in LiburNasional.semua.keys) {
      final t = DateTime.parse(k);
      expect('${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}', k);
    }
  });

  test('contoh tanggal', () {
    expect(LiburNasional.tanggalMerah(DateTime(2026, 3, 21)), isTrue); // Idulfitri 1447
    expect(LiburNasional.pada(DateTime(2026, 3, 23))!.cutiBersama, isTrue);
    expect(LiburNasional.pada(DateTime(2026, 12, 25))!.label, 'Kelahiran Yesus Kristus');
    expect(LiburNasional.pada(DateTime(2026, 12, 24))!.label, 'Cuti Bersama Kelahiran Yesus Kristus');
    expect(LiburNasional.pada(DateTime(2026, 12, 17)), isNull);
    expect(LiburNasional.dalamBulan(2027, 3).length, 9);
  });
}
