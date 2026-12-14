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

/// Pilihan tanggal di widget jam transparan (8 Des 2026).
const daftarTanggalWidget = <(String, String)>[
  ('masehi', 'Masehi'),
  ('hijriah', 'Hijriyah'),
  ('keduanya', 'Masehi + Hijriyah'),
];

Future<void> tampilkanWarnaWidgetSheet(BuildContext context) async {
  final awal = kIsWeb
      ? '#FFFFFF'
      : await HomeWidgetSyncService.instance.warnaWidgetJam();
  final tanggal = kIsWeb
      ? 'keduanya'
      : await HomeWidgetSyncService.instance.tanggalWidgetJam();
  final latar = await HomeWidgetSyncService.instance.latarWidget();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _WarnaWidgetSheet(awal: awal, tanggal: tanggal, latar: latar),
  );
}

class _WarnaWidgetSheet extends StatefulWidget {
  final String awal;
  final String tanggal;
  final (String, int) latar;
  const _WarnaWidgetSheet({required this.awal, required this.tanggal, required this.latar});

  @override
  State<_WarnaWidgetSheet> createState() => _WarnaWidgetSheetState();
}

class _WarnaWidgetSheetState extends State<_WarnaWidgetSheet> {
  late String _pilih = widget.awal.toUpperCase();
  late String _tanggal = widget.tanggal;
  late String _latar = widget.latar.$1;
  late int _opak = widget.latar.$2;

  Future<void> _simpanLatar() =>
      HomeWidgetSyncService.instance.simpanLatarWidget(_latar, _opak);

  Future<void> _setTanggal(String mode) async {
    setState(() => _tanggal = mode);
    await HomeWidgetSyncService.instance.simpanTanggalWidgetJam(mode);
  }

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
                Text('Bawaan Widget', style: AppTypography.headlineMd()),
                const SizedBox(height: 4),
                Text(
                  'Pengaturan di bawah menjadi bawaan semua widget. Tiap widget juga bisa diatur sendiri '
                  '(latar, transparansi, warna teks, tampilan jam) saat dipasang, atau di Android 12 ke atas '
                  'dengan menekan lama widget lalu pilih Atur/Edit.',
                  style: AppTypography.bodyMd(color: Colors.grey),
                ),
                const SizedBox(height: 16),
                Text('Warna Teks Widget', style: AppTypography.headlineMd()),
                const SizedBox(height: 4),
                Text(
                  "Dipakai bila latar widget Gelap atau tembus pandang 50% ke atas "
                  "(bawaan Jam dan Kalender & Hitung Mundur: transparan).",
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
                      for (final baris in _contohTanggal())
                        Text(baris,
                            style: TextStyle(
                                fontSize: 13,
                                color: terpilih.warna,
                                fontWeight: FontWeight.w500)),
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
                const SizedBox(height: 20),
                Text('Latar Widget', style: AppTypography.headlineMd()),
                const SizedBox(height: 4),
                Text(
                  'Untuk widget Waktu Shalat dan Kalender Bulan.',
                  style: AppTypography.bodyMd(color: Colors.grey),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (kode, nama) in const [('terang', 'Terang'), ('gelap', 'Gelap')])
                      ChoiceChip(
                        label: Text(nama),
                        selected: _latar == kode,
                        onSelected: (_) {
                          setState(() => _latar = kode);
                          _simpanLatar();
                        },
                      ),
                  ],
                ),
                Row(
                  children: [
                    const Text('Transparansi'),
                    Expanded(
                      child: Slider(
                        value: (100 - _opak).toDouble(),
                        min: 0,
                        max: 100,
                        divisions: 4,
                        label: '${100 - _opak}%',
                        onChanged: (v) => setState(() => _opak = 100 - v.round()),
                        onChangeEnd: (_) => _simpanLatar(),
                      ),
                    ),
                    SizedBox(width: 44, child: Text('${100 - _opak}%', textAlign: TextAlign.end)),
                  ],
                ),
                _contohLatar(terpilih),
                const SizedBox(height: 20),
                Text('Tanggal di Widget Jam & Kalender', style: AppTypography.headlineMd()),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (kode, nama) in daftarTanggalWidget)
                      ChoiceChip(
                        label: Text(nama),
                        selected: _tanggal == kode,
                        onSelected: (_) => _setTanggal(kode),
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

  List<String> _contohTanggal() {
    switch (_tanggal) {
      case 'hijriah':
        return ['Selasa Pon, 28 Jumadil Akhir 1448 H'];
      case 'keduanya':
        return ['Selasa Pon, 8 Desember 2026', '28 Jumadil Akhir 1448 H'];
      default:
        return ['Selasa Pon, 8 Desember'];
    }
  }

  /// Pratinjau kecil widget berlatar di atas contoh wallpaper.
  Widget _contohLatar(PilihanWarnaWidget terpilih) {
    final gelap = _latar == 'gelap';
    final teksTerang = gelap || _opak < 50;
    final dasar = gelap ? const Color(0xFF1B1C1A) : Colors.white;
    final utama = teksTerang ? terpilih.warna : const Color(0xFF0D5C3A);
    final teks = teksTerang ? terpilih.warna : const Color(0xFF1B1C1A);
    final bayang = teksTerang ? const [Shadow(color: Color(0x80000000), offset: Offset(0, 1), blurRadius: 4)] : null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF3E6E8E), Color(0xFF8E6E4E)]),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: dasar.withValues(alpha: 0.97 * _opak / 100),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Shalat berikutnya', style: TextStyle(fontSize: 11, color: teks.withValues(alpha: 0.7), shadows: bayang)),
            Text('Ashar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: utama, shadows: bayang)),
            Text('15:02 WIB', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: teks, shadows: bayang)),
          ],
        ),
      ),
    );
  }

  Widget _bulat(Color c, double d) => Container(
      width: d,
      height: d,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle));
}
