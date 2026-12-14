import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/versi_aplikasi.dart';

/// Identitas watermark, wajib tampil di semua layar sesuai kesepakatan final.
class WatermarkFooter extends StatelessWidget {
  const WatermarkFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "Lajnah Falakiyah",
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: isDark ? AppColors.goldLight.withOpacity(0.7) : AppColors.emerald.withOpacity(0.6),
                letterSpacing: 0.3,
              ),
            ),
            // Permintaan alfin 13 Des 2026: keterangan uji coba paling bawah.
            const SizedBox(height: 2),
            ValueListenableBuilder<String?>(
              valueListenable: VersiAplikasi.teks,
              builder: (_, versi, __) => Text(
                versi == null
                    ? 'Beta \u2022 Aplikasi masih tahap uji coba'
                    : 'Beta v$versi \u2022 Aplikasi masih tahap uji coba',
                style: TextStyle(fontSize: 10, color: isDark ? Colors.white38 : Colors.black38),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
