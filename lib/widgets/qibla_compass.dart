import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/kompas_service.dart';
import '../theme/app_theme.dart';

/// Kompas kiblat — digambar manual dengan CustomPainter, TIDAK memakai tile
/// peta online, sehingga tetap konsisten dengan syarat aplikasi 100% offline.
///
/// Dua mode:
/// - LIVE: mengikuti sensor magnetometer perangkat sungguhan.
/// - STATIS: fallback kalau sensor tak tersedia (desktop/web), utara tetap
///   di atas, derajat bearing tetap akurat.
class QiblaCompass extends StatefulWidget {
  final double bearingDerajat;
  final double size;

  /// Dipanggil tiap kali sensor memberi arah perangkat baru (derajat dari
  /// Utara) -- dipakai layar Kompas penuh untuk info "Posisi Device" dan
  /// deteksi "sudah lurus ke kiblat". Null = tidak perlu.
  final ValueChanged<double>? onHeadingChanged;

  /// Tampilkan angka derajat (0-350) & penanda Ka'bah di piringan --
  /// dipakai di layar Kompas penuh (ukuran besar). Kompas kecil di Detail
  /// tetap polos supaya tidak berdesakan.
  final bool tampilanLengkap;

  /// Derajat penanda Ka'bah di piringan (default = [bearingDerajat]).
  /// Berbeda hanya di mode "By Azimut", saat jarum menunjuk azimut bebas.
  final double? kabahDerajat;

  const QiblaCompass({
    super.key,
    required this.bearingDerajat,
    this.size = 180,
    this.onHeadingChanged,
    this.tampilanLengkap = false,
    this.kabahDerajat,
  });

  @override
  State<QiblaCompass> createState() => _QiblaCompassState();
}

class _QiblaCompassState extends State<QiblaCompass> {
  StreamSubscription<double>? _subscription;
  double? _headingDerajat;
  bool _sensorError = false;

  @override
  void initState() {
    super.initState();
    _listenCompass();
  }

