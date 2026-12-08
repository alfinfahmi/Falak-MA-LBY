import 'package:flutter/material.dart';
import '../services/kegiatan_service.dart';
import '../widgets/cadangan_data.dart';
import '../widgets/kegiatan_widgets.dart';
import '../widgets/watermark_footer.dart';

/// Daftar semua catatan kegiatan (yang akan datang & yang sudah lewat).
class KegiatanScreen extends StatefulWidget {
  const KegiatanScreen({super.key});

  @override
  State<KegiatanScreen> createState() => _KegiatanScreenState();
}

class _KegiatanScreenState extends State<KegiatanScreen> {
  List<Kegiatan> _data = [];
  bool _tampilLewat = false;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    final d = await KegiatanService.instance.semua();
    if (mounted) setState(() => _data = d);
  }

  Future<void> _ubah({Kegiatan? k}) async {
    if (await tampilkanFormKegiatan(context, awal: k)) await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final mendatang = _data.where((k) => !k.tanggal.isBefore(hariIni)).toList();
    final lewat = _data.where((k) => k.tanggal.isBefore(hariIni)).toList().reversed.toList();

    Widget daftar(List<Kegiatan> l) => Column(
          children: [
            for (final k in l)
              KartuKegiatan(
                kegiatan: k,
                tampilkanTanggal: true,
                onTap: () => _ubah(k: k),
                onHapus: () async {
                  await KegiatanService.instance.hapus(k.id);
                  await _muat();
                },
              ),
          ],
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Catatan Kegiatan'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'cadang') await bagikanCadangan(context);
              if (v == 'pulih' && await pulihkanCadangan(context)) await _muat();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'cadang', child: Text('Cadangkan (kirim ke WA/Drive)')),
              PopupMenuItem(value: 'pulih', child: Text('Pulihkan dari cadangan')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _ubah(),
        icon: const Icon(Icons.add),
        label: const Text('Kegiatan'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
            children: [
              const Text('Akan datang', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              if (mendatang.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text('Belum ada kegiatan. Tekan "+ Kegiatan", atau ketuk tanggal di Kalender.',
                      style: TextStyle(color: Colors.grey.shade500)),
                ),
              daftar(mendatang),
              if (lewat.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => setState(() => _tampilLewat = !_tampilLewat),
                  icon: Icon(_tampilLewat ? Icons.expand_less : Icons.expand_more),
                  label: Text('Sudah lewat (${lewat.length})'),
                ),
                if (_tampilLewat) daftar(lewat),
              ],
              const SizedBox(height: 16),
              const WatermarkFooter(),
            ],
          ),
        ),
      ),
    );
  }
}
