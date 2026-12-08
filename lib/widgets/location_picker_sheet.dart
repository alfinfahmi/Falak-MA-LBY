import 'package:flutter/material.dart';
import '../models/kecamatan_model.dart';
import '../services/app_data_service.dart';
import '../services/custom_point_service.dart';
import '../services/lokasi_pilihan_service.dart';
import '../theme/app_theme.dart';

/// Sentinel dikembalikan saat pengguna memilih "Gunakan Lokasi GPS",
/// dibedakan dari null (dismiss tanpa memilih apa pun) dan dari
/// KecamatanModel (memilih lokasi tertentu lewat pencarian).
const kPilihGpsSentinel = 'GUNAKAN_GPS';

/// Bottom sheet untuk memilih lokasi: cari kecamatan ATAU pakai GPS
/// perangkat langsung. Dipakai di widget waktu shalat Home dan layar
/// Ekspor Jadwal Shalat -- satu komponen, satu pengalaman konsisten.
///
/// Mengembalikan salah satu dari: `null` (dibatalkan), [kPilihGpsSentinel]
/// (String, kalau pengguna pilih GPS), atau [KecamatanModel] (kalau
/// pengguna pilih hasil pencarian).
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({super.key, this.judul = 'Pilih Lokasi'});

  final String judul;

  static Future<Object?> show(BuildContext context, {String judul = 'Pilih Lokasi'}) {
    return showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      builder: (context) => LocationPickerSheet(judul: judul),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  final _controller = TextEditingController();
  List<KecamatanModel> _hasil = [];
  List<KecamatanModel> _tersimpan = [];
  bool _mencari = false;

  @override
  void initState() {
    super.initState();
    _muatTersimpan();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _muatTersimpan() async {
    final d = await LokasiPilihanService.instance.daftar();
    if (mounted) setState(() => _tersimpan = d);
  }

  Future<void> _cari(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _hasil = []);
      return;
    }
    setState(() => _mencari = true);
    final hasil = await AppDataService.instance.search(query, limit: 20);
    // Lokasi tersimpan & titik kustom (Tambah Titik) ikut dicari.
    final q = query.toLowerCase().trim();
    final tersimpan = _tersimpan.where((k) =>
        k.kecamatan.toLowerCase().contains(q) ||
        (k.kabupaten?.toLowerCase().contains(q) ?? false) ||
        k.provinsi.toLowerCase().contains(q));
    final kustom = await _cariTitikKustom(query);
    if (mounted) {
      setState(() {
        _hasil = [...tersimpan, ...kustom, ...hasil];
        _mencari = false;
      });
    }
  }

  Future<List<KecamatanModel>> _cariTitikKustom(String query) async {
    try {
      final hasil = await CustomPointService().search(query);
      return hasil.map((p) {
        final induk = AppDataService.instance.findById(p.kecamatanId);
        return KecamatanModel(
          id: 'custom_${p.id}',
          kecamatan: '${p.nama} (Titik Kustom)',
          kabupaten: p.kabupatenNama,
          provinsi: p.provinsiNama,
          lat: p.lat,
          lng: p.lng,
          latDms: null,
          lngDms: null,
          elevasiM: p.elevasiM,
          zonaWaktu: induk?.zonaWaktu,
          utcOffset: induk?.utcOffset,
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _pilih(KecamatanModel k) async {
    await LokasiPilihanService.instance.tambahKeDaftar(k);
    if (mounted) Navigator.of(context).pop(k);
  }

  Future<void> _koordinatManual() async {
    final hasil = await showDialog<KecamatanModel>(
      context: context,
      builder: (_) => const _DialogKoordinatManual(),
    );
    if (hasil != null) await _pilih(hasil);
  }

  Future<void> _hapusTersimpan(KecamatanModel k) async {
    await LokasiPilihanService.instance.hapusDariDaftar(k);
    await _muatTersimpan();
  }

  @override
  Widget build(BuildContext context) {
    // Tinggi TETAP (bukan DraggableScrollableSheet yang ukurannya dinamis)
    // -- DraggableScrollableSheet punya riwayat masalah dikenal: saat
    // keyboard muncul/berubah tinggi, ia bisa memicu rebuild total pada
    // konten di dalamnya, yang membuat fokus TextField hilang setiap kali
    // (gejala: keyboard langsung tertutup tiap ketik satu huruf). Struktur
    // tetap ini menghilangkan seluruh sumber masalah tersebut.
    final tinggiLayar = MediaQuery.of(context).size.height;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: tinggiLayar * 0.7,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.judul, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pop(kPilihGpsSentinel),
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: const Text('Gunakan Lokasi GPS Perangkat'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.emerald,
                  side: BorderSide(color: AppColors.emerald),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  minimumSize: const Size(double.infinity, 0),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _koordinatManual,
                icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                label: const Text('Masukkan Koordinat Manual'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.emerald,
                  side: BorderSide(color: AppColors.emerald),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  minimumSize: const Size(double.infinity, 0),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: const [
                  Expanded(child: Divider()),
                  Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('atau cari alamat', style: TextStyle(fontSize: 11, color: Colors.grey))),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _controller,
                autofocus: false,
                onChanged: _cari,
                decoration: InputDecoration(
                  hintText: 'Cari kecamatan, kabupaten...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _mencari
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _controller.text.trim().isEmpty
                    ? ListView(
                        children: [
                          if (_tersimpan.isNotEmpty)
                            const Padding(
                              padding: EdgeInsets.fromLTRB(4, 6, 4, 2),
                              child: Text('Lokasi tersimpan',
                                  style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.w600)),
                            ),
                          for (final item in _tersimpan)
                            ListTile(
                              dense: true,
                              leading: Icon(
                                  item.id.startsWith('manual_') ? Icons.edit_location_alt_outlined : Icons.history_rounded),
                              title: Text(item.kecamatan),
                              subtitle: Text(_subjudul(item)),
                              trailing: IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                tooltip: 'Hapus dari daftar',
                                onPressed: () => _hapusTersimpan(item),
                              ),
                              onTap: () => _pilih(item),
                            ),
                        ],
                      )
                    : ListView.builder(
                        itemCount: _hasil.length,
                        itemBuilder: (context, i) {
                          final item = _hasil[i];
                          return ListTile(
                            leading: const Icon(Icons.location_on_outlined),
                            title: Text(item.kecamatan),
                            subtitle: Text(_subjudul(item)),
                            onTap: () => _pilih(item),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _subjudul(KecamatanModel k) {
  if (k.id.startsWith('manual_')) {
    return '${k.lat.toStringAsFixed(5)}, ${k.lng.toStringAsFixed(5)}'
        '${k.elevasiM != null ? ' \u2022 ${k.elevasiM} m' : ''}'
        '${k.zonaWaktu != null ? ' \u2022 ${k.zonaWaktu}' : ''}';
  }
  return '${k.kabupaten ?? '-'}, ${k.provinsi}';
}

/// Membaca lintang/bujur: desimal ("-7.8123" / "-7,8123") atau DMS
/// ("7 48 44.3 S", "7°48'44\" LS", "112 1 30 BT"). LS/S/BB/W = negatif.
double? bacaKoordinat(String teks) {
  var t = teks.trim().toUpperCase();
  if (t.isEmpty) return null;
  var tanda = 1.0;
  final akhiran = RegExp(r'\s*(LS|LU|BT|BB|S|N|E|W|U|T|B)$');
  final m = akhiran.firstMatch(t);
  if (m != null) {
    final a = m.group(1)!;
    if (a == 'LS' || a == 'S' || a == 'BB' || a == 'W' || a == 'B') tanda = -1;
    t = t.substring(0, m.start);
  }
  final angka = RegExp(r'-?\d+(?:[.,]\d+)?')
      .allMatches(t)
      .map((x) => double.parse(x.group(0)!.replaceAll(',', '.')))
      .toList();
  if (angka.isEmpty || angka.length > 3) return null;
  final negatif = angka.first < 0;
  var nilai = angka.first.abs();
  if (angka.length > 1) nilai += angka[1] / 60;
  if (angka.length > 2) nilai += angka[2] / 3600;
  return (negatif ? -1 : 1) * tanda * nilai;
}

class _DialogKoordinatManual extends StatefulWidget {
  const _DialogKoordinatManual();

  @override
  State<_DialogKoordinatManual> createState() => _DialogKoordinatManualState();
}

class _DialogKoordinatManualState extends State<_DialogKoordinatManual> {
  final _nama = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _elevasi = TextEditingController();
  String _zona = 'WIB';
  String? _galat;

  static const _offset = {'WIB': 7, 'WITA': 8, 'WIT': 9};

  @override
  void dispose() {
    for (final c in [_nama, _lat, _lng, _elevasi]) {
      c.dispose();
    }
    super.dispose();
  }

  void _simpan() {
    final lat = bacaKoordinat(_lat.text);
    final lng = bacaKoordinat(_lng.text);
    if (lat == null || lat.abs() > 90) {
      setState(() => _galat = 'Lintang tidak valid (contoh: -7.8123 atau 7 48 44 LS)');
      return;
    }
    if (lng == null || lng.abs() > 180) {
      setState(() => _galat = 'Bujur tidak valid (contoh: 112.0251 atau 112 1 30 BT)');
      return;
    }
    final elev = int.tryParse(_elevasi.text.trim()) ?? double.tryParse(_elevasi.text.trim().replaceAll(',', '.'))?.round();
    final nama = _nama.text.trim().isEmpty ? 'Koordinat Manual' : _nama.text.trim();
    Navigator.of(context).pop(KecamatanModel(
      id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
      kecamatan: nama,
      kabupaten: null,
      provinsi: 'Koordinat manual',
      lat: lat,
      lng: lng,
      latDms: null,
      lngDms: null,
      elevasiM: elev ?? 0,
      zonaWaktu: _zona,
      utcOffset: _offset[_zona],
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Koordinat Manual'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _nama, decoration: const InputDecoration(labelText: 'Nama lokasi (mis. Masjid ...)')),
            TextField(
              controller: _lat,
              decoration: const InputDecoration(labelText: 'Lintang', hintText: '-7.8123  atau  7 48 44 LS'),
            ),
            TextField(
              controller: _lng,
              decoration: const InputDecoration(labelText: 'Bujur', hintText: '112.0251  atau  112 1 30 BT'),
            ),
            TextField(
              controller: _elevasi,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Ketinggian (m)', hintText: '0'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Zona waktu  '),
                DropdownButton<String>(
                  value: _zona,
                  items: [for (final z in _offset.keys) DropdownMenuItem(value: z, child: Text(z))],
                  onChanged: (v) => setState(() => _zona = v ?? 'WIB'),
                ),
              ],
            ),
            if (_galat != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_galat!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        FilledButton(onPressed: _simpan, child: const Text('Simpan & Pakai')),
      ],
    );
  }
}
