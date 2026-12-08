import 'package:flutter/material.dart';
import '../services/hijri_service.dart';
import '../theme/app_theme.dart';

/// Lompatan tanggal di Kalender (usulan alfin 8 Des 2026): lompat ke tanggal
/// Masehi, tanggal Hijriah, atau maju/mundur sekian hari dari tanggal acuan.
/// Mengembalikan tanggal Masehi tujuan.
Future<DateTime?> tampilkanLompatTanggal(
  BuildContext context, {
  required DateTime acuan,
  required double lat,
  required double lng,
  required int utcOffset,
  double elevasiM = 0,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _LompatTanggal(acuan: acuan, lat: lat, lng: lng, utcOffset: utcOffset, elevasiM: elevasiM),
  );
}

/// Tanggal Masehi untuk tanggal Hijriah [hari] [bulanH] [tahunH] menurut
/// hisab aplikasi. Null bila bulan itu tidak sampai [hari] (mis. tanggal 30
/// di bulan yang hanya 29 hari).
DateTime? hijriahKeMasehi({
  required int hari,
  required int bulanH,
  required int tahunH,
  required double lat,
  required double lng,
  required int utcOffset,
  double elevasiM = 0,
}) {
  final awal = HijriService.tentukanAwalBulan(
      tahunH: tahunH, bulanH: bulanH, lat: lat, lng: lng, utcOffset: utcOffset, elevasiM: elevasiM);
  final (ty, tb) = bulanH < 12 ? (tahunH, bulanH + 1) : (tahunH + 1, 1);
  final berikut = HijriService.tentukanAwalBulan(
      tahunH: ty, bulanH: tb, lat: lat, lng: lng, utcOffset: utcOffset, elevasiM: elevasiM);
  final t = DateTime(awal.tanggal1.year, awal.tanggal1.month, awal.tanggal1.day + hari - 1);
  final batas = DateTime(berikut.tanggal1.year, berikut.tanggal1.month, berikut.tanggal1.day);
  return t.isBefore(batas) ? t : null;
}

const _bulanH = [
  'Muharram', 'Safar', 'Rabiul Awwal', 'Rabiul Akhir', 'Jumadil Awwal', 'Jumadil Akhir',
  'Rajab', "Sya'ban", 'Ramadhan', 'Syawal', "Dzulqa'dah", 'Dzulhijjah',
];
const _bulanM = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

class _LompatTanggal extends StatefulWidget {
  final DateTime acuan;
  final double lat, lng, elevasiM;
  final int utcOffset;
  const _LompatTanggal({required this.acuan, required this.lat, required this.lng, required this.utcOffset, required this.elevasiM});

  @override
  State<_LompatTanggal> createState() => _LompatTanggalState();
}

class _LompatTanggalState extends State<_LompatTanggal> {
  late final TanggalHijriah _hAcuan = HijriService.instance.konversi(widget.acuan,
      lat: widget.lat, lng: widget.lng, utcOffset: widget.utcOffset, elevasiM: widget.elevasiM);
  late int _hHari = _hAcuan.hari;
  late int _hBulan = _hAcuan.bulanH;
  late final _hTahun = TextEditingController(text: '${_hAcuan.tahunH}');
  final _nHari = TextEditingController(text: '40');
  String? _galat;

  @override
  void dispose() {
    _hTahun.dispose();
    _nHari.dispose();
    super.dispose();
  }

  String _labelM(DateTime t) => '${t.day} ${_bulanM[t.month - 1]} ${t.year}';

  Future<void> _pilihMasehi() async {
    final t = await showDatePicker(
      context: context,
      initialDate: widget.acuan,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      helpText: 'Lompat ke tanggal Masehi',
    );
    if (t != null && mounted) Navigator.pop(context, t);
  }

  void _keHijriah() {
    final th = int.tryParse(_hTahun.text.trim());
    if (th == null || th < 1300 || th > 1700) {
      setState(() => _galat = 'Tahun Hijriah 1300-1700');
      return;
    }
    final t = hijriahKeMasehi(
        hari: _hHari, bulanH: _hBulan, tahunH: th,
        lat: widget.lat, lng: widget.lng, utcOffset: widget.utcOffset, elevasiM: widget.elevasiM);
    if (t == null) {
      setState(() => _galat = '${_bulanH[_hBulan - 1]} $th hanya 29 hari (hisab)');
      return;
    }
    Navigator.pop(context, t);
  }

  void _geser(int arah) {
    final n = int.tryParse(_nHari.text.trim());
    if (n == null || n < 0) {
      setState(() => _galat = 'Isi jumlah hari dengan angka');
      return;
    }
    final a = widget.acuan;
    Navigator.pop(context, DateTime(a.year, a.month, a.day + arah * n));
  }

  @override
  Widget build(BuildContext context) {
    final aksen = Theme.of(context).brightness == Brightness.dark ? AppColors.primaryDark : AppColors.emerald;
    Widget judul(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 6),
          child: Text(t, style: TextStyle(fontWeight: FontWeight.bold, color: aksen)),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Lompat ke Tanggal', style: AppTypography.headlineMd()),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => Navigator.pop(context, DateTime.now()),
                  icon: const Icon(Icons.today),
                  label: const Text('Hari ini'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _pilihMasehi,
                  icon: const Icon(Icons.calendar_month),
                  label: const Text('Pilih tanggal Masehi'),
                ),
              ],
            ),
            judul('Tanggal Hijriah'),
            Row(
              children: [
                SizedBox(
                  width: 70,
                  child: DropdownButtonFormField<int>(
                    initialValue: _hHari,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tgl', border: OutlineInputBorder(), isDense: true),
                    items: [for (var i = 1; i <= 30; i++) DropdownMenuItem(value: i, child: Text('$i'))],
                    onChanged: (v) => setState(() => _hHari = v ?? 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _hBulan,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Bulan', border: OutlineInputBorder(), isDense: true),
                    items: [for (var i = 1; i <= 12; i++) DropdownMenuItem(value: i, child: Text(_bulanH[i - 1]))],
                    onChanged: (v) => setState(() => _hBulan = v ?? 1),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 80,
                  child: TextField(
                    controller: _hTahun,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Tahun H', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(onPressed: _keHijriah, child: const Text('Lompat')),
            ),
            judul('Maju / mundur dari ${_labelM(widget.acuan)}'),
            Row(
              children: [
                SizedBox(
                  width: 90,
                  child: TextField(
                    controller: _nHari,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Jumlah hari', border: OutlineInputBorder(), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => _geser(-1), child: const Text('Mundur')),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () => _geser(1), child: const Text('Maju')),
              ],
            ),
            if (_galat != null) ...[
              const SizedBox(height: 10),
              Text(_galat!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }
}
