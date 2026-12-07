import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/kamera_rukyat_service.dart';

void main() {
  group('Kamera Rukyat: sensor', () {
    test('tinggi bidik: tegak = 0, layar menghadap atas = -90, layar menghadap bawah = +90', () {
      expect(KameraRukyatService.pitchDariAccelerometer(0, 9.81, 0), closeTo(0, 1e-9));
      expect(KameraRukyatService.pitchDariAccelerometer(0, 0, 9.81), closeTo(-90, 1e-9));
      expect(KameraRukyatService.pitchDariAccelerometer(0, 0, -9.81), closeTo(90, 1e-9));
    });

    test('tinggi bidik sama di potret maupun lanskap (kamera mendongak 30 derajat)', () {
      final g = 9.81;
      final potret = KameraRukyatService.pitchDariAccelerometer(0, g * 0.8660254, -g * 0.5);
      final lanskap = KameraRukyatService.pitchDariAccelerometer(g * 0.8660254, 0, -g * 0.5);
      final lanskap2 = KameraRukyatService.pitchDariAccelerometer(-g * 0.8660254, 0.3, -g * 0.5);
      expect(potret, closeTo(30, 0.01));
      expect(lanskap, closeTo(30, 0.01));
      expect(lanskap2, closeTo(30, 0.1));
    });

    test('roll 0 saat tegak di potret & lanskap', () {
      expect(KameraRukyatService.rollDariAccelerometer(0, 9.81, 0), closeTo(0, 1e-9));
      expect(KameraRukyatService.rollDariAccelerometer(9.81, 0, 0, lanskap: true), closeTo(0, 1e-9));
      expect(KameraRukyatService.rollDariAccelerometer(-9.81, 0, 0, lanskap: true), closeTo(0, 1e-9));
    });

    test('arah kompas dinormalisasi ke 0..360', () {
      expect(KameraRukyatService.normalisasiArah(-130), closeTo(230, 1e-9));
      expect(KameraRukyatService.normalisasiArah(370), closeTo(10, 1e-9));
    });
  });

  group('Kamera Rukyat: umur bulan', () {
    // Ijtimak 9 Des 2026 sekitar 00:52 UTC (bulan baru Desember 2026).
    test('27 Jumadil Akhir 1448 (7 Des 2026 03:15 UTC) belum ijtimak -> umur negatif', () {
      final utc = DateTime.utc(2026, 12, 7, 3, 15);
      final ijtimak = KameraRukyatService.waktuIjtimakTerdekat(utc: utc);
      expect(ijtimak.difference(DateTime.utc(2026, 12, 9, 0, 52)).inMinutes.abs(), lessThan(45));
      expect(KameraRukyatService.umurBulanJam(utc: utc), lessThan(0));
    });

    test('sehari sesudah ijtimak -> umur ~24 jam', () {
      final utc = DateTime.utc(2026, 12, 10, 0, 52);
      expect(KameraRukyatService.umurBulanJam(utc: utc), closeTo(24, 1));
    });
  });
}
