import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Versi aplikasi untuk ditampilkan di footer (permintaan alfin 14 Des 2026).
class VersiAplikasi {
  VersiAplikasi._();

  /// Mis. "1.0.53 (54)"; null sampai [muat] selesai.
  static final teks = ValueNotifier<String?>(null);

  static Future<void> muat() async {
    try {
      final info = await PackageInfo.fromPlatform();
      teks.value = info.buildNumber.isEmpty ? info.version : '${info.version} (${info.buildNumber})';
    } catch (_) {}
  }
}
