import 'package:flutter/material.dart';
import '../services/versi_aplikasi.dart';
import 'package:flutter/services.dart';
import '../models/kecamatan_model.dart';
import '../services/tema_service.dart';
import '../services/kalkulator_service.dart';
import '../services/qibla_service.dart';
import '../theme/app_theme.dart';
import '../widgets/qibla_compass.dart';
import '../widgets/home_button.dart';
import 'kiblat_matahari_screen.dart';

/// Layar Kompas Kiblat penuh.
///
/// Koreksi pengguna (acuan tampilan kompas kiblat aplikasi lain):
/// - kotak info: Posisi Device (arah hadap HP, live), Kiblat, Jarak ke
///   Ka'bah, dan petunjuk "putar hingga lurus" / "sudah lurus";
/// - piringan berskala derajat + penanda Ka'bah;
/// - mode "Kiblat" atau "By Azimut" (arahkan ke azimut bebas, mis. untuk
///   mengukur arah lain);
/// - Rashdul Kiblat HARI INI (rumus Tashilul Amtsilah, sama dgn Kalkulator).
class CompassFullscreenScreen extends StatefulWidget {
  final double bearingDerajat;
  final String namaLokasi;

  /// Lokasi lengkap (opsional) -- dibutuhkan untuk jarak ke Ka'bah dan
  /// jam Rashdul Kiblat hari ini. Tanpa ini, kedua info itu disembunyikan.
  final KecamatanModel? lokasi;

  const CompassFullscreenScreen({
    super.key,
    required this.bearingDerajat,
    required this.namaLokasi,
    this.lokasi,
  });

  @override
  State<CompassFullscreenScreen> createState() => _CompassFullscreenScreenState();
}

class _CompassFullscreenScreenState extends State<CompassFullscreenScreen> {
  /// Toleransi "sudah lurus" (derajat).
  static const double _toleransiLurus = 3.0;

  double? _heading;
  bool _modeAzimut = false;
  // Azimut tujuan terakhir diingat walau aplikasi ditutup (8 Des 2026).
  double? _azimutBebas = TemaService.instance.baca<double?>('kompas_azimut_bebas', null);
  bool _sudahLurusSebelumnya = false;

  double get _target => _modeAzimut && _azimutBebas != null ? _azimutBebas! : widget.bearingDerajat;

  /// Selisih bertanda target - heading, dinormalisasi ke (-180, 180].
  double? get _selisih {
    final h = _heading;
    if (h == null) return null;
    var d = (_target - h) % 360;
    if (d > 180) d -= 360;
    return d;
  }

