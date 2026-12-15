import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../main/main_home_screen.dart';

/// Logo + spinner for 2 seconds, then the settings screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MainHomeScreen()),
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.krema,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/app_logo.png', width: 200, height: 200),
            const SizedBox(height: 20),
            const SizedBox.square(
              dimension: 40,
              child: CircularProgressIndicator(color: AppColors.brown, strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
