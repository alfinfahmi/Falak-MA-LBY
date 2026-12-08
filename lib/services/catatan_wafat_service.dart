import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import 'kegiatan_service.dart';

/// Satu catatan almarhum/almarhumah untuk menu Hitungan Wafat.
class CatatanWafat {
  final String id;
  final String nama;
  final DateTime tanggalWafat;
  final bool setelahMaghrib;
  final String keterangan;

  const CatatanWafat({
    required this.id,
    required this.nama,
    required this.tanggalWafat,
    this.setelahMaghrib = false,
    this.keterangan = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'nama': nama,
        'tanggal': '${tanggalWafat.year.toString().padLeft(4, '0')}-'
            '${tanggalWafat.month.toString().padLeft(2, '0')}-'
            '${tanggalWafat.day.toString().padLeft(2, '0')}',
        'maghrib': setelahMaghrib,
        'ket': keterangan,
      };

  factory CatatanWafat.fromJson(Map<String, dynamic> j) {
    final p = (j['tanggal'] as String).split('-').map(int.parse).toList();
    return CatatanWafat(
      id: j['id'] as String,
      nama: (j['nama'] as String?) ?? '',
      tanggalWafat: DateTime(p[0], p[1], p[2]),
      setelahMaghrib: (j['maghrib'] as bool?) ?? false,
      keterangan: (j['ket'] as String?) ?? '',
    );
  }
}

/// Penyimpanan catatan wafat (permintaan alfin 8 Des 2026: "agar catatan
/// wafat tidak hilang"). Tiga lapis:
///  1. Hive di penyimpanan aplikasi (tetap ada saat aplikasi di-update).
///  2. Android Auto Backup (bawaan Android, allowBackup default aktif):
///     data aplikasi ikut dicadangkan ke Google Drive akun HP dan
///     dipulihkan otomatis saat aplikasi diinstal ulang, jika "Cadangan
///     Google" di HP aktif.
///  3. Cadangan manual berupa teks (kirim ke WhatsApp/Drive/email) yang bisa
///     ditempel kembali lewat "Pulihkan" -- bekerja di HP mana pun.
class CatatanWafatService {
  CatatanWafatService._();
  static final instance = CatatanWafatService._();

  static const _boxName = 'catatan_wafat';
  static const penandaCadangan = 'FALAK-MALBY-WAFAT-v1';

  Future<Box<String>> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox<String>(_boxName);
    return Hive.box<String>(_boxName);
  }

  Future<List<CatatanWafat>> semua() async {
    final box = await _box();
    final list = <CatatanWafat>[];
    for (final v in box.values) {
      try {
        list.add(CatatanWafat.fromJson(json.decode(v) as Map<String, dynamic>));
      } catch (_) {}
    }
    list.sort((a, b) => b.tanggalWafat.compareTo(a.tanggalWafat));
    return list;
  }

  Future<void> simpan(CatatanWafat c) async {
    final box = await _box();
    await box.put(c.id, json.encode(c.toJson()));
  }

  Future<void> hapus(String id) async {
    final box = await _box();
    await box.delete(id);
  }

  /// Teks cadangan: penanda + JSON (base64 agar aman ditempel/dikirim).
  /// Sejak 8 Des 2026 cadangan juga memuat catatan kegiatan ([kegiatan]).
  static String keTeksCadangan(List<CatatanWafat> data, {List<Kegiatan> kegiatan = const []}) {
    final isi = json.encode({
      'v': 1,
      'data': data.map((e) => e.toJson()).toList(),
      'kegiatan': kegiatan.map((e) => e.toJson()).toList(),
    });
    return '$penandaCadangan\n${base64.encode(utf8.encode(isi))}';
  }

  /// Baca teks cadangan; boleh berisi teks lain di sekitarnya (mis. pesan
  /// WhatsApp yang diteruskan).
  static List<CatatanWafat> dariTeksCadangan(String teks) => bacaCadangan(teks).wafat;

  static ({List<CatatanWafat> wafat, List<Kegiatan> kegiatan}) bacaCadangan(String teks) {
    final i = teks.indexOf(penandaCadangan);
    if (i < 0) throw const FormatException('Bukan teks cadangan catatan wafat');
    final sisa = teks.substring(i + penandaCadangan.length).trim();
    // Kode base64 ada di satu baris tepat setelah penanda.
    final kode = RegExp(r'^[A-Za-z0-9+/=]+').stringMatch(sisa) ?? '';
    final isi = json.decode(utf8.decode(base64.decode(kode))) as Map<String, dynamic>;
    return (
      wafat: [
        for (final e in (isi['data'] as List? ?? const [])) CatatanWafat.fromJson(e as Map<String, dynamic>),
      ],
      kegiatan: [
        for (final e in (isi['kegiatan'] as List? ?? const [])) Kegiatan.fromJson(e as Map<String, dynamic>),
      ],
    );
  }

  /// Teks cadangan berisi SEMUA catatan wafat + kegiatan di HP ini.
  Future<String> teksCadanganLengkap() async =>
      keTeksCadangan(await semua(), kegiatan: await KegiatanService.instance.semua());

  /// Gabungkan hasil pulihkan; catatan dengan id sama ditimpa. Mengembalikan
  /// jumlah catatan yang dipulihkan.
  Future<({int wafat, int kegiatan})> pulihkan(String teks) async {
    final data = bacaCadangan(teks);
    for (final c in data.wafat) {
      await simpan(c);
    }
    for (final k in data.kegiatan) {
      await KegiatanService.instance.simpan(k);
    }
    return (wafat: data.wafat.length, kegiatan: data.kegiatan.length);
  }
}
