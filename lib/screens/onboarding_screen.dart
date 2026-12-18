import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../services/adzan_notification_service.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

/// Tampilan awal saat aplikasi BARU dipasang (koreksi pengguna, acuan alur
/// aplikasi lain): sambutan -> izin lokasi -> izin notifikasi -> Home.
/// Hanya muncul SEKALI; setelah selesai/dilewati, penanda disimpan di Hive
/// dan berikutnya aplikasi langsung ke Home.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static const _boxName = 'onboarding';
  static const _keySelesai = 'selesai_v1';

  /// true kalau tampilan awal sudah pernah diselesaikan/dilewati.
  static Future<bool> sudahSelesai() async {
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      return box.get(_keySelesai, defaultValue: false) as bool;
    } catch (_) {
      // Kalau penyimpanan bermasalah, jangan halangi pengguna masuk.
      return true;
    }
  }

  static Future<void> _tandaiSelesai() async {
    try {
      final box = Hive.isBoxOpen(_boxName) ? Hive.box(_boxName) : await Hive.openBox(_boxName);
      await box.put(_keySelesai, true);
    } catch (_) {}
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _halaman = 0;
  bool _sibuk = false;
  String? _statusLokasi;
  String? _statusNotifikasi;

  // Notifikasi adzan tidak didukung di web -> halaman ke-3 dilewati.
  int get _jumlahHalaman => kIsWeb ? 2 : 3;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _lanjut() {
    if (_halaman >= _jumlahHalaman - 1) {
      _selesai();
      return;
    }
    _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  Future<void> _selesai() async {
    await OnboardingScreen._tandaiSelesai();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  Future<void> _mintaIzinLokasi() async {
    setState(() => _sibuk = true);
    try {
      var izin = await Geolocator.checkPermission();
      if (izin == LocationPermission.denied) izin = await Geolocator.requestPermission();
      if (izin == LocationPermission.denied || izin == LocationPermission.deniedForever) {
        _statusLokasi = 'Izin lokasi ditolak. Anda tetap bisa memilih lokasi secara manual nanti.';
      } else if (!await Geolocator.isLocationServiceEnabled()) {
        _statusLokasi = 'Izin diberikan, tetapi GPS perangkat masih mati. Nyalakan GPS agar lokasi terdeteksi.';
      } else {
        _statusLokasi = null;
        if (mounted) setState(() => _sibuk = false);
        _lanjut();
        return;
      }
    } catch (_) {
      _statusLokasi = 'Gagal meminta izin lokasi. Anda bisa mengaturnya nanti.';
    }
    if (mounted) setState(() => _sibuk = false);
  }

  Future<void> _mintaIzinNotifikasi() async {
    setState(() => _sibuk = true);
    bool berhasil = false;
    try {
      berhasil = await AdzanNotificationService.instance.aktifkan();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _sibuk = false);
    if (berhasil) {
      _selesai();
    } else {
      setState(() => _statusNotifikasi =
          'Izin notifikasi belum diberikan. Anda bisa menyalakannya nanti lewat ikon lonceng di Home.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final halaman = <Widget>[
      _HalamanOnboarding(
        // Logo lengkap AFLAK by Ma'had Aly Lirboyo (8 Des 2026), di atas
        // kartu putih agar tulisan biru tua tetap terbaca di mode gelap.
        gambar: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
          child: Image.asset('assets/images/logo_aflak.png',
              width: 170,
              errorBuilder: (_, __, ___) => const Icon(Icons.explore_rounded, size: 96, color: AppColors.gold)),
        ),
        judul: 'Selamat datang di AFLAK',
        isi: "Aplikasi falak Lajnah Falakiyah: waktu shalat, arah kiblat, "
            'kalender Hijriah, dan hisab awal bulan dengan berbagai metode.',
        // Permintaan alfin (Des 2026): keterangan masa uji coba.
        pemberitahuan: const _KotakUjiCoba(),
        tombolUtama: 'Mulai',
        onUtama: _lanjut,
      ),
      _HalamanOnboarding(
        gambar: const Icon(Icons.near_me_rounded, size: 96, color: Color(0xFFE53935)),
        judul: 'Waktu Shalat & Arah Kiblat Sesuai Lokasi Anda',
        isi: 'Aktifkan izin akses lokasi agar waktu shalat, arah kiblat, dan tanggal Hijriah '
            'dihitung tepat untuk tempat Anda berada.',
        catatan: _statusLokasi,
        tombolUtama: _statusLokasi == null ? 'Izinkan Akses Lokasi' : 'Lanjut',
        onUtama: _statusLokasi == null ? _mintaIzinLokasi : _lanjut,
        tombolKedua: _statusLokasi == null ? 'Lewati' : null,
        onKedua: _lanjut,
        sibuk: _sibuk,
      ),
      if (!kIsWeb)
        _HalamanOnboarding(
          gambar: const Icon(Icons.notifications_active_rounded, size: 96, color: AppColors.gold),
          judul: 'Notifikasi Saat Masuk Waktu Shalat',
          isi: 'Izinkan notifikasi agar aplikasi memberi pengumuman singkat setiap masuk waktu, '
              'mis. "Waktunya sholat Dzuhur" atau "Matahari telah terbit". Bisa diganti adzan penuh '
              'atau dimatikan per waktu lewat ikon lonceng di Home.',
          catatan: _statusNotifikasi,
          tombolUtama: _statusNotifikasi == null ? 'Izinkan Notifikasi' : 'Masuk ke Aplikasi',
          onUtama: _statusNotifikasi == null ? _mintaIzinNotifikasi : _selesai,
          tombolKedua: _statusNotifikasi == null ? 'Nanti saja' : null,
          onKedua: _selesai,
          sibuk: _sibuk,
        ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                // Geser manual dimatikan -- pindah halaman lewat tombol,
                // supaya permintaan izin tidak terlewat tanpa sengaja.
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _halaman = i),
                children: halaman,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_jumlahHalaman, (i) {
                  final aktif = i == _halaman;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: aktif ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: aktif ? AppColors.emerald : Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HalamanOnboarding extends StatelessWidget {
  final Widget gambar;
  final String judul;
  final String isi;
  final String? catatan;
  final Widget? pemberitahuan;
  final String tombolUtama;
  final VoidCallback onUtama;
  final String? tombolKedua;
  final VoidCallback? onKedua;
  final bool sibuk;

  const _HalamanOnboarding({
    required this.gambar,
    required this.judul,
    required this.isi,
    this.catatan,
    this.pemberitahuan,
    required this.tombolUtama,
    required this.onUtama,
    this.tombolKedua,
    this.onKedua,
    this.sibuk = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warnaTeksSekunder = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    // Bisa digulir di layar pendek (kotak keterangan uji coba menambah
    // tinggi); di layar biasa Spacer tetap menata posisi seperti semula.
    return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      children: [
                        const Spacer(flex: 3),
                        gambar,
                        const SizedBox(height: 32),
                        Text(judul,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, height: 1.3)),
                        const SizedBox(height: 14),
                        Text(isi,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, height: 1.5, color: warnaTeksSekunder)),
                        if (pemberitahuan != null) ...[
                          const SizedBox(height: 20),
                          pemberitahuan!,
                        ],
                        if (catatan != null) ...[
                          const SizedBox(height: 14),
                          Text(catatan!,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, height: 1.4, color: Colors.deepOrange.shade400)),
                        ],
                        const Spacer(flex: 4),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.emerald,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: sibuk ? null : onUtama,
                            child: sibuk
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : Text(tombolUtama, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        SizedBox(
                          height: 52,
                          child: tombolKedua == null
                              ? null
                              : TextButton(
                                  onPressed: sibuk ? null : onKedua,
                                  child: Text(tombolKedua!, style: const TextStyle(fontWeight: FontWeight.bold)),
                                ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ));
  }
}

/// Kotak keterangan masa uji coba di halaman sambutan.
class _KotakUjiCoba extends StatelessWidget {
  const _KotakUjiCoba();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warnaTeks = isDark ? AppColors.textDark : AppColors.textLight;
    Widget baris(IconData ikon, String teks) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(ikon, size: 17, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(child: Text(teks, style: TextStyle(fontSize: 13, height: 1.4, color: warnaTeks))),
            ],
          ),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.gold.withOpacity(isDark ? 0.12 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          baris(Icons.science_outlined, 'Aplikasi ini masih dalam tahap uji coba.'),
          baris(Icons.feedback_outlined, 'Silakan kirim masukan bila menemukan kesalahan atau punya saran.'),
          baris(Icons.block_rounded, 'Belum boleh disebarluaskan.'),
        ],
      ),
    );
  }
}
