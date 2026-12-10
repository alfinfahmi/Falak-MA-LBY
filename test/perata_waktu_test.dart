import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hisab_service.dart';

void main() {
  test('E diambil pukul 12.00 waktu daerah, tidak ikut jam HP', () {
    final pagi = HisabService.perataWaktuMenit(DateTime(2026, 12, 10, 1), 7);
    final malam = HisabService.perataWaktuMenit(DateTime(2026, 12, 10, 23), 7);
    expect(pagi, malam);
    // 10 Des: E sekitar +7 menit (matahari "lebih cepat").
    expect(pagi, inInclusiveRange(6.5, 7.5));
  });

  test('selisih Istiwa - WIB sampai detik & format', () {
    // Bujur 112.0 BT: 112*4 = 448 mnt - 420 = +28 mnt, + E ~7 mnt.
    final d = HisabService.selisihIstiwaDetik(DateTime(2026, 12, 10), 112.0, 7);
    expect(d, inInclusiveRange(34 * 60 + 30, 35 * 60 + 30));
    expect(HisabService.formatSelisih(2172), '+0:36:12');
    expect(HisabService.formatSelisih(-245), '-0:04:05');
  });
}