  void _listenCompass() {
    try {
      // Arah dari accelerometer + magnetometer dgn koreksi rotasi layar
      // (lihat KompasService); flutter_compass hanya cadangan.
      _subscription = KompasService.arah().listen(
        (heading) {
          if (!mounted) return;
          setState(() {
            _headingDerajat = heading;
            _sensorError = false;
          });
          widget.onHeadingChanged?.call(heading);
        },
        onError: (_) {
          if (mounted) setState(() => _sensorError = true);
        },
      );
    } catch (_) {
      setState(() => _sensorError = true);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  bool get _isLive => !_sensorError && _headingDerajat != null;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dialRotationDeg = _isLive ? -(_headingDerajat!) : 0.0;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: widget.size - 6,
            height: widget.size - 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.4 : 0.15),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
          ),
          Transform.rotate(
            angle: dialRotationDeg * pi / 180,
            child: CustomPaint(
              size: Size(widget.size, widget.size),
              painter: _CompassPainter(
                bearingDerajat: widget.bearingDerajat,
                isDark: isDark,
                tampilanLengkap: widget.tampilanLengkap,
                kabahDerajat: widget.kabahDerajat ?? widget.bearingDerajat,
              ),
            ),
          ),
          // Penanda tetap di atas (arah HADAP perangkat) -- jarum kiblat
          // yang sejajar dgn penanda ini = perangkat sudah lurus ke kiblat.
          if (widget.tampilanLengkap)
            Positioned(
              top: 0,
              child: CustomPaint(size: const Size(18, 14), painter: _PenandaAtasPainter()),
            ),
          if (_isLive)
            Positioned(
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.emerald.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'LIVE',
                  style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  final double bearingDerajat;
  final bool isDark;
  final bool tampilanLengkap;
  final double kabahDerajat;

  _CompassPainter({
    required this.bearingDerajat,
    required this.isDark,
    this.tampilanLengkap = false,
    required this.kabahDerajat,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;

    _drawBezel(canvas, center, radius);
    if (tampilanLengkap) {
      _drawTicksLengkap(canvas, center, radius);
      _drawAngkaDerajat(canvas, center, radius);
      _drawLabels(canvas, center, radius - 30);
      _drawKabah(canvas, center, radius);
    } else {
      _drawTicks(canvas, center, radius);
      _drawLabels(canvas, center, radius);
    }
    _drawNeedle(canvas, center, radius);
    _drawCenterPin(canvas, center);
  }

  void _drawBezel(Canvas canvas, Offset center, double radius) {
    final faceColors = isDark
        ? [const Color(0xFF232320), const Color(0xFF16150F)]
        : [Colors.white, const Color(0xFFF3F0E8)];

    final facePaint = Paint()
      ..shader = RadialGradient(
        colors: faceColors,
        stops: const [0.4, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, facePaint);

    canvas.drawCircle(
      center, radius,
      Paint()
        ..color = AppColors.gold.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    canvas.drawCircle(
      center, radius - 5,
      Paint()
        ..color = AppColors.gold.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _drawTicks(Canvas canvas, Offset center, double radius) {
    final baseColor = isDark ? Colors.white : AppColors.emeraldDark;

    for (int i = 0; i < 36; i++) {
      final derajat = i * 10;
      final angle = derajat * pi / 180;
      final isCardinal = derajat % 90 == 0;
      final isMajor = derajat % 30 == 0;

      final panjang = isCardinal ? 16.0 : (isMajor ? 11.0 : 6.0);
      final tebal = isCardinal ? 2.4 : (isMajor ? 1.6 : 1.0);
      final opasitas = isCardinal ? 0.9 : (isMajor ? 0.55 : 0.3);

      final outer = Offset(center.dx + radius * sin(angle), center.dy - radius * cos(angle));
      final innerR = radius - panjang;
      final inner = Offset(center.dx + innerR * sin(angle), center.dy - innerR * cos(angle));

      canvas.drawLine(
        inner, outer,
        Paint()
          ..color = baseColor.withOpacity(opasitas)
          ..strokeWidth = tebal
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Skala halus gaya kompas kiblat umum: garis tiap 2°, sedang tiap 10°,
  /// panjang tiap 30°.
  void _drawTicksLengkap(Canvas canvas, Offset center, double radius) {
    final baseColor = isDark ? Colors.white : AppColors.emeraldDark;
    for (int derajat = 0; derajat < 360; derajat += 2) {
      final angle = derajat * pi / 180;
      final is30 = derajat % 30 == 0;
      final is10 = derajat % 10 == 0;
      final panjang = is30 ? 12.0 : (is10 ? 9.0 : 5.0);
      final tebal = is30 ? 2.0 : (is10 ? 1.4 : 0.8);
      final opasitas = is30 ? 0.9 : (is10 ? 0.6 : 0.3);
      final r0 = radius - 6;
      final outer = Offset(center.dx + r0 * sin(angle), center.dy - r0 * cos(angle));
      final inner = Offset(center.dx + (r0 - panjang) * sin(angle), center.dy - (r0 - panjang) * cos(angle));
      canvas.drawLine(inner, outer, Paint()..color = baseColor.withOpacity(opasitas)..strokeWidth = tebal);
    }
  }

  /// Angka derajat tiap 30° (0, 30, ... 330), ditulis tegak lurus jari-jari
  /// (ikut berputar bersama piringan).
  void _drawAngkaDerajat(Canvas canvas, Offset center, double radius) {
    final warna = isDark ? Colors.white70 : AppColors.emeraldDark.withOpacity(0.8);
    for (int derajat = 0; derajat < 360; derajat += 30) {
      if (derajat % 90 == 0) continue; // tempat huruf U/T/S/B
      final tp = TextPainter(
        text: TextSpan(text: '$derajat', style: TextStyle(color: warna, fontSize: 10, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      final angle = derajat * pi / 180;
      final r = radius - 26;
      canvas.save();
      canvas.translate(center.dx + r * sin(angle), center.dy - r * cos(angle));
      canvas.rotate(angle);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  /// Penanda Ka'bah (kotak hitam bersabuk emas) di tepi piringan, tepat
  /// pada derajat kiblat.
  void _drawKabah(Canvas canvas, Offset center, double radius) {
    final angle = kabahDerajat * pi / 180;
    final r = radius - 4;
    canvas.save();
    canvas.translate(center.dx + r * sin(angle), center.dy - r * cos(angle));
    canvas.rotate(angle);
    const ukuran = 14.0;
    final rect = Rect.fromCenter(center: Offset.zero, width: ukuran, height: ukuran);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), Paint()..color = const Color(0xFF111111));
    canvas.drawRect(Rect.fromLTWH(-ukuran / 2, -ukuran / 2 + 3, ukuran, 2.2), Paint()..color = AppColors.gold);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 1,
    );
    canvas.restore();
  }

  void _drawLabels(Canvas canvas, Offset center, double radius) {
    _drawLabel(canvas, 'U', center, radius - 32, 0);
    _drawLabel(canvas, 'T', center, radius - 32, 90);
    _drawLabel(canvas, 'S', center, radius - 32, 180);
    _drawLabel(canvas, 'B', center, radius - 32, 270);
  }

  void _drawNeedle(Canvas canvas, Offset center, double radius) {
    final needleColor = isDark ? AppColors.tertiaryDark : AppColors.tertiaryLight;
    final ekorColor = isDark ? Colors.white38 : Colors.black26;

    final needleAngle = bearingDerajat * pi / 180;
    final panjangDepan = radius - 22;
    const panjangBelakang = 20.0;
    const lebarSayap = 6.5;

    final tip = Offset(
      center.dx + panjangDepan * sin(needleAngle),
      center.dy - panjangDepan * cos(needleAngle),
    );
    final tailAngle = needleAngle + pi;
    final tail = Offset(
      center.dx + panjangBelakang * sin(tailAngle),
      center.dy - panjangBelakang * cos(tailAngle),
    );
    final perp = needleAngle + pi / 2;
    final sayapKanan = Offset(center.dx + lebarSayap * sin(perp), center.dy - lebarSayap * cos(perp));
    final sayapKiri = Offset(center.dx - lebarSayap * sin(perp), center.dy + lebarSayap * cos(perp));

    final depanPath = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(sayapKanan.dx, sayapKanan.dy)
      ..lineTo(sayapKiri.dx, sayapKiri.dy)
      ..close();
    canvas.drawShadow(depanPath, Colors.black, 3, false);
    canvas.drawPath(depanPath, Paint()..color = needleColor);

    final belakangPath = Path()
      ..moveTo(tail.dx, tail.dy)
      ..lineTo(sayapKanan.dx, sayapKanan.dy)
      ..lineTo(sayapKiri.dx, sayapKiri.dy)
      ..close();
    canvas.drawPath(belakangPath, Paint()..color = ekorColor);

    canvas.drawLine(tip, tail, Paint()..color = Colors.black.withOpacity(0.15)..strokeWidth = 0.8);

    canvas.drawCircle(tip, 3.5, Paint()..color = AppColors.gold);
    canvas.drawCircle(
      tip, 3.5,
      Paint()
        ..color = Colors.black.withOpacity(0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  void _drawCenterPin(Canvas canvas, Offset center) {
    canvas.drawCircle(center, 5.5, Paint()..color = isDark ? const Color(0xFF3A3A36) : const Color(0xFFDDD8C8));
    canvas.drawCircle(
      center, 5.5,
      Paint()
        ..color = AppColors.gold.withOpacity(0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      center.translate(-1.4, -1.4), 1.6,
      Paint()..color = Colors.white.withOpacity(isDark ? 0.5 : 0.9),
    );
  }

  void _drawLabel(Canvas canvas, String text, Offset center, double dist, double angleDeg) {
    final angle = angleDeg * pi / 180;
    final pos = Offset(
      center.dx + dist * sin(angle),
      center.dy - dist * cos(angle),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: isDark ? Colors.white : AppColors.emeraldDark,
          fontSize: 14,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _CompassPainter oldDelegate) =>
      oldDelegate.bearingDerajat != bearingDerajat ||
      oldDelegate.isDark != isDark ||
      oldDelegate.tampilanLengkap != tampilanLengkap ||
      oldDelegate.kabahDerajat != kabahDerajat;
}

/// Segitiga emas kecil di atas piringan: arah hadap perangkat.
class _PenandaAtasPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
