import 'package:flutter/material.dart';
import '../services/libur_nasional.dart';
import '../theme/app_theme.dart';

/// Komponen kalender bergaya kalender dinding cetak (mode terang) --
/// dipakai bersama oleh kalender Beranda dan layar Kalender penuh supaya
/// tampilannya seragam. Permintaan alfin (7 Des 2026): latar putih,
/// angka Masehi besar, tanggal Hijriah kecil (angka Arab) di pojok kanan
/// atas, pasaran di bawah, label hari berwarna (Ahad merah, Jumat hijau)
/// dan nama hari TETAP di atas (kolom = hari).
class KalenderCetak {
  KalenderCetak._();

  static const merahAhad = Color(0xFFB3261E);
  static const hijauJumat = Color(0xFF0D5C3A); // Jumat tetap hijau (tradisi kalender cetak)
  static const gelapHari = Color(0xFF3B2A2A);
  static const namaHari = ['Ahad', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
  static const _angkaArab = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

  static String angkaArab(int n) => n.toString().split('').map((d) => _angkaArab[int.parse(d)]).join();

  /// Warna angka per kolom: indeks 0 = Ahad ... 6 = Sabtu.
  /// [gelap] = mode gelap (warna lebih terang supaya kontras di latar gelap).
  static Color warnaKolom(int kolom, {bool gelap = false}) => gelap
      ? switch (kolom) {
          0 => const Color(0xFFFF8A80),
          5 => const Color(0xFF8ED6AA), // Jumat tetap hijau di semua tema
          _ => AppColors.textDark,
        }
      : switch (kolom) {
          0 => merahAhad,
          5 => hijauJumat,
          _ => gelapHari,
        };

  /// Latar label nama hari. Mode gelap: versi redup dari warna yang sama.
  static Color latarLabel(int kolom, {bool gelap = false}) => gelap
      ? switch (kolom) {
          0 => const Color(0xFF8C2B26),
          5 => const Color(0xFF1E6B48),
          _ => const Color(0xFF3A3432),
        }
      : warnaKolom(kolom);

  /// Latar tipis sel tanggal libur nasional / cuti bersama.
  static Color latarLibur({bool gelap = false}) =>
      gelap ? const Color(0x338C2B26) : const Color(0x1FB3261E);

  static bool modeGelap(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
}

/// Baris nama hari: label berwarna (latar warna hari, teks putih).
class KepalaHariCetak extends StatelessWidget {
  const KepalaHariCetak({super.key, this.ringkas = false});

  /// Ukuran kecil untuk kartu Beranda.
  final bool ringkas;

  @override
  Widget build(BuildContext context) {
    final gelap = KalenderCetak.modeGelap(context);
    return Row(
      children: List.generate(7, (i) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            padding: EdgeInsets.symmetric(vertical: ringkas ? 4 : 6),
            decoration: BoxDecoration(
              color: KalenderCetak.latarLabel(i, gelap: gelap),
              borderRadius: BorderRadius.circular(ringkas ? 6 : 8),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                KalenderCetak.namaHari[i],
                style: TextStyle(color: Colors.white, fontSize: ringkas ? 10.5 : 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Satu sel tanggal gaya cetak.
class SelKalenderCetak extends StatelessWidget {
  const SelKalenderCetak({
    super.key,
    required this.kolom,
    required this.tanggal,
    required this.pasaran,
    this.hariHijriah,
    this.hariIni = false,
    this.diLuarBulan = false,
    this.hariPenting = false,
    this.adaKegiatan = false,
    this.libur,
    this.ringkas = false,
    this.onTap,
  });

  final int kolom;
  final int tanggal;
  final String pasaran;
  final int? hariHijriah;
  final bool hariIni;
  final bool diLuarBulan;
  final bool hariPenting;
  /// Ada catatan kegiatan di tanggal ini (titik hijau).
  final bool adaKegiatan;
  /// Libur nasional (angka merah seperti Ahad + latar merah tipis) atau
  /// cuti bersama (latar merah tipis saja). Null = hari biasa.
  final JenisLibur? libur;
  final bool ringkas;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final gelap = KalenderCetak.modeGelap(context);
    final warna = diLuarBulan
        ? (gelap ? const Color(0xFF5A5654) : const Color(0xFFC4C4C4))
        : KalenderCetak.warnaKolom(libur == JenisLibur.nasional ? 0 : kolom, gelap: gelap);
    final adaLibur = libur != null && !diLuarBulan;
    final sel = Container(
      margin: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: hariIni
            ? AppColors.gold.withOpacity(0.22)
            : (adaLibur ? KalenderCetak.latarLibur(gelap: gelap) : null),
        borderRadius: BorderRadius.circular(8),
        border: hariIni ? Border.all(color: AppColors.gold, width: 1.8) : null,
      ),
      child: Stack(
        children: [
          if (hariHijriah != null && !diLuarBulan)
            Positioned(
              top: ringkas ? 1 : 2, right: ringkas ? 2 : 3,
              child: Text(KalenderCetak.angkaArab(hariHijriah!),
                  style: TextStyle(fontSize: ringkas ? 9 : 11.5, color: warna, fontWeight: FontWeight.w600, height: 1.1)),
            ),
          if (hariPenting)
            Positioned(
              top: 4, left: 4,
              child: SizedBox(width: ringkas ? 5 : 6, height: ringkas ? 5 : 6, child: const DecoratedBox(decoration: BoxDecoration(color: AppColors.gold, shape: BoxShape.circle))),
            ),
          if (adaKegiatan && !diLuarBulan)
            Positioned(
              top: hariPenting ? (ringkas ? 11 : 13) : 4, left: 4,
              child: SizedBox(
                width: ringkas ? 5 : 6, height: ringkas ? 5 : 6,
                child: DecoratedBox(decoration: BoxDecoration(
                  color: gelap ? AppColors.primaryDark : AppColors.emerald, shape: BoxShape.circle)),
              ),
            ),
          Align(
            alignment: const Alignment(-0.1, 0.0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$tanggal', style: TextStyle(fontSize: ringkas ? 18 : 23, fontWeight: FontWeight.w800, color: warna, height: 1)),
            ),
          ),
          if (!diLuarBulan)
            Positioned(
              left: 0, right: 0, bottom: ringkas ? 1 : 2,
              child: Text(
                pasaran.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(fontSize: ringkas ? 6.5 : 7.5, letterSpacing: 0.2, color: gelap ? const Color(0xFF9E9893) : const Color(0xFF8A8A8A), fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return sel;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(8), child: sel);
  }
}
