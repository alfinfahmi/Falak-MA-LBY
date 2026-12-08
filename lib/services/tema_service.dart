import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';

/// Menyimpan & menerapkan tema warna aplikasi (8 Des 2026).
class TemaService {
  TemaService._();
  static final instance = TemaService._();

  static const _boxName = 'tampilan';
  static const _kunci = 'tema_warna';

  /// Berubah setiap kali tema diganti; MaterialApp dibangun ulang penuh.
  final ValueNotifier<String> kodeAktif = ValueNotifier('hijau');

  /// True bila tema diganti saat aplikasi berjalan (agar setelah dibangun
  /// ulang langsung ke Beranda, tidak ke layar pembuka).
  bool pernahDiganti = false;

  Future<Box> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox(_boxName);
    return Hive.box(_boxName);
  }

  Future<void> muat() async {
    try {
      final box = await _box();
      final t = TemaWarna.dariKode(box.get(_kunci) as String?);
      AppColors.tema = t;
      kodeAktif.value = t.kode;
    } catch (_) {}
  }

  Future<void> pilih(TemaWarna t) async {
    AppColors.tema = t;
    pernahDiganti = true;
    kodeAktif.value = t.kode;
    try {
      final box = await _box();
      await box.put(_kunci, t.kode);
    } catch (_) {}
  }
}
