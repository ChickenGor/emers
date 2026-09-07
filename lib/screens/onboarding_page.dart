import 'package:flutter/material.dart';
import 'package:introduction_screen/introduction_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:camera/camera.dart';
import 'auth_check.dart';

class OnboardingPage extends StatelessWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final Function(Locale) onLocaleChanged;

  const OnboardingPage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.onLocaleChanged,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return IntroductionScreen(
      globalBackgroundColor: isDark ? Colors.black : Colors.white,
      pages: [
        _buildPage(
          title: "One Tap Protection",
          body: "Activate high-priority SOS alerts to your emergency contacts and local authorities with millimetric precision.",
          icon: Icons.sos,
          color: Colors.red,
          isDark: isDark,
        ),
        _buildPage(
          title: "Intelligent Triage",
          body: "Capture injury diagnostics instantly. Our AI-driven engine provides life-saving first-aid guidance in real-time.",
          icon: Icons.auto_awesome,
          color: Colors.blue,
          isDark: isDark,
        ),
        _buildPage(
          title: "Responder-Ready ID",
          body: "Securely encrypted medical data accessible to authorized emergency responders precisely when they need it most.",
          icon: Icons.medical_information,
          color: Colors.green,
          isDark: isDark,
        ),
      ],
      onDone: () => _completeOnboarding(context),
      onSkip: () => _completeOnboarding(context),
      showSkipButton: true,
      skip: Text("Skip", style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black54)),
      next: Icon(Icons.arrow_forward_ios_rounded, size: 18, color: isDark ? Colors.white : Colors.black),
      done: const Text(
        "GET STARTED",
        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 1),
      ),
      dotsDecorator: DotsDecorator(
        size: const Size.square(8.0),
        activeSize: const Size(24.0, 8.0),
        activeColor: Colors.red,
        color: isDark ? Colors.white24 : Colors.black12,
        spacing: const EdgeInsets.symmetric(horizontal: 4.0),
        activeShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5.0)),
      ),
    );
  }

  PageViewModel _buildPage({
    required String title,
    required String body,
    required IconData icon,
    required Color color,
    required bool isDark,
  }) {
    return PageViewModel(
      titleWidget: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5),
        ),
      ),
      bodyWidget: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          body,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: isDark ? Colors.white60 : Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      image: Center(
        child: Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 80, color: color),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _completeOnboarding(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenIntro', true);
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => AuthCheck(
            cameras: cameras,
            onThemeChanged: onThemeChanged,
            onLocaleChanged: onLocaleChanged,
          ),
        ),
        (route) => false,
      );
    }
  }
}
