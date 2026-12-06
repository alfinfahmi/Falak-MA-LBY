import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pencari_kecamatan/services/as_syahru_service.dart';
import 'package:pencari_kecamatan/services/hisab_ephemeris_service.dart';
import 'package:pencari_kecamatan/services/meeus_hisab_service.dart';

/// Elongasi Mar'i (toposentrik) -- koreksi pengguna "elongasi Hak/Mar".
/// Uji konsistensi: elongasi hakiki yg dihitung ulang dari koordinat
/// horizon harus mendekati elongasi geosentrik tiap metode, dan elongasi
/// mar'i harus sedikit lebih kecil (parallaks menurunkan bulan ke arah
/// matahari yg berada di bawahnya saat ghurub).
void main() {
  setUpAll(() {
    for (final tahun in [2026, 2027]) {
      HisabEphemerisService.muatDariTeks(tahun, File('assets/data/ephemeris/$tahun.csv').readAsStringSync());
    }
  });

  const lat = -7.7130861, lng = 112.205775, elev = 111.0; // Badas, Kediri

  test("Ephemeris Sya'ban 1448", () {
    final ij = HisabEphemerisService.cariIjtimakUtc(tahunH: 1448, bulanH: 8);
    final h = HisabEphemerisService.hitung(ijtimakUtc: ij, lat: lat, lng: lng, elevasiM: elev, utcOffset: 7);
    // ignore: avoid_print
    print('EPH hakiki=${h.elongasi} horizon=${h.elongasiHakikiDariHorizon} mari=${h.elongasiMari}');
    expect(h.elongasiHakikiDariHorizon, closeTo(h.elongasi, 0.05));
    expect(h.elongasiMari, lessThan(h.elongasi));
    expect(h.elongasi - h.elongasiMari, inInclusiveRange(0.3, 1.2));
  });

  test("Meeus & As-Syahru Sya'ban 1448", () {
    final ij = MeeusHisabService.cariIjtimakUtc(tahunH: 1448, bulanH: 8);
    for (final h in [
      MeeusHisabService.hitung(ijtimakUtc: ij, lat: lat, lng: lng, elevasiM: elev, utcOffset: 7),
      AsSyahruService.hitung(ijtimakUtc: ij, lat: lat, lng: lng, elevasiM: elev, utcOffset: 7),
    ]) {
      // ignore: avoid_print
      print('${h.namaMetode} hakiki=${h.elongasi} horizon=${h.elongasiHakikiDariHorizon} mari=${h.elongasiMari}');
      // Konvensi azimut/tinggi matahari tiap metode sedikit berbeda, jadi
      // elongasi dari koordinat horizon tidak persis sama -- karena itu
      // elongasiMari hanya memakai SELISIH akibat parallaks.
      expect(h.elongasiHakikiDariHorizon, closeTo(h.elongasi, 0.5));
      expect(h.elongasiMari, lessThan(h.elongasi));
      expect(h.elongasi - h.elongasiMari, inInclusiveRange(0.3, 1.2));
    }
  });
}
