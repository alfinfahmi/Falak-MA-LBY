import '../services/foto_kegiatan.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'package:flutter/material.dart';
import '../services/hijri_service.dart';
import '../services/kegiatan_service.dart';
import '../theme/app_theme.dart';

const _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];

String labelTanggalKegiatan(DateTime t) =>
    '${_namaHari[t.weekday - 1]} ${HijriService.hitungPasaran(t)}, ${t.day} ${_namaBulan[t.month - 1]} ${t.year}';

String labelJam(int menit) => '${(menit ~/ 60).toString().padLeft(2, '0')}:${(menit % 60).toString().padLeft(2, '0')}';

/// Form tambah/ubah kegiatan. Mengembalikan true bila tersimpan.
Future<bool> tampilkanFormKegiatan(BuildContext context, {DateTime? tanggal, Kegiatan? awal}) async {
  final hasil = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FormKegiatan(tanggal: awal?.tanggal ?? tanggal ?? DateTime.now(), awal: awal),
  );
  return hasil == true;
}

class _FormKegiatan extends StatefulWidget {
  final DateTime tanggal;
  final Kegiatan? awal;
  const _FormKegiatan({required this.tanggal, this.awal});

  @override
  State<_FormKegiatan> createState() => _FormKegiatanState();
}

class _FormKegiatanState extends State<_FormKegiatan> {
  late final _judul = TextEditingController(text: widget.awal?.judul ?? '');
  late final _catatan = TextEditingController(text: widget.awal?.catatan ?? '');
  late final _lokasi = TextEditingController(text: widget.awal?.lokasi ?? '');
  late int? _menitAcara = widget.awal?.menitAcara;
  late final List<String> _foto = [...?widget.awal?.foto];
  final _fotoBaru = <String>{};
  final _fotoDihapus = <String>[];
  bool _tersimpan = false;
  late DateTime _tanggal = widget.tanggal;
  late int? _menit = widget.awal == null ? 7 * 60 : widget.awal!.menitPengingat;
  bool _menyimpan = false;

  @override
  void dispose() {
    _judul.dispose();
    _catatan.dispose();
    _lokasi.dispose();
    // Form ditutup tanpa simpan: buang foto yang baru ditambahkan.
    if (!_tersimpan) FotoKegiatan.hapusSemua(_fotoBaru);
    super.dispose();
  }

