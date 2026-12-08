import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/kecamatan_model.dart';
import '../services/kalkulator_service.dart';
import '../services/kamera_rukyat_service.dart';
import '../theme/app_theme.dart';
import '../widgets/home_button.dart';

/// Kiblat dengan diagram matahari (8 Des 2026, usulan alfin: "model diagram
/// pakai sinar matahari, karena kompas HP sensornya beda-beda").
///
/// TIDAK memakai sensor kompas sama sekali. Diagram diputar sehingga arah
/// matahari selalu di atas: cukup hadapkan bagian atas HP ke matahari (atau
/// sejajarkan garis abu-abu dengan bayangan benda tegak), lalu garis hijau
/// menunjuk kiblat. Azimut matahari dihitung untuk lokasi & jam saat ini.
class KiblatMatahariScreen extends StatefulWidget {
  final double arahKiblat;
  final KecamatanModel lokasi;
  const KiblatMatahariScreen({super.key, required this.arahKiblat, required this.lokasi});

  @override
  State<KiblatMatahariScreen> createState() => _KiblatMatahariScreenState();
}

class _KiblatMatahariScreenState extends State<KiblatMatahariScreen> {
  Timer? _timer;
  DateTime _waktu = DateTime.now();
  bool _jeda = false;

  static const _bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_jeda && mounted) setState(() => _waktu = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _dua(int n) => n.toString().padLeft(2, '0');

  String _jamDesimal(double jam) {
    final d = (jam * 3600).round() % 86400;
    return '${_dua(d ~/ 3600)}:${_dua(d % 3600 ~/ 60)}';
  }

  String _dms(double v, String pos, String neg) {
    final a = v.abs();
    final d = a.floor();
    final mf = (a - d) * 60;
    final m = mf.floor();
    final s = (mf - m) * 60;
    return '${v < 0 ? neg : pos} $d° ${_dua(m)}\' ${s.toStringAsFixed(2)}"';
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lokasi;
    final offset = l.utcOffset ?? 7;
    final zona = l.zonaWaktu ?? 'WIB';
    // Waktu lokal lokasi (bukan zona HP) -> UTC.
    final utc = _waktu.toUtc();
    final lokal = utc.add(Duration(hours: offset));
    final (azM, tinggiM) = KameraRukyatService.posisiMatahariSaatIni(utc: utc, lat: l.lat, lng: l.lng);
    final azBayangan = (azM + 180) % 360;
    final siang = tinggiM > 0;

    (double, double)? rashdul;
    try {
      rashdul = KalkulatorService.cariRashdulLokalTashilulAmtsilah(
        tanggalLokal: DateTime(lokal.year, lokal.month, lokal.day),
        lat: l.lat, lng: l.lng, utcOffset: offset, arahKiblat: widget.arahKiblat,
      );
      if (rashdul.$1.isNaN || rashdul.$2.isNaN) rashdul = null;
    } catch (_) {}

    Widget kotak(String judul, double nilai, Widget ikon) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(color: AppColors.emeraldDark, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  ikon,
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(judul,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.15)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(nilai.toStringAsFixed(2),
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Kiblat Arah Matahari'), actions: [HomeButton()]),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, c) {
          final ukuran = min(c.maxWidth - 24, 380.0);
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${lokal.day} ${_bulan[lokal.month - 1]} ${lokal.year}',
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text('${_dua(lokal.hour)}:${_dua(lokal.minute)}:${_dua(lokal.second)} $zona',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                          ]),
                        ),
                        if (rashdul != null)
                          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            const Text('Rashdul Kiblat I, II', style: TextStyle(fontWeight: FontWeight.w600)),
                            Text('${_jamDesimal(rashdul.$1)} | ${_jamDesimal(rashdul.$2)} $zona',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ]),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(children: [
                      kotak('Azimut\nKiblat', widget.arahKiblat, const Icon(Icons.mosque, size: 16, color: Color(0xFF8ED6AA))),
                      const SizedBox(width: 8),
                      kotak('Azimut\nMatahari', azM, const Icon(Icons.wb_sunny, size: 16, color: Colors.orange)),
                      const SizedBox(width: 8),
                      kotak('Azimut\nBayangan', azBayangan, const Icon(Icons.circle, size: 14, color: Colors.grey)),
                    ]),
                    const SizedBox(height: 14),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: ukuran,
                          height: ukuran + 60,
                          child: CustomPaint(
                            painter: _DiagramMatahari(
                              azMatahari: azM,
                              azKiblat: widget.arahKiblat,
                              gelap: Theme.of(context).brightness == Brightness.dark,
                              siang: siang,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: FloatingActionButton.small(
                            heroTag: 'jeda_kiblat_matahari',
                            backgroundColor: AppColors.emeraldDark,
                            foregroundColor: Colors.white,
                            tooltip: _jeda ? 'Lanjutkan' : 'Bekukan waktu',
                            onPressed: () => setState(() {
                              _jeda = !_jeda;
                              if (!_jeda) _waktu = DateTime.now();
                            }),
                            child: Icon(_jeda ? Icons.play_arrow : Icons.pause),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: siang ? AppColors.gold.withValues(alpha: 0.15) : Colors.red.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        siang
                            ? 'Cara pakai: letakkan HP mendatar, putar HP sampai garis ORANYE menghadap matahari '
                                '(atau garis ABU-ABU sejajar bayangan benda tegak, mis. tiang/pensil). '
                                'Garis HIJAU menunjuk arah kiblat. Tidak memakai sensor kompas HP. '
                                'Tinggi matahari ${tinggiM.toStringAsFixed(1)}°.'
                            : 'Matahari sedang di bawah ufuk (tinggi ${tinggiM.toStringAsFixed(1)}°). '
                                'Cara ini hanya bisa dipakai saat matahari terlihat / ada bayangan.',
                        style: const TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.emeraldDark, borderRadius: BorderRadius.circular(14)),
                      child: DefaultTextStyle(
                        style: const TextStyle(color: Colors.white, fontSize: 12.5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(child: _info('Lintang', _dms(l.lat, 'LU', 'LS'), l.lat.toStringAsFixed(7))),
                              Expanded(child: _info('Bujur', _dms(l.lng, 'BT', 'BB'), l.lng.toStringAsFixed(7))),
                              Expanded(child: _info('Ketinggian', '${l.elevasiM ?? 0}', 'mdpl')),
                            ]),
                            const SizedBox(height: 8),
                            const Text('Lokasi', style: TextStyle(color: Colors.white60, fontSize: 11)),
                            Text([l.kelurahan, l.kecamatan, l.kabupaten, l.provinsi].whereType<String>().join(', '),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _info(String judul, String a, String b) => Column(
        children: [
          Text(judul, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          const SizedBox(height: 2),
          FittedBox(child: Text(a, style: const TextStyle(fontWeight: FontWeight.bold))),
          Text(b, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
        ],
      );
}

/// Piringan azimut diputar sehingga azimut matahari di atas.
class _DiagramMatahari extends CustomPainter {
  final double azMatahari;
  final double azKiblat;
  final bool gelap;
  final bool siang;
  _DiagramMatahari({required this.azMatahari, required this.azKiblat, required this.gelap, required this.siang});

  @override
  void paint(Canvas canvas, Size size) {
    final pusat = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 34;
    final warnaTeks = gelap ? Colors.white : const Color(0xFF1B1C1A);
    final warnaGaris = gelap ? Colors.white70 : const Color(0xFF3B3B3B);

    // Sudut layar (radian, 0 = atas, searah jarum jam) untuk azimut a.
    double sudut(double a) => (a - azMatahari) * pi / 180;
    Offset titik(double a, double jari) {
      final s = sudut(a);
      return pusat + Offset(sin(s) * jari, -cos(s) * jari);
    }

    void tulis(String t, Offset p, double ukuran, Color w, {FontWeight berat = FontWeight.normal}) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: ukuran, color: w, fontWeight: berat)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p - Offset(tp.width / 2, tp.height / 2));
    }

    // Skala derajat.
    final pena = Paint()..color = warnaGaris..strokeCap = StrokeCap.round;
    for (var a = 0; a < 360; a += 2) {
      final panjang = a % 30 == 0 ? 16.0 : (a % 10 == 0 ? 10.0 : 5.0);
      pena.strokeWidth = a % 30 == 0 ? 2.4 : 1.1;
      canvas.drawLine(titik(a.toDouble(), r), titik(a.toDouble(), r - panjang), pena);
      if (a % 10 == 0) {
        tulis(a.toString().padLeft(2, '0'), titik(a.toDouble(), r - 26), a % 30 == 0 ? 12 : 9.5, warnaTeks,
            berat: a % 30 == 0 ? FontWeight.bold : FontWeight.normal);
      }
    }
    // Mata angin.
    for (final (a, h, w) in [(0.0, 'U', Colors.red), (90.0, 'T', warnaTeks), (180.0, 'S', Colors.blue), (270.0, 'B', warnaTeks)]) {
      tulis(h, titik(a, r - 48), 16, w, berat: FontWeight.w900);
    }

    // Garis bayangan (abu-abu, ke bawah) dan matahari (oranye, ke atas).
    final pMatahari = titik(azMatahari, r + 8);
    final pBayangan = titik(azMatahari + 180, r + 8);
    canvas.drawLine(pusat, pBayangan, Paint()..color = Colors.grey..strokeWidth = 5..strokeCap = StrokeCap.round);
    canvas.drawLine(pusat, pMatahari,
        Paint()..color = siang ? Colors.orange : Colors.orange.withValues(alpha: 0.35)..strokeWidth = 5..strokeCap = StrokeCap.round);
    _matahari(canvas, titik(azMatahari, r + 26), siang ? Colors.orange : Colors.orange.withValues(alpha: 0.4));
    _matahari(canvas, titik(azMatahari + 180, r + 26), Colors.grey);

    // Garis kiblat (hijau) + Ka'bah.
    final pKiblat = titik(azKiblat, r - 4);
    canvas.drawLine(pusat, pKiblat, Paint()..color = const Color(0xFF2E9D5B)..strokeWidth = 5..strokeCap = StrokeCap.round);
    final k = titik(azKiblat, r + 22);
    final rect = Rect.fromCenter(center: k, width: 22, height: 22);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), Paint()..color = const Color(0xFF1B1C1A));
    canvas.drawRect(Rect.fromLTWH(rect.left, rect.top + 6, rect.width, 4), Paint()..color = AppColors.gold);
    canvas.drawCircle(pusat, 6, Paint()..color = const Color(0xFF2E9D5B));
  }

  void _matahari(Canvas c, Offset p, Color w) {
    final cat = Paint()..color = w..strokeWidth = 2..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final s = i * pi / 6;
      c.drawLine(p + Offset(cos(s) * 11, sin(s) * 11), p + Offset(cos(s) * 15, sin(s) * 15), cat);
    }
    c.drawCircle(p, 9, Paint()..color = w);
  }

  @override
  bool shouldRepaint(covariant _DiagramMatahari o) =>
      o.azMatahari != azMatahari || o.azKiblat != azKiblat || o.gelap != gelap || o.siang != siang;
}
