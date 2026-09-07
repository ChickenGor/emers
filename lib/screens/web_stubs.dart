import 'package:flutter/material.dart';
import 'package:camera/camera.dart';

class MobileOnlyPageStub extends StatelessWidget {
  final String title;
  const MobileOnlyPageStub({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text("$title is only available on the mobile app."),
      ),
    );
  }
}

class EmergencyHomePage extends StatelessWidget {
  // Matching original constructor parameters to avoid compile errors
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final Function(Locale) onLocaleChanged;

  const EmergencyHomePage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.onLocaleChanged,
  });

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Emergency Home");
  }
}

class SafetyChatPage extends StatelessWidget {
  final Function(bool) onThemeChanged;
  final List<CameraDescription> cameras;
  final VoidCallback? onBack;

  const SafetyChatPage({
    super.key,
    required this.onThemeChanged,
    required this.cameras,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Safety Chat");
  }
}

class InjuryScanPage extends StatelessWidget {
  final List<CameraDescription> cameras;
  const InjuryScanPage({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Injury Scan");
  }
}

class AEDView extends StatelessWidget {
  const AEDView({super.key});

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "AED Locator");
  }
}

class ReportAEDPage extends StatelessWidget {
  const ReportAEDPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Report AED");
  }
}

class HealthAnalyzerPage extends StatelessWidget {
  const HealthAnalyzerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Health Analyzer");
  }
}

// Add AccountSetupPage and OnboardingPage stubs too if they use dart:io
class AccountSetupPage extends StatelessWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final Function(Locale) onLocaleChanged;

  const AccountSetupPage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.onLocaleChanged,
  });

  @override
  Widget build(BuildContext context) {
    return const MobileOnlyPageStub(title: "Account Setup");
  }
}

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
    return const MobileOnlyPageStub(title: "Onboarding");
  }
}
