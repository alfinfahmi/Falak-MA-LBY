import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Pengambilan posisi GPS yang tahan gagal (10 Des 2026, laporan alfin:
/// "update GPS ... gk sukses", padahal versi awal langsung otomatis).
///
/// Dulu `Geolocator.getCurrentPosition()` dipanggil tanpa batas waktu dan
/// dengan akurasi "best": di dalam ruangan / HP tanpa layanan Google bisa
/// menunggu tanpa akhir sehingga lokasi tidak pernah diperbarui. Sekarang
/// dicoba bertahap:
/// 1. akurasi tinggi, maks. 15 detik;
/// 2. akurasi sedang lewat LocationManager Android (tanpa Google Play
///    Services), maks. 15 detik;
/// 3. posisi terakhir yang diketahui HP (bila ada).
/// Bila semuanya gagal, galat langkah pertama dilempar ulang.
Future<Position> ambilPosisiGps() async {
  Object? galatPertama;
  try {
    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 15),
    );
  } catch (e) {
    galatPertama = e;
  }
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        forceAndroidLocationManager: true,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (_) {}
  }
  if (!kIsWeb) {
    try {
      final terakhir = await Geolocator.getLastKnownPosition();
      if (terakhir != null) return terakhir;
    } catch (_) {}
  }
  throw galatPertama;
}
