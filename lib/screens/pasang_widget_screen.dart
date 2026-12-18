import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:home_widget/home_widget.dart';
import '../theme/app_theme.dart';
import '../widgets/watermark_footer.dart';
import '../widgets/warna_widget_sheet.dart';

/// Menu "Pasang Widget" (16 Des 2026, permintaan alfin): memasang widget
/// langsung dari aplikasi (Android 8+, launcher yang mendukung), panduan
/// manual untuk HP lama, dan tombol "Atur" untuk tiap widget yang sudah
/// terpasang -- berguna di Android 11 ke bawah yang tidak punya menu edit
/// saat widget ditekan lama.
class PasangWidgetScreen extends StatefulWidget {
  const PasangWidgetScreen({super.key});

  @override
  State<PasangWidgetScreen> createState() => _PasangWidgetScreenState();
}

class _JenisWidget {
  final String kelas, nama, keterangan, gambar, ukuran;
  const _JenisWidget(this.kelas, this.nama, this.keterangan, this.gambar, this.ukuran);
}

class _PasangWidgetScreenState extends State<PasangWidgetScreen> {
  static const _kanal = MethodChannel('falak/widget');
  static const _jenis = [
    _JenisWidget('WidgetJadwalProvider', 'Jadwal Shalat',
        "Jam besar, hitung mundur ke waktu berikutnya, lokasi, dan jadwal 8 waktu. Bisa dalam WIB atau Istiwa' "
            '(atur lewat ikon roda gigi). Bila dikecilkan, jadwal disembunyikan.',
        'assets/images/widget_preview_waktu.png', '4 x 4'),
    _JenisWidget('WidgetHitungProvider', 'Kalender & Hitung Mundur',
        'Tanggal besar Masehi + Hijriyah + pasaran dan hitung mundur waktu shalat. Bila dibuat pendek, tanggal saja.',
        'assets/images/widget_preview_hitung.png', '4 x 3'),
    _JenisWidget('WidgetJamProvider', "Jam WIB & Istiwa'",
        "Jam WIB dan Istiwa' (bisa salah satu saja) dengan hari pasaran dan tanggal.",
        'assets/images/widget_preview_jam.png', '4 x 2'),
    _JenisWidget('WidgetKalenderBulanProvider', 'Kalender Bulan',
        'Kalender satu bulan gaya kalender cetak: Masehi, Hijriyah, pasaran.',
        'assets/images/widget_preview_kalender_bulan.png', '4 x 4'),
    _JenisWidget('WidgetTanggalProvider', 'Tanggal',
        'Hari pasaran dan tanggal Masehi serta Hijriyah (Hijriyah berganti saat Maghrib).',
        'assets/images/widget_preview_tanggal.png', '4 x 2'),
    _JenisWidget('WidgetRingkasProvider', 'Shalat Berikutnya (kecil)',
        'Widget mungil: waktu berikutnya dan hitung mundur, mis. "Ashar 14:52 WIB  -00:31". '
            'Bila dibesarkan, tampil juga tanggal dan lokasi.',
        'assets/images/widget_preview_ringkas.png', '2 x 1'),
    _JenisWidget('WidgetDuaKolomProvider', 'Jadwal Shalat 2 Kolom',
        'Gaya lama berlatar putih: shalat berikutnya, hitung mundur, tanggal, dan jadwal 8 waktu dua kolom '
            'kanan-kiri. Cocok untuk tablet.',
        'assets/images/widget_preview_dua.png', '4 x 3'),
  ];

  bool _bisaPin = false;
  List<HomeWidgetInfo> _terpasang = [];

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  Future<void> _muat() async {
    if (!_android) return;
    try {
      final bisa = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      final daftar = await HomeWidget.getInstalledWidgets();
      if (mounted) setState(() {
        _bisaPin = bisa;
        _terpasang = daftar;
      });
    } catch (_) {}
  }

