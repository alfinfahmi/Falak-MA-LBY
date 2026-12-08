import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Arah hadap perangkat untuk Kompas Kiblat (8 Des 2026).
///
/// Laporan pengguna: "di awal arah kiblat berjalan, kemudian tidak berubah,
/// malah ke arah berlawanan" (tablet/HP lipat, layar diputar). Penyebab
/// di flutter_compass: (1) rotasi layar dibaca dari layar bawaan
/// (DEFAULT_DISPLAY), salah di HP lipat/tablet; (2) saat HP dimiringkan
/// > 45 derajat sumbu acuan dipindah sehingga arah melompat 180 derajat;
/// (3) sensor rotation vector kadang berhenti mengirim data.
///
/// Sekarang arah dihitung sendiri dari accelerometer + magnetometer:
/// - HP mendatar/miring sedang: arah = ke mana SISI ATAS LAYAR menunjuk,
///   memperhitungkan rotasi layar (dibaca dari Activity lewat kanal
///   "falak/tampilan").
/// - HP tegak (> ~60 derajat): arah = ke mana BAGIAN BELAKANG HP menghadap
///   (seperti kamera), sehingga tidak melompat 180 derajat.
/// - Bila data sensor berhenti > 2,5 detik, langganan sensor diulang.
/// - Bila magnetometer tidak ada, kembali ke flutter_compass.
class KompasService {
  static const _kanal = MethodChannel('falak/tampilan');

  /// Rotasi layar 0..3 (Surface.ROTATION_0/90/180/270) dari Activity.
  static Future<int> rotasiLayar() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return 0;
    try {
      return (await _kanal.invokeMethod<int>('rotasi')) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Arah (0..360 dari Utara) yang ditunjuk perangkat.
  /// a = accelerometer (menunjuk ke atas saat diam), m = magnetometer,
  /// keduanya dalam sumbu perangkat; [rotasi] = rotasi layar 0..3.
  @visibleForTesting
  static double? hitungArah(List<double> a, List<double> m, int rotasi) {
    // Timur = M x G, Utara = G x Timur (G = a ternormalisasi, ke atas).
    var ex = m[1] * a[2] - m[2] * a[1];
    var ey = m[2] * a[0] - m[0] * a[2];
    var ez = m[0] * a[1] - m[1] * a[0];
    final nE = sqrt(ex * ex + ey * ey + ez * ez);
    final nG = sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
    if (nE < 1e-6 || nG < 1e-6) return null;
    ex /= nE; ey /= nE; ez /= nE;
    final gx = a[0] / nG, gy = a[1] / nG, gz = a[2] / nG;
    final nx = gy * ez - gz * ey;
    final ny = gz * ex - gx * ez;
    final nz = gx * ey - gy * ex;

    // Sumbu "atas layar" dalam sumbu perangkat menurut rotasi layar.
    final (ux, uy) = switch (rotasi & 3) {
      1 => (-1.0, 0.0),
      2 => (0.0, -1.0),
      3 => (1.0, 0.0),
      _ => (0.0, 1.0),
    };
    // HP tegak (layar menghadap pengguna): pakai arah belakang HP (-Z).
    final tegak = gz.abs() < 0.5;
    final (vx, vy, vz) = tegak ? (0.0, 0.0, -1.0) : (ux, uy, 0.0);
    final timur = vx * ex + vy * ey + vz * ez;
    final utara = vx * nx + vy * ny + vz * nz;
    if (sqrt(timur * timur + utara * utara) < 0.05) return null;
    final d = atan2(timur, utara) * 180 / pi;
    return (d % 360 + 360) % 360;
  }

  /// Aliran arah perangkat (derajat 0..360), sudah dihaluskan.
  static Stream<double> arah() {
    late StreamController<double> c;
    StreamSubscription? subA, subM, subF;
    Timer? pengawas, cekRotasi;
    List<double>? a, m;
    var rotasi = 0;
    DateTime terakhir = DateTime.now();
    double? halus;
    var pakaiCadangan = false;

    void kirim(double d) {
      // Penghalusan melingkar (aman di sekitar 0/360).
      if (halus == null) {
        halus = d;
      } else {
        var selisih = (d - halus!) % 360;
        if (selisih > 180) selisih -= 360;
        if (selisih < -180) selisih += 360;
        halus = ((halus! + selisih * 0.2) % 360 + 360) % 360;
      }
      if (!c.isClosed) c.add(halus!);
    }

    void cadangan() {
      if (pakaiCadangan) return;
      pakaiCadangan = true;
      subA?.cancel();
      subM?.cancel();
      final ev = FlutterCompass.events;
      if (ev == null) {
        c.addError(StateError('Sensor kompas tidak tersedia'));
        return;
      }
      subF = ev.listen((e) {
        if (e.heading != null) kirim((e.heading! % 360 + 360) % 360);
      }, onError: c.addError);
    }

    void langgan() {
      subA?.cancel();
      subM?.cancel();
      subA = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        final baru = [e.x, e.y, e.z];
        a = a == null ? baru : [for (var i = 0; i < 3; i++) a![i] + (baru[i] - a![i]) * 0.25];
      }, onError: (_) => cadangan());
      subM = magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
        terakhir = DateTime.now();
        final baru = [e.x, e.y, e.z];
        m = m == null ? baru : [for (var i = 0; i < 3; i++) m![i] + (baru[i] - m![i]) * 0.25];
        if (a != null) {
          final d = hitungArah(a!, m!, rotasi);
          if (d != null) kirim(d);
        }
      }, onError: (_) => cadangan());
    }

    c = StreamController<double>(
      onListen: () {
        rotasiLayar().then((r) => rotasi = r);
        langgan();
        // Rotasi layar bisa berubah saat HP/tablet diputar.
        cekRotasi = Timer.periodic(const Duration(seconds: 1), (_) async => rotasi = await rotasiLayar());
        pengawas = Timer.periodic(const Duration(milliseconds: 1500), (_) {
          if (pakaiCadangan) return;
          final diam = DateTime.now().difference(terakhir);
          if (m == null && diam > const Duration(seconds: 3)) {
            cadangan(); // magnetometer tidak pernah mengirim data
          } else if (diam > const Duration(milliseconds: 2500)) {
            terakhir = DateTime.now();
            langgan(); // sensor berhenti -> langganan diulang
          }
        });
      },
      onCancel: () {
        subA?.cancel();
        subM?.cancel();
        subF?.cancel();
        pengawas?.cancel();
        cekRotasi?.cancel();
      },
    );
    return c.stream;
  }
}
