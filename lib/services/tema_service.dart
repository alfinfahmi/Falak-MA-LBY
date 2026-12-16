import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';

/// Menyimpan & menerapkan tema warna aplikasi (8 Des 2026).
class TemaService {
  TemaService._();
  static final instance = TemaService._();

  static const _boxName = 'tampilan';
  static const _kunci = 'tema_warna';
  static const _kunciFormat24 = 'format_24_jam';
  static const _kunciFormat24Istiwa = 'format_24_jam_istiwa';

  /// Format jam Beranda: true = 24 jam, false = 12 jam. Disimpan agar tidak
  /// kembali ke 24 jam setiap aplikasi dibuka (laporan alfin 8 Des 2026).
  /// Berlaku untuk jam WIB/WITA/WIT dan jam-jam waktu shalat.
  final ValueNotifier<bool> format24Jam = ValueNotifier(true);

  /// Format jam Istiwa', TERPISAH dari WIB (15 Des 2026, laporan alfin:
  /// mengganti format WIS ikut mengubah WIB). Bawaan: sama dengan WIB.
  final ValueNotifier<bool> format24JamIstiwa = ValueNotifier(true);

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
      format24Jam.value = box.get(_kunciFormat24, defaultValue: true) as bool;
      format24JamIstiwa.value = box.get(_kunciFormat24Istiwa, defaultValue: format24Jam.value) as bool;
    } catch (_) {}
  }

  /// Mode terang/gelap terakhir yang dipilih pengguna (dulu tidak disimpan,
  /// selalu kembali ke "ikut sistem" saat aplikasi dibuka ulang).
  ThemeMode modeTemaTersimpan() {
    try {
      final v = Hive.box(_boxName).get('mode_tema') as String?;
      return ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> simpanModeTema(ThemeMode mode) => simpan('mode_tema', mode.name);

  /// Pengaturan kecil lain (mode kamera, mode kompas, dll.) di box yang sama.
  /// Kotak sudah dibuka oleh [muat] di main(), jadi bisa dibaca sinkron.
  T baca<T>(String kunci, T bawaan) {
    try {
      final v = Hive.box(_boxName).get(kunci);
      return v is T ? v : bawaan;
    } catch (_) {
      return bawaan;
    }
  }

  Future<void> simpan(String kunci, Object? nilai) async {
    try {
      final box = await _box();
      await box.put(kunci, nilai);
    } catch (_) {}
  }

  Future<void> simpanFormat24Jam(bool nilai) async {
    format24Jam.value = nilai;
    try {
      final box = await _box();
      await box.put(_kunciFormat24, nilai);
    } catch (_) {}
  }

  Future<void> simpanFormat24JamIstiwa(bool nilai) async {
    format24JamIstiwa.value = nilai;
    try {
      final box = await _box();
      await box.put(_kunciFormat24Istiwa, nilai);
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