  Future<void> _pilihTanggal() async {
    final t = await showDatePicker(
      context: context,
      initialDate: _tanggal,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (t != null) setState(() => _tanggal = t);
  }

  Future<void> _tambahFoto(bool kamera) async {
    try {
      final p = await FotoKegiatan.ambil(kamera: kamera);
      if (p != null && mounted) {
        setState(() {
          _foto.add(p);
          _fotoBaru.add(p);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengambil foto: $e')));
      }
    }
  }

  void _hapusFoto(String p) {
    setState(() {
      _foto.remove(p);
      if (_fotoBaru.remove(p)) {
        FotoKegiatan.hapus(p);
      } else {
        _fotoDihapus.add(p);
      }
    });
  }

  Future<void> _pilihJamAcara() async {
    final m = _menitAcara ?? 19 * 60;
    final t = await showTimePicker(
      context: context,
      helpText: 'Jam acara',
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) setState(() => _menitAcara = t.hour * 60 + t.minute);
  }

  Future<void> _pilihJam() async {
    final m = _menit ?? 7 * 60;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) setState(() => _menit = t.hour * 60 + t.minute);
  }

  Future<void> _simpan() async {
    if (_judul.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Isi dulu nama kegiatan')));
      return;
    }
    setState(() => _menyimpan = true);
    if (_menit != null) await KegiatanService.instance.mintaIzin();
    await KegiatanService.instance.simpan(Kegiatan(
      id: widget.awal?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      tanggal: _tanggal,
      judul: _judul.text.trim(),
      catatan: _catatan.text.trim(),
      menitPengingat: _menit,
      sumber: widget.awal?.sumber ?? '',
      menitAcara: _menitAcara,
      lokasi: _lokasi.text.trim(),
      foto: List.of(_foto),
    ));
    _tersimpan = true;
    await FotoKegiatan.hapusSemua(_fotoDihapus);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final aksen = Theme.of(context).brightness == Brightness.dark ? AppColors.primaryDark : AppColors.emerald;
    final waktu = _menit == null
        ? null
        : DateTime(_tanggal.year, _tanggal.month, _tanggal.day, _menit! ~/ 60, _menit! % 60);
    final sudahLewat = waktu != null && !waktu.isAfter(DateTime.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.awal == null ? 'Tambah Kegiatan' : 'Ubah Kegiatan', style: AppTypography.headlineMd()),
            const SizedBox(height: 14),
            TextField(
              controller: _judul,
              autofocus: widget.awal == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Kegiatan', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _catatan,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _lokasi,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Lokasi acara (opsional)',
                prefixIcon: Icon(Icons.place_outlined),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_rounded, color: aksen),
              title: Text(labelTanggalKegiatan(_tanggal)),
              trailing: const Text('Ubah'),
              onTap: _pilihTanggal,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.access_time_rounded, color: aksen),
              title: Text(_menitAcara == null ? 'Jam acara (opsional)' : 'Jam acara ${labelJam(_menitAcara!)}'),
              trailing: _menitAcara == null
                  ? const Text('Atur')
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      tooltip: 'Hapus jam acara',
                      onPressed: () => setState(() => _menitAcara = null),
                    ),
              onTap: _pilihJamAcara,
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.photo_library_outlined, color: aksen),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('Foto (undangan, dll.)')),
                  IconButton(
                    icon: const Icon(Icons.photo_camera_outlined),
                    tooltip: 'Ambil dari kamera',
                    onPressed: () => _tambahFoto(true),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    tooltip: 'Pilih dari galeri',
                    onPressed: () => _tambahFoto(false),
                  ),
                ],
              ),
              if (_foto.isNotEmpty)
                SizedBox(
                  height: 92,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final p in _foto)
                        Padding(
                          padding: const EdgeInsets.only(right: 8, top: 4),
                          child: Stack(
                            children: [
                              GestureDetector(
                                onTap: () => lihatFotoKegiatan(context, _foto, _foto.indexOf(p)),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(File(p), width: 84, height: 84, fit: BoxFit.cover,
                                      cacheWidth: 250,
                                      errorBuilder: (_, __, ___) => Container(
                                          width: 84, height: 84, color: Colors.black12,
                                          child: const Icon(Icons.broken_image_outlined))),
                                ),
                              ),
                              Positioned(
                                right: 2,
                                top: 2,
                                child: InkWell(
                                  onTap: () => _hapusFoto(p),
                                  child: Container(
                                    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                    padding: const EdgeInsets.all(3),
                                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(Icons.alarm_rounded, color: aksen),
              title: const Text('Alarm pengingat'),
              subtitle: _menit == null
                  ? const Text('Tidak ada pengingat')
                  : Text(sudahLewat ? 'Jam ${labelJam(_menit!)} (sudah lewat, tidak berbunyi)' : 'Berbunyi jam ${labelJam(_menit!)}'),
              value: _menit != null,
              onChanged: (v) => setState(() => _menit = v ? 7 * 60 : null),
            ),
            if (_menit != null)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _pilihJam,
                  icon: const Icon(Icons.schedule),
                  label: Text('Ganti jam (${labelJam(_menit!)})'),
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _menyimpan ? null : _simpan,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daftar kegiatan pada satu tanggal + tombol tambah (dipakai di detail hari
/// Kalender).
class DaftarKegiatanHari extends StatefulWidget {
  final DateTime tanggal;
  final VoidCallback? onBerubah;
  const DaftarKegiatanHari({super.key, required this.tanggal, this.onBerubah});

  @override
  State<DaftarKegiatanHari> createState() => _DaftarKegiatanHariState();
}

class _DaftarKegiatanHariState extends State<DaftarKegiatanHari> {
  List<Kegiatan> _data = [];

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final d = await KegiatanService.instance.padaTanggal(widget.tanggal);
    if (mounted) setState(() => _data = d);
  }

  Future<void> _ubah({Kegiatan? k}) async {
    final ok = await tampilkanFormKegiatan(context, tanggal: widget.tanggal, awal: k);
    if (ok) {
      await _muat();
      widget.onBerubah?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final aksen = Theme.of(context).brightness == Brightness.dark ? AppColors.primaryDark : AppColors.emerald;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.event_note_rounded, size: 18, color: aksen),
            const SizedBox(width: 6),
            const Expanded(child: Text('Catatan kegiatan', style: TextStyle(fontWeight: FontWeight.bold))),
            TextButton.icon(onPressed: () => _ubah(), icon: const Icon(Icons.add, size: 18), label: const Text('Tambah')),
          ],
        ),
        if (_data.isEmpty)
          Text('Belum ada kegiatan di tanggal ini.', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500)),
        for (final k in _data) KartuKegiatan(kegiatan: k, onTap: () => _ubah(k: k), onHapus: () async {
          await KegiatanService.instance.hapus(k.id);
          await _muat();
          widget.onBerubah?.call();
        }),
      ],
    );
  }
}

