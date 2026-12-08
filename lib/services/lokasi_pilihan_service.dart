import 'package:hive_flutter/hive_flutter.dart';
import '../models/kecamatan_model.dart';

/// Menyimpan lokasi yang dipilih pengguna agar tidak hilang saat aplikasi
/// ditutup (laporan alfin 8 Des 2026: "pengaturan user juga dibuat bisa
/// disave", "ketika menambahkan koordinat lokasi juga tersimpan").
///
/// - Lokasi pilihan per menu (Hisab Awal Bulan, Kalender, Kamera Rukyat,
///   Kalkulator, Tabel Ijtimak): dipakai lagi saat menu dibuka ulang.
///   Memilih "Gunakan Lokasi GPS" menghapus pilihan itu.
/// - Daftar "Lokasi Tersimpan": koordinat yang diketik manual dan lokasi
///   yang pernah dipilih, tampil di lembar Pilih Lokasi.
class LokasiPilihanService {
  LokasiPilihanService._();
  static final instance = LokasiPilihanService._();

  static const _boxName = 'lokasi_pilihan';
  static const _kunciDaftar = '_daftar_tersimpan';
  static const _maksDaftar = 30;

  static const menuBeranda = 'beranda';
  static const menuHisab = 'hisab_awal_bulan';
  static const menuKalender = 'kalender';
  static const menuKamera = 'kamera_rukyat';
  static const menuKalkulator = 'kalkulator';
  static const menuIjtimak = 'tabel_ijtimak';

  Future<Box> _box() async {
    if (!Hive.isBoxOpen(_boxName)) return Hive.openBox(_boxName);
    return Hive.box(_boxName);
  }

  static Map<String, dynamic> keMap(KecamatanModel k) => {
        'id': k.id,
        'kecamatan': k.kecamatan,
        'kabupaten': k.kabupaten,
        'provinsi': k.provinsi,
        'lat': k.lat,
        'lng': k.lng,
        'lat_dms': k.latDms,
        'lng_dms': k.lngDms,
        'elevasi_m': k.elevasiM,
        'zona_waktu': k.zonaWaktu,
        'utc_offset': k.utcOffset,
        'kelurahan': k.kelurahan,
      };

  static KecamatanModel? dariMap(Object? v) {
    if (v is! Map) return null;
    try {
      final m = Map<String, dynamic>.from(v);
      return KecamatanModel(
        id: m['id'] as String,
        kecamatan: m['kecamatan'] as String,
        kabupaten: m['kabupaten'] as String?,
        provinsi: m['provinsi'] as String,
        lat: (m['lat'] as num).toDouble(),
        lng: (m['lng'] as num).toDouble(),
        latDms: m['lat_dms'] as String?,
        lngDms: m['lng_dms'] as String?,
        elevasiM: (m['elevasi_m'] as num?)?.toInt(),
        zonaWaktu: m['zona_waktu'] as String?,
        utcOffset: (m['utc_offset'] as num?)?.toInt(),
        kelurahan: m['kelurahan'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Lokasi pilihan terakhir untuk [menu], atau null (pakai GPS).
  Future<KecamatanModel?> ambil(String menu) async {
    try {
      return dariMap((await _box()).get(menu));
    } catch (_) {
      return null;
    }
  }

  /// Simpan pilihan [menu]; sekaligus masuk daftar Lokasi Tersimpan.
  Future<void> simpan(String menu, KecamatanModel lokasi) async {
    try {
      await (await _box()).put(menu, keMap(lokasi));
      await tambahKeDaftar(lokasi);
    } catch (_) {}
  }

  /// Pengguna kembali memakai GPS untuk [menu].
  Future<void> hapus(String menu) async {
    try {
      await (await _box()).delete(menu);
    } catch (_) {}
  }

  Future<List<KecamatanModel>> daftar() async {
    try {
      final raw = (await _box()).get(_kunciDaftar);
      if (raw is! List) return [];
      return raw.map(dariMap).whereType<KecamatanModel>().toList();
    } catch (_) {
      return [];
    }
  }

  /// Taruh [lokasi] paling atas daftar (lokasi sama/berdekatan diganti).
  Future<void> tambahKeDaftar(KecamatanModel lokasi) async {
    final lama = await daftar();
    final baru = <KecamatanModel>[
      lokasi,
      ...lama.where((k) => !_sama(k, lokasi)),
    ].take(_maksDaftar).toList();
    try {
      await (await _box()).put(_kunciDaftar, baru.map(keMap).toList());
    } catch (_) {}
  }

  Future<void> hapusDariDaftar(KecamatanModel lokasi) async {
    final baru = (await daftar()).where((k) => !_sama(k, lokasi)).toList();
    try {
      await (await _box()).put(_kunciDaftar, baru.map(keMap).toList());
    } catch (_) {}
  }

  static bool _sama(KecamatanModel a, KecamatanModel b) =>
      a.id == b.id ||
      ((a.lat - b.lat).abs() < 1e-5 && (a.lng - b.lng).abs() < 1e-5);
}
