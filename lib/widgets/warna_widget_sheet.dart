import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../services/home_widget_sync_service.dart';
import '../services/tema_service.dart';
import '../theme/app_theme.dart';

/// Pilihan warna teks widget jam transparan (Jam WIB & Istiwa' dan Jam
/// Istiwa'). Permintaan alfin 8 Des 2026: widget jam dibuat transparan
/// seperti jam layar kunci, dengan pengaturan warna.
class PilihanWarnaWidget {
  final String nama;
  final String hex;
  const PilihanWarnaWidget(this.nama, this.hex);

  Color get warna => Color(int.parse('FF${hex.substring(1)}', radix: 16));
}

const daftarWarnaWidget = <PilihanWarnaWidget>[
  PilihanWarnaWidget('Putih', '#FFFFFF'),
  PilihanWarnaWidget('Hijau', '#B5E86F'),
  PilihanWarnaWidget('Oranye', '#F4A27A'),
  PilihanWarnaWidget('Emas', '#E8C547'),
  PilihanWarnaWidget('Biru', '#9FD3F2'),
  PilihanWarnaWidget('Merah muda', '#F5A3C0'),
  PilihanWarnaWidget('Hitam', '#1B1C1A'),
];

Future<void> tampilkanWarnaWidgetSheet(BuildContext context) async {
  final awal = kIsWeb
      ? '#FFFFFF'
      : await HomeWidgetSyncService.instance.warnaWidgetJam();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _WarnaWidgetSheet(awal: awal),
  );
}

class _WarnaWidgetSheet extends StatefulWidget {
  final String awal;
  const _WarnaWidgetSheet({required this.awal});

  @override
  State<_WarnaWidgetSheet> createState() => _WarnaWidgetSheetState();
}

class _WarnaWidgetSheetState extends State<_WarnaWidgetSheet> {
  late String _pilih = widget.awal.toUpperCase();

  Future<void> _set(String hex) async {
    setState(() => _pilih = hex);
    await HomeWidgetSyncService.instance.simpanWarnaWidgetJam(hex);
  }

  @override
  Widget build(BuildContext context) {
    final terpilih = daftarWarnaWidget.firstWhere(
      (w) => w.hex == _pilih,
      orElse: () => daftarWarnaWidget.first,
    );
    final latarContoh = terpilih.hex == '#1B1C1A'
        ? const Color(0xFFE9E4D8)
        : const Color(0xFF2F4A3A);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Tema Warna Aplikasi', style: AppTypography.headlineMd()),
              const SizedBox(height: 4),
              Text(
                  'Warna utama tombol, judul, dan kartu, di mode terang maupun gelap.',
                  style: AppTypography.bodyMd(color: Colors.grey)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final t in TemaWarna.daftar)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (t.kode == AppColors.tema.kode) return;
                        Navigator.pop(context);
                        TemaService.instance.pilih(t);
                      },
                      child: Container(
                        width: 96,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: t.kode == AppColors.tema.kode
                                ? AppColors.gold
                                : Colors.black12,
                            width: t.kode == AppColors.tema.kode ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _bulat(t.utama, 26),
                                const SizedBox(width: 4),
                                _bulat(t.utamaGelap, 18),
                                const SizedBox(width: 4),
                                _bulat(AppColors.gold, 12),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(t.nama,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 11.5)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              if (!kIsWeb) ...[
                const Divider(height: 32),
                Text('Warna Widget Jam', style: AppTypography.headlineMd()),
                const SizedBox(height: 4),
                Text(
                  "Berlaku untuk widget transparan \"Jam WIB & Istiwa'\" dan \"Jam Istiwa'\" di layar utama HP.",
                  style: AppTypography.bodyMd(color: Colors.grey),
                ),
                const SizedBox(height: 14),
                // Pratinjau di atas latar gelap/terang seperti wallpaper.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                      color: latarContoh,
                      borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    children: [
                      Text('15:28',
                          style: TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                            color: terpilih.warna,
                            shadows: const [
                              Shadow(
                                  color: Color(0x80000000),
                                  offset: Offset(1, 2),
                                  blurRadius: 5)
                            ],
                          )),
                      Text('WIS',
                          style: TextStyle(
                              fontSize: 14,
                              color: terpilih.warna,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: [
                    for (final w in daftarWarnaWidget)
                      InkWell(
                        onTap: () => _set(w.hex),
                        borderRadius: BorderRadius.circular(30),
                        child: Column(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: w.warna,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: w.hex == _pilih
                                      ? AppColors.emerald
                                      : Colors.black26,
                                  width: w.hex == _pilih ? 3 : 1,
                                ),
                              ),
                              child: w.hex == _pilih
                                  ? Icon(Icons.check,
                                      size: 20,
                                      color: w.hex == '#1B1C1A'
                                          ? Colors.white
                                          : Colors.black87)
                                  : null,
                            ),
                            const SizedBox(height: 4),
                            Text(w.nama, style: const TextStyle(fontSize: 11)),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _bulat(Color c, double d) => Container(
      width: d,
      height: d,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}
