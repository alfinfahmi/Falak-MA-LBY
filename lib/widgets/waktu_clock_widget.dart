import '../services/home_widget_sync_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../models/kecamatan_model.dart';
import '../services/hisab_service.dart';
import '../services/tema_service.dart';
import '../services/lokasi_cache_service.dart';
import '../theme/app_theme.dart';

/// Kartu jam WIB (waktu zona resmi) + Waktu Istiwa' (waktu matahari
/// lokal sejati, di mana Dhuhur/zawal selalu tepat jam 12:00) --
/// diletakkan paling atas Home sesuai permintaan pengguna.
///
/// Perata waktu (E) & selisih Istiwa' diambil dari HisabService (rumus,
/// pukul 12.00 waktu daerah, sampai detik) supaya jam ini persis sama
/// dengan kolom Istiwa' di tabel waktu shalat (10 Des 2026).
class WaktuClockWidget extends StatefulWidget {
  const WaktuClockWidget({super.key});

  @override
  State<WaktuClockWidget> createState() => _WaktuClockWidgetState();
}

class _WaktuClockWidgetState extends State<WaktuClockWidget> {
  Timer? _timer;
  DateTime _sekarang = DateTime.now();
  KecamatanModel? _lokasi;
  bool get _format24Jam => TemaService.instance.format24Jam.value;
  bool get _format24Istiwa => TemaService.instance.format24JamIstiwa.value;