  void _onHeading(double h) {
    // Dipanggil dari dalam setState QiblaCompass -- tunda ke frame
    // berikutnya supaya tidak setState di tengah build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _heading = (h % 360 + 360) % 360);
      final lurus = (_selisih ?? 999).abs() <= _toleransiLurus;
      if (lurus && !_sudahLurusSebelumnya) HapticFeedback.mediumImpact();
      _sudahLurusSebelumnya = lurus;
    });
  }

  Future<void> _pilihAzimut() async {
    final controller = TextEditingController(text: _azimutBebas?.toStringAsFixed(1) ?? '');
    final hasil = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Arahkan ke Azimut'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Azimut (0-360°, dari Utara searah jarum jam)',
            filled: false,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.replaceAll(',', '.'));
              if (v == null || v < 0 || v > 360) return;
              Navigator.pop(ctx, v % 360);
            },
            child: const Text('Pakai'),
          ),
        ],
      ),
    );
    if (hasil != null && mounted) {
      setState(() {
        _azimutBebas = hasil;
        TemaService.instance.simpan('kompas_azimut_bebas', hasil);
        _modeAzimut = true;
        _sudahLurusSebelumnya = false;
      });
    }
  }

  String _jamStr(double jam) {
    final totalDetik = (jam * 3600).round() % 86400;
    final h = totalDetik ~/ 3600, m = (totalDetik % 3600) ~/ 60, s = totalDetik % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final lokasi = widget.lokasi;
    final selisih = _selisih;
    final lurus = selisih != null && selisih.abs() <= _toleransiLurus;

    String petunjuk;
    if (selisih == null) {
      petunjuk = 'Sensor kompas tidak tersedia -- arahkan perangkat ke ${_target.toStringAsFixed(1)}° dari Utara.';
    } else if (lurus) {
      petunjuk = _modeAzimut ? 'Perangkat sudah lurus ke azimut tujuan.' : 'Perangkat sudah lurus ke Kiblat.';
    } else {
      final arah = selisih > 0 ? 'kanan' : 'kiri';
      petunjuk = 'Putar ${selisih.abs().toStringAsFixed(0)}° ke $arah hingga perangkat lurus ke '
          '${_modeAzimut ? 'azimut tujuan' : 'Kiblat'}.';
    }

    double? jarakKm;
    (double, double)? rashdul;
    if (lokasi != null) {
      jarakKm = QiblaService.jarakKm(
        lat1: lokasi.lat, lng1: lokasi.lng,
        lat2: KalkulatorService.kabahLat, lng2: KalkulatorService.kabahLng,
      );
      if (lokasi.utcOffset != null) {
        try {
          rashdul = KalkulatorService.cariRashdulLokalTashilulAmtsilah(
            tanggalLokal: DateTime.now(),
            lat: lokasi.lat,
            lng: lokasi.lng,
            utcOffset: lokasi.utcOffset!,
            arahKiblat: widget.bearingDerajat,
          );
          if (rashdul.$1.isNaN || rashdul.$2.isNaN) rashdul = null;
        } catch (_) {
          rashdul = null;
        }
      }
    }
    final zona = lokasi?.zonaWaktu ?? '';

    const gayaInfo = TextStyle(color: Colors.white, fontSize: 14, height: 1.45);

    return Scaffold(
      backgroundColor: AppColors.emeraldDark,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Kompas Kiblat'),
        actions: [HomeButton()],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final ukuranKompas = (constraints.maxWidth - 48).clamp(220.0, 320.0);
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                children: [
                  Text(widget.namaLokasi,
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 10),
                  // Kotak info
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: lurus ? AppColors.goldLight : Colors.white24, width: lurus ? 1.5 : 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Posisi Device : ${_heading == null ? '--' : '${_heading!.toStringAsFixed(0)}°'}', style: gayaInfo),
                        Text(
                          _modeAzimut
                              ? 'Azimut Tujuan : ${_target.toStringAsFixed(1)}°'
                              : 'Kiblat : ${widget.bearingDerajat.toStringAsFixed(2)}° (${QiblaService.arahMataAngin(widget.bearingDerajat)})',
                          style: gayaInfo,
                        ),
                        if (_modeAzimut)
                          Text('Kiblat : ${widget.bearingDerajat.toStringAsFixed(2)}°', style: gayaInfo.copyWith(color: Colors.white70)),
                        if (jarakKm != null)
                          Text("Jarak ke Ka'bah : ${jarakKm.toStringAsFixed(2).replaceAll('.', ',')} km", style: gayaInfo),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(lurus ? Icons.check_circle_rounded : Icons.screen_rotation_alt_rounded,
                                color: lurus ? AppColors.goldLight : Colors.white70, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(petunjuk,
                                  style: TextStyle(
                                      color: lurus ? AppColors.goldLight : Colors.white70,
                                      fontSize: 12.5,
                                      fontWeight: lurus ? FontWeight.bold : FontWeight.normal)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  QiblaCompass(
                    bearingDerajat: _target,
                    size: ukuranKompas,
                    tampilanLengkap: true,
                    kabahDerajat: widget.bearingDerajat,
                    onHeadingChanged: _onHeading,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${_target.toStringAsFixed(2)}°',
                    style: const TextStyle(color: AppColors.gold, fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    _modeAzimut ? 'Azimut tujuan' : QiblaService.arahMataAngin(widget.bearingDerajat),
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  // Pilihan mode
                  Row(
                    children: [
                      Expanded(
                        child: _tombolMode(
                          label: 'Kiblat',
                          aktif: !_modeAzimut,
                          onTap: () => setState(() {
                            _modeAzimut = false;
                            _sudahLurusSebelumnya = false;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _tombolMode(
                          label: _azimutBebas == null ? 'By Azimut' : 'By Azimut (${_azimutBebas!.toStringAsFixed(0)}°)',
                          aktif: _modeAzimut,
                          onTap: _pilihAzimut,
                        ),
                      ),
                    ],
                  ),
                  if (lokasi != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.gold),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9999)),
                        ),
                        icon: const Icon(Icons.wb_sunny_outlined, color: AppColors.gold),
                        label: const Text('Kiblat Arah Matahari (tanpa sensor kompas)'),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => KiblatMatahariScreen(arahKiblat: widget.bearingDerajat, lokasi: lokasi),
                        )),
                      ),
                    ),
                  ],
                  if (rashdul != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          const Text('RASHDUL KIBLAT HARI INI',
                              style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                          const SizedBox(height: 4),
                          Text('${_jamStr(rashdul.$1)} $zona   •   ${_jamStr(rashdul.$2)} $zona',
                              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text('Bayangan tegak lurus searah kiblat (jam kedua: saat matahari di bawah ufuk, tidak dapat dipakai)',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    'Jauhkan dari benda logam/magnet. Bila arah meragukan, kalibrasi dengan menggerakkan HP membentuk angka 8.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    "Lajnah Falakiyah",
                    style: TextStyle(color: AppColors.goldLight, fontSize: 11, fontStyle: FontStyle.italic),
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: VersiAplikasi.teks,
                    builder: (_, versi, __) => Text(
                        versi == null
                            ? 'Beta \u2022 Aplikasi masih tahap uji coba'
                            : 'Beta v$versi \u2022 Aplikasi masih tahap uji coba',
                        style: const TextStyle(color: Colors.white38, fontSize: 10)),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tombolMode({required String label, required bool aktif, required VoidCallback onTap}) {
    return Material(
      color: aktif ? AppColors.gold : Colors.black.withOpacity(0.25),
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        borderRadius: BorderRadius.circular(9999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: Text(label,
                style: TextStyle(
                    color: aktif ? AppColors.textLight : Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ),
      ),
    );
  }
}
