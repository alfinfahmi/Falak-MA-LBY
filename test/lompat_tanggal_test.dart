import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/hijri_service.dart';
import 'package:pencari_kecamatan/widgets/lompat_tanggal_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => HijriService.muatTabelIjtimak());

  test('Hijriah -> Masehi bolak-balik dengan konversi kalender', () {
    const lat = -7.8167, lng = 112.0;
    for (var t = DateTime(2026, 1, 1); t.isBefore(DateTime(2027, 1, 1)); t = DateTime(t.year, t.month, t.day + 7)) {
      final h = HijriService.instance.konversi(t, lat: lat, lng: lng, utcOffset: 7);
      final m = hijriahKeMasehi(hari: h.hari, bulanH: h.bulanH, tahunH: h.tahunH, lat: lat, lng: lng, utcOffset: 7);
      expect(m, t, reason: '${h.hari}/${h.bulanH}/${h.tahunH}');
    }
  });

  test('tanggal 30 di bulan 29 hari ditolak', () {
    var ditolak = 0;
    for (var b = 1; b <= 12; b++) {
      if (hijriahKeMasehi(hari: 30, bulanH: b, tahunH: 1448, lat: -7.8167, lng: 112.0, utcOffset: 7) == null) ditolak++;
    }
    expect(ditolak, greaterThan(0));
    expect(ditolak, lessThan(12));
  });
}
