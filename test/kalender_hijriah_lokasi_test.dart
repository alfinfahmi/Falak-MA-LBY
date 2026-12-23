import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pencari_kecamatan/models/kecamatan_model.dart';
import 'package:pencari_kecamatan/screens/hijri_calendar_screen.dart';
import 'package:pencari_kecamatan/services/home_location_service.dart';
import 'package:pencari_kecamatan/services/lokasi_pilihan_service.dart';
import 'package:pencari_kecamatan/widgets/kalender_cetak.dart';

/// Laporan pengguna 23 Des 2026: layar Kalender tidak menampilkan tanggal
/// Hijriah saat GPS gagal, padahal kalender Beranda menampilkannya.
void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('kalender_test');
    Hive.init(dir.path);
  });
  tearDown(() async {
    await Hive.deleteFromDisk();
  });

  Future<void> buka(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2800);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    // GPS mati: izin ditolak permanen.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/geolocator'),
      (call) async => call.method == 'checkPermission' ? 1 : null,
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: HijriCalendarScreen()));
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pump();
  }

  void periksaHijriahTerisi(WidgetTester tester) {
    final sel = tester.widgetList<SelKalenderCetak>(find.byType(SelKalenderCetak)).where((s) => !s.diLuarBulan);
    expect(sel.length, greaterThanOrEqualTo(28));
    expect(sel.every((s) => s.hariHijriah != null), isTrue);
  }

  testWidgets('GPS gagal: memakai titik GPS terakhir', (tester) async {
    await tester.runAsync(() => HomeLocationService()
        .simpanGpsTerakhir(lat: -7.81, lng: 112.0, elevasiM: 70, utcOffset: 7, zonaWaktu: 'WIB'));
    await buka(tester);
    periksaHijriahTerisi(tester);
  });

  testWidgets('lokasi pilihan tanpa zona waktu tetap menampilkan Hijriah', (tester) async {
    await tester.runAsync(() => LokasiPilihanService.instance.simpan(
          LokasiPilihanService.menuKalender,
          KecamatanModel(
            id: 'x', kecamatan: 'Kras', kabupaten: null, provinsi: 'Jawa Timur', lat: -7.9, lng: 112.0,
            latDms: null, lngDms: null, elevasiM: 70, zonaWaktu: null, utcOffset: null,
          ),
        ));
    await buka(tester);
    periksaHijriahTerisi(tester);
  });
}