  Future<void> _pasang(_JenisWidget j) async {
    if (!_bisaPin) {
      _panduanManual();
      return;
    }
    try {
      await HomeWidget.requestPinWidget(androidName: j.kelas);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Konfirmasi di layar untuk menambahkan widget ${j.nama} ke layar utama.')));
      // Daftar widget terpasang diperbarui setelah pengguna kembali.
      Future.delayed(const Duration(seconds: 4), _muat);
    } catch (_) {
      _panduanManual();
    }
  }

  Future<void> _atur(HomeWidgetInfo w) async {
    final id = w.androidWidgetId;
    if (id == null) return;
    try {
      await _kanal.invokeMethod('atur', {'id': id});
    } catch (_) {}
  }

  void _panduanManual() {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Memasang widget secara manual'),
        content: const Text(
          'HP/launcher ini belum mendukung pemasangan widget langsung dari aplikasi.\n\n'
          '1. Kembali ke layar utama HP.\n'
          '2. Tekan lama bagian kosong layar (atau cubit layar dengan dua jari).\n'
          '3. Pilih "Widget".\n'
          '4. Cari "AFLAK", lalu tekan lama widget yang diinginkan dan seret ke layar.\n'
          '5. Atur latar, transparansi, dan warna, lalu Simpan.\n\n'
          'Di beberapa HP lama, menu Widget ada di laci aplikasi (tab "Widget").',
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Mengerti'))],
      ),
    );
  }

  String _namaDari(HomeWidgetInfo w) {
    final kelas = (w.androidClassName ?? '').split('.').last;
    for (final j in _jenis) {
      if (j.kelas == kelas) return j.nama;
    }
    return w.androidLabel ?? kelas;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pasang Widget'),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined),
            tooltip: 'Bawaan warna widget',
            onPressed: () => tampilkanWarnaWidgetSheet(context),
          ),
        ],
      ),
      body: !_android
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Widget layar utama saat ini hanya tersedia di Android.', textAlign: TextAlign.center),
            ))
          : RefreshIndicator(
              onRefresh: _muat,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                children: [
                  Text(
                    _bisaPin
                        ? 'Ketuk "Pasang" lalu konfirmasi; widget langsung ditambahkan ke layar utama.'
                        : 'Launcher HP ini belum mendukung pasang langsung. Ketuk "Pasang" untuk panduan memasang manual.',
                    style: AppTypography.bodyMd(color: Colors.grey),
                  ),
                  const SizedBox(height: 12),
                  for (final j in _jenis) _kartu(j, isDark),
                  const SizedBox(height: 8),
                  Text('Widget terpasang', style: AppTypography.headlineMd()),
                  const SizedBox(height: 4),
                  Text(
                    'Ketuk "Atur" untuk mengubah latar, transparansi, warna, atau tampilan jam. '
                    'Berguna untuk Android 11 ke bawah yang tidak punya menu edit saat widget ditekan lama.',
                    style: AppTypography.bodyMd(color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  if (_terpasang.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('Belum ada widget AFLAK di layar utama.'),
                    )
                  else
                    for (final w in _terpasang)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.widgets_outlined),
                          title: Text(_namaDari(w)),
                          subtitle: Text('Widget #${w.androidWidgetId}'),
                          trailing: FilledButton.tonal(onPressed: () => _atur(w), child: const Text('Atur')),
                        ),
                      ),
                  const SizedBox(height: 16),
                  const WatermarkFooter(),
                ],
              ),
            ),
    );
  }

  Widget _kartu(_JenisWidget j, bool isDark) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                // Latar "wallpaper" agar widget transparan terlihat.
                gradient: const LinearGradient(colors: [Color(0xFF6C8299), Color(0xFF3E5468)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Image.asset(j.gambar, height: 150, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(height: 60, child: Icon(Icons.widgets, color: Colors.white))),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: Text(j.nama, style: AppTypography.headlineMd())),
                Text(j.ukuran, style: AppTypography.bodyMd(color: Colors.grey)),
              ],
            ),
            const SizedBox(height: 4),
            Text(j.keterangan, style: AppTypography.bodyMd(color: isDark ? Colors.grey.shade400 : Colors.grey.shade700)),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _pasang(j),
                icon: const Icon(Icons.add_to_home_screen),
                label: const Text('Pasang'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
