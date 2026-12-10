import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Foto lampiran kegiatan (undangan, dll.), 10 Des 2026.
///
/// Foto dari kamera/galeri DISALIN ke folder aplikasi "kegiatan_foto/",
/// jadi tetap ada walau foto aslinya dihapus dari galeri. Ukuran diperkecil
/// (sisi terpanjang 1600 px, kualitas 85) supaya hemat memori.
class FotoKegiatan {
  FotoKegiatan._();

  static Future<Directory> _folder() async {
    final dok = await getApplicationDocumentsDirectory();
    final d = Directory('${dok.path}/kegiatan_foto');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Ambil foto dari kamera ([kamera] true) atau galeri; null bila batal.
  static Future<String?> ambil({required bool kamera}) async {
    if (kIsWeb) return null;
    final x = await ImagePicker().pickImage(
      source: kamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (x == null) return null;
    final d = await _folder();
    final ext = x.path.contains('.') ? x.path.substring(x.path.lastIndexOf('.')) : '.jpg';
    final tujuan = '${d.path}/${DateTime.now().microsecondsSinceEpoch}$ext';
    await File(x.path).copy(tujuan);
    return tujuan;
  }

  static Future<void> hapus(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> hapusSemua(Iterable<String> paths) async {
    for (final p in paths) {
      await hapus(p);
    }
  }
}
