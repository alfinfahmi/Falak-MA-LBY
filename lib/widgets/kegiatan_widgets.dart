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
  late DateTime _tanggal = widget.tanggal;
  late int? _menit = widget.awal == null ? 7 * 60 : widget.awal!.menitPengingat;
  bool _menyimpan = false;

  @override
  void dispose() {
    _judul.dispose();
    _catatan.dispose();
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
    ));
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
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.event_rounded, color: aksen),
              title: Text(labelTanggalKegiatan(_tanggal)),
              trailing: const Text('Ubah'),
              onTap: _pilihTanggal,
            ),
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
      if (k.catatan.isNotEmpty) k.catatan,
    ];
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
        subtitle: sub.isEmpty ? null : Text(sub.join('\n')),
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
