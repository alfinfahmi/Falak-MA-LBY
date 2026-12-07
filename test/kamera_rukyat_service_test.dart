import 'dart:math';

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

  group('Kamera Rukyat: azimut kamera dari magnetometer', () {
    // Medan magnet bumi di Jawa: ke utara (horizontal) & sedikit ke atas
    // (belahan selatan, inklinasi ~ -32 derajat -> komponen vertikal ke atas).
    // Dunia: x = timur, y = utara, z = atas.
    List<double> keDevice(List<List<double>> sumbuDevice, List<double> vDunia) =>
        // komponen vDunia pada tiap sumbu device (sumbuDevice dalam koord. dunia)
        [for (final s in sumbuDevice) s[0] * vDunia[0] + s[1] * vDunia[1] + s[2] * vDunia[2]];
    final g = [0.0, 0.0, 9.81];
    final m = [0.0, 33.0, 21.0];

    test('HP tegak potret, kamera ke utara -> 0', () {
      // X device = timur, Y device = atas, Z device = selatan (keluar layar)
      final sumbu = [[1.0, 0.0, 0.0], [0.0, 0.0, 1.0], [0.0, -1.0, 0.0]];
      final a = keDevice(sumbu, g), mm = keDevice(sumbu, m);
      expect(KameraRukyatService.azimutKamera(a[0], a[1], a[2], mm[0], mm[1], mm[2]), closeTo(0, 0.5));
    });

    test('HP hampir datar, kamera mendongak 73 derajat ke azimut 210 -> 210', () {
      double rad(double d) => d * 3.141592653589793 / 180;
      // arah kamera (= -Z device) di dunia
      final az = rad(210), el = rad(73);
      final kamera = [ 
        sin(az) * cos(el), cos(az) * cos(el), sin(el),
      ];
      final zDev = [-kamera[0], -kamera[1], -kamera[2]];
      // Y device = arah "atas layar": tegak lurus kamera, condong ke atas
      final atas = [0.0, 0.0, 1.0];
      final dot = atas[0] * zDev[0] + atas[1] * zDev[1] + atas[2] * zDev[2];
      var yDev = [atas[0] - dot * zDev[0], atas[1] - dot * zDev[1], atas[2] - dot * zDev[2]];
      final ny = sqrt(yDev[0] * yDev[0] + yDev[1] * yDev[1] + yDev[2] * yDev[2]);
      yDev = [yDev[0] / ny, yDev[1] / ny, yDev[2] / ny];
      final xDev = [
        yDev[1] * zDev[2] - yDev[2] * zDev[1],
        yDev[2] * zDev[0] - yDev[0] * zDev[2],
        yDev[0] * zDev[1] - yDev[1] * zDev[0],
      ];
      for (final sumbu in [
        [xDev, yDev, zDev], // potret
        [yDev, [-xDev[0], -xDev[1], -xDev[2]], zDev], // lanskap
      ]) {
        final a = keDevice(sumbu, g), mm = keDevice(sumbu, m);
        expect(KameraRukyatService.azimutKamera(a[0], a[1], a[2], mm[0], mm[1], mm[2]), closeTo(210, 0.5));
        expect(KameraRukyatService.pitchDariAccelerometer(a[0], a[1], a[2]), closeTo(73, 0.5));
      }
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
