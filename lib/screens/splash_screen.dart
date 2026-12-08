import 'package:flutter/material.dart';
import '../services/app_data_service.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await AppDataService.instance.load();
    // Tampilan awal (sambutan + izin) hanya saat pertama kali dipasang.
    final sudahOnboarding = await OnboardingScreen.sudahSelesai();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => sudahOnboarding ? const HomeScreen() : const OnboardingScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Logo AFLAK by Ma'had Aly Lirboyo (8 Des 2026) di latar putih, sama
    // dengan splash native, agar peralihan ke layar ini mulus.
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 3),
            Image.asset('assets/images/logo_aflak.png', width: 220),
            const SizedBox(height: 28),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5, color: Color(0xFF2A63A0)),
            ),
            const Spacer(flex: 4),
          ],
        ),
      ),
    );
  }
}
