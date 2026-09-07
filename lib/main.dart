import 'dart:async';
import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:camera/camera.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:emers2/l10n/app_localizations.dart';
import 'package:emers2/utils/app_design.dart';

import 'package:emers2/utils/api_keys.dart';

import 'package:google_sign_in/google_sign_in.dart';

import 'package:flutter/foundation.dart'
    show kIsWeb, kDebugMode;

import 'firebase_options.dart';
import 'screens/auth_check.dart';
import 'services/notification_service.dart';
import 'services/admin_mode_service.dart';


// ============================================================
// MAIN ENTRY POINT
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ==========================================================
  // 1. INITIALIZE FIREBASE
  // ==========================================================

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    debugPrint('Firebase initialized successfully.');
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }


  // ==========================================================
  // 2. INITIALIZE FIREBASE APP CHECK
  // ==========================================================

  if (!kIsWeb) {
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider: kDebugMode
            ? AndroidProvider.debug
            : AndroidProvider.playIntegrity,
      );

      if (kDebugMode) {
        print('============================================================');
        print('!!! EMERS APP CHECK IS NOW MANUALLY CONFIGURED !!!');
        print('1. Go to Firebase Console > App Check > Apps.');
        print('2. Click Manage Debug Tokens.');
        print('3. Add this token: EMERS_DEBUG_TOKEN_2026');
        print('============================================================');
      }
    } catch (e) {
      debugPrint(
        'Firebase App Check initialization error: $e',
      );
    }
  }


  // ==========================================================
  // 3. CONFIGURE FIRESTORE
  // ==========================================================

  try {
    if (!kIsWeb) {
      firestore.FirebaseFirestore.instance.settings =
      const firestore.Settings(
        persistenceEnabled: true,
        cacheSizeBytes:
        firestore.Settings.CACHE_SIZE_UNLIMITED,
      );

      debugPrint(
        'Firestore offline persistence enabled.',
      );
    }
  } catch (e) {
    debugPrint(
      'Firestore configuration error: $e',
    );
  }


  // ==========================================================
  // 4. INITIALIZE GOOGLE SIGN-IN
  // ==========================================================

  try {
    await GoogleSignIn.instance.initialize(
      clientId: ApiKeys.googleAndroidClientId,
      serverClientId: ApiKeys.googleWebClientId,
    );

    debugPrint(
      'Google Sign-In initialized successfully.',
    );
  } catch (e) {
    debugPrint(
      'Google Sign-In initialization error: $e',
    );
  }


  // ==========================================================
  // 5. INITIALIZE CAMERA
  // ==========================================================

  List<CameraDescription> cameras = [];

  if (!kIsWeb) {
    try {
      cameras = await availableCameras();

      debugPrint(
        '${cameras.length} camera(s) detected.',
      );
    } catch (e) {
      debugPrint(
        'Camera initialization error: $e',
      );
    }
  }


  // ==========================================================
  // 6. INITIALIZE NOTIFICATIONS & CHANNELS
  // ==========================================================

  if (!kIsWeb) {
    try {
      await NotificationService().initialize();
      NotificationService().startListeningToAdminAnnouncements();

      debugPrint(
        'Notification Service and channels initialized successfully.',
      );
    } catch (e) {
      debugPrint(
        'Notification Service initialization error: $e',
      );
    }
  }

  // Initialize Admin Mode Service
  try {
    await AdminModeService().init();
  } catch (e) {
    debugPrint('AdminModeService initialization error: $e');
  }

  // ==========================================================
  // 7. START APPLICATION
  // ==========================================================

  runApp(
    EmergencyApp(
      cameras: cameras,
    ),
  );
}


// ============================================================
// APP WIDGET
// ============================================================

class EmergencyApp extends StatefulWidget {
  final List<CameraDescription> cameras;

  const EmergencyApp({
    super.key,
    required this.cameras,
  });

  @override
  State<EmergencyApp> createState() =>
      _EmergencyAppState();
}


class _EmergencyAppState
    extends State<EmergencyApp> {

  ThemeMode _themeMode = ThemeMode.light;

  Locale? _locale;


  // ==========================================================
  // INITIALIZATION
  // ==========================================================

  @override
  void initState() {
    super.initState();

    _loadSettings();
  }


  // ==========================================================
  // LOAD USER SETTINGS
  // ==========================================================

  Future<void> _loadSettings() async {
    try {
      final prefs =
      await SharedPreferences.getInstance();

      final isDarkMode =
          prefs.getBool('isDarkMode') ?? false;

      final languageCode =
      prefs.getString('languageCode');

      if (!mounted) {
        return;
      }

      setState(() {
        _themeMode = isDarkMode
            ? ThemeMode.dark
            : ThemeMode.light;

        if (languageCode != null &&
            languageCode.isNotEmpty) {
          _locale = Locale(
            languageCode,
          );
        }
      });
    } catch (e) {
      debugPrint(
        'Failed to load app settings: $e',
      );
    }
  }


  // ==========================================================
  // THEME
  // ==========================================================

  Future<void> toggleTheme(
      bool isDark,
      ) async {
    try {
      final prefs =
      await SharedPreferences.getInstance();

      await prefs.setBool(
        'isDarkMode',
        isDark,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _themeMode = isDark
            ? ThemeMode.dark
            : ThemeMode.light;
      });
    } catch (e) {
      debugPrint(
        'Failed to save theme preference: $e',
      );
    }
  }


  // ==========================================================
  // LANGUAGE
  // ==========================================================

  Future<void> setLocale(
      Locale locale,
      ) async {
    try {
      final prefs =
      await SharedPreferences.getInstance();

      await prefs.setString(
        'languageCode',
        locale.languageCode,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _locale = locale;
      });
    } catch (e) {
      debugPrint(
        'Failed to save language preference: $e',
      );
    }
  }


  // ==========================================================
  // UI
  // ==========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return MaterialApp(
      title: 'EMERS SOS',

      debugShowCheckedModeBanner: false,

      themeMode: _themeMode,

      locale: _locale,

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      supportedLocales: const [
        Locale('en'), // English
        Locale('ms'), // Bahasa Malaysia
        Locale('zh'), // Chinese
      ],

      theme: AppTheme.light,

      darkTheme: AppTheme.dark,

      home: AuthCheck(
        cameras: widget.cameras,
        onThemeChanged: toggleTheme,
        onLocaleChanged: setLocale,
      ),
    );
  }
}