  @override
  void initState() {
    super.initState();
    _lokasi = LokasiCacheService.instance.lokasiBeranda.value ?? LokasiCacheService.instance.lokasiCache;
    LokasiCacheService.instance.lokasiBeranda.addListener(_ikutLokasiBeranda);
    _muatLokasi();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sekarang = DateTime.now());
    });
  }

  /// Jam Istiwa' mengikuti lokasi kartu waktu shalat Beranda (GPS terkini
  /// atau markaz yang dipilih pengguna).
  void _ikutLokasiBeranda() {
    final l = LokasiCacheService.instance.lokasiBeranda.value;
    if (mounted && l != null) setState(() => _lokasi = l);
  }

  Future<void> _muatLokasi() async {
    final lokasi = await LokasiCacheService.instance.ambilLokasi();
    // Lokasi Beranda (markaz pilihan) lebih diutamakan daripada GPS.
    if (mounted && lokasi != null && LokasiCacheService.instance.lokasiBeranda.value == null) {
      setState(() => _lokasi = lokasi);
    }
  }

  @override
  void dispose() {
    LokasiCacheService.instance.lokasiBeranda.removeListener(_ikutLokasiBeranda);
    _timer?.cancel();
    super.dispose();
  }


  /// Waktu Istiwa' (jam desimal, 0-24) untuk lokasi & saat ini.
  double _hitungIstiwa() {
    final lokasi = _lokasi;
    if (lokasi == null || lokasi.utcOffset == null) return 0;
    // Jam daerah dihitung dari UTC + offset zona LOKASI (bukan zona HP),
    // dan selisih Istiwa' memakai E harian (rumus, pukul 12.00 waktu
    // daerah, sampai detik) -- sama dengan tabel waktu shalat.
    final utc = _sekarang.toUtc();
    final zona = utc.add(Duration(hours: lokasi.utcOffset!));
    final jamWib = zona.hour + zona.minute / 60 + zona.second / 3600 + zona.millisecond / 3600000;
    final selisihJam = HisabService.selisihIstiwaDetik(
            DateTime(zona.year, zona.month, zona.day), lokasi.lng, lokasi.utcOffset!) /
        3600;
    var istiwa = jamWib + selisihJam;
    istiwa = istiwa % 24;
    if (istiwa < 0) istiwa += 24;
    return istiwa;
  }

  String _formatJam(double jamDesimal) {
    final h = jamDesimal.floor() % 24;
    final m = ((jamDesimal - jamDesimal.floor()) * 60).floor();
    final s = (((jamDesimal - jamDesimal.floor()) * 60 - m) * 60).round();
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Label periode hari gaya Indonesia untuk Istiwa' -- BUKAN AM/PM,
  /// tapi Pagi/Siang/Sore/Malam sesuai batas yang diminta pengguna:
  ///   Pagi  : 00:00 - 09:59
  ///   Siang : 10:00 - 14:59
  ///   Sore  : 15:00 - 18:00
  ///   Malam : 18:01 - 23:59
  /// Dihitung dalam total menit sejak tengah malam supaya batas "18:00
  /// vs 18:01" (presisi menit, bukan cuma jam) tepat.
  String _labelPeriodeIstiwa(int h24, int m) {
    final totalMenit = h24 * 60 + m;
    if (totalMenit <= 9 * 60 + 59) return 'Pagi';
    if (totalMenit <= 14 * 60 + 59) return 'Siang';
    if (totalMenit <= 18 * 60) return 'Sore';
    return 'Malam';
  }

  /// Format 12 jam untuk Istiwa' -- pakai label Pagi/Siang/Sore/Malam,
  /// jamnya sendiri tetap ditulis 1-12 (bukan 0-23).
  String _formatIstiwa12(double jamDesimal) {
    final h24 = jamDesimal.floor() % 24;
    final m = ((jamDesimal - jamDesimal.floor()) * 60).floor();
    final s = (((jamDesimal - jamDesimal.floor()) * 60 - m) * 60).round();
    var h12 = h24 % 12;
    if (h12 == 0) h12 = 12;
    final jamStr =
        '${h12.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${_labelPeriodeIstiwa(h24, m)} $jamStr';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final String jamWib;
    if (_format24Jam) {
      jamWib =
          '${_sekarang.hour.toString().padLeft(2, '0')}:${_sekarang.minute.toString().padLeft(2, '0')}:${_sekarang.second.toString().padLeft(2, '0')}';
    } else {
      // WIB 12 jam memakai label yang sama dengan Istiwa' (Pagi/Siang/Sore/
      // Malam). Sejak 15 Des 2026 format WIB & Istiwa' diatur terpisah.
      jamWib = _formatIstiwa12(_sekarang.hour + _sekarang.minute / 60 + _sekarang.second / 3600 + 1e-7);
    }

    final String istiwa;
    if (_lokasi == null) {
      istiwa = '--:--:--';
    } else if (_format24Istiwa) {
      istiwa = _formatJam(_hitungIstiwa());
    } else {
      istiwa = _formatIstiwa12(_hitungIstiwa());
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(18),
        // Kartu netral dgn aksen hijau tipis (koreksi alfin: jangan terlalu
        // banyak kartu hijau; hanya kartu waktu shalat yg berlatar hijau).
        border: Border.all(
            color: (isDark ? AppColors.primaryDark : AppColors.emerald)
                .withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, constraints) {
            // Ukuran huruf WIB & Istiwa' SELALU sama, di format 24 jam maupun
            // 12 jam (permintaan alfin 7 Des 2026). Dihitung dari teks yang
            // paling panjang agar keduanya muat satu baris tanpa mengecil
            // sendiri-sendiri.
            final lebarKolom = (constraints.maxWidth - 17) / 2 - 8;
            final panjang =
                jamWib.length > istiwa.length ? jamWib.length : istiwa.length;
            final skalaTeks = MediaQuery.textScalerOf(context).scale(1);
            final ukuranJam =
                (lebarKolom / (panjang * 0.62 * skalaTeks)).clamp(12.0, 24.0);
            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('WIB',
                          style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.primaryDark
                                  : AppColors.emerald,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(jamWib,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                              fontSize: ukuranJam,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.textDark
                                  : AppColors.textLight)),
                    ],
                  ),
                ),
                Container(
                    width: 1,
                    height: 36,
                    color: isDark ? Colors.white12 : Colors.black12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Istiwa\'',
                            style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.primaryDark
                                    : AppColors.emerald,
                                fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(istiwa,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                                fontSize: ukuranJam,
                                fontWeight: FontWeight.bold,
                                color: AppColors.gold)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 8),
          // Format 12/24 jam WIB dan Istiwa' diatur TERPISAH (15 Des 2026).
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _tombolFormat(isDark, 'WIB', _format24Jam, () async {
                    await TemaService.instance.simpanFormat24Jam(!_format24Jam);
                  }),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _tombolFormat(isDark, "Istiwa'", _format24Istiwa, () async {
                      await TemaService.instance.simpanFormat24JamIstiwa(!_format24Istiwa);
                    }),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tombolFormat(bool isDark, String label, bool format24, Future<void> Function() ganti) {
    return InkWell(
      borderRadius: BorderRadius.circular(9999),
      onTap: () async {
        await ganti();
        await HomeWidgetSyncService.instance.simpanFormatJamWidget(
          TemaService.instance.format24Jam.value,
          format24Istiwa: TemaService.instance.format24JamIstiwa.value,
        );
        if (mounted) setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
          borderRadius: BorderRadius.circular(9999),
        ),
        child: Text(
          '$label ${format24 ? '24' : '12'} jam  \u2022  ganti',
          style: TextStyle(fontSize: 10.5, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600),
        ),
      ),
    );
  }
}