class KartuKegiatan extends StatelessWidget {
  final Kegiatan kegiatan;
  final VoidCallback? onTap;
  final VoidCallback? onHapus;
  final bool tampilkanTanggal;
  const KartuKegiatan({super.key, required this.kegiatan, this.onTap, this.onHapus, this.tampilkanTanggal = false});

  @override
  Widget build(BuildContext context) {
    final k = kegiatan;
    final aksen = Theme.of(context).brightness == Brightness.dark ? AppColors.primaryDark : AppColors.emerald;
    final sub = <String>[
      if (tampilkanTanggal) labelTanggalKegiatan(k.tanggal),
      if (k.menitAcara != null || k.lokasi.isNotEmpty)
        [
          if (k.menitAcara != null) 'Acara jam ${labelJam(k.menitAcara!)}',
          if (k.lokasi.isNotEmpty) k.lokasi,
        ].join(' \u2022 '),
      if (k.catatan.isNotEmpty) k.catatan,
    ];
    final adaFoto = !kIsWeb && k.foto.isNotEmpty;
    return Card(
      margin: const EdgeInsets.only(top: 6),
      child: ListTile(
        onTap: onTap,
        dense: true,
        leading: Icon(
          k.menitPengingat != null ? Icons.alarm_on_rounded : Icons.event_note_outlined,
          color: k.menitPengingat != null ? AppColors.gold : aksen,
        ),
        title: Text(
          k.menitPengingat != null ? '${labelJam(k.menitPengingat!)}  ${k.judul}' : k.judul,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: sub.isEmpty && !adaFoto
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sub.isNotEmpty) Text(sub.join('\n')),
                  if (adaFoto)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        children: [
                          for (var i = 0; i < k.foto.length; i++)
                            GestureDetector(
                              onTap: () => lihatFotoKegiatan(context, k.foto, i),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.file(File(k.foto[i]), width: 48, height: 48, fit: BoxFit.cover,
                                    cacheWidth: 150,
                                    errorBuilder: (_, __, ___) => const SizedBox(
                                        width: 48, height: 48, child: Icon(Icons.broken_image_outlined, size: 20))),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
        trailing: onHapus == null
            ? null
            : IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Hapus',
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Hapus kegiatan?'),
                      content: Text('"${k.judul}" dan alarmnya akan dihapus.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
                        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
                      ],
                    ),
                  );
                  if (ok == true) onHapus!();
                },
              ),
      ),
    );
  }
}

/// Tampilkan foto lampiran kegiatan layar penuh (geser antar-foto, cubit
/// untuk memperbesar).
Future<void> lihatFotoKegiatan(BuildContext context, List<String> foto, int awal) {
  return Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: PageView(
        controller: PageController(initialPage: awal),
        children: [
          for (final p in foto)
            InteractiveViewer(
              maxScale: 5,
              child: Center(
                child: Image.file(File(p),
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64)),
              ),
            ),
        ],
      ),
    ),
  ));
}
