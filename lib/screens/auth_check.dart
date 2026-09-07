import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:emers2/utils/shared_prefs_util.dart';
import 'login_page.dart';
import 'account_setup_page.dart' if (dart.library.html) 'web_stubs.dart';
import 'onboarding_page.dart' if (dart.library.html) 'web_stubs.dart';
import 'emergency_home_page.dart' if (dart.library.html) 'web_stubs.dart';

class AuthCheck extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final Function(Locale) onLocaleChanged;
  const AuthCheck({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.onLocaleChanged,
  });

  @override
  State<AuthCheck> createState() => _AuthCheckState();
}

class _AuthCheckState extends State<AuthCheck> {
  String? _lastUid;
  Future<Map<String, bool>>? _appStateFuture;

  Future<Map<String, bool>> _getAppState(User? user) async {
    final prefs = await SharedPreferences.getInstance();
    
    // Data Isolation Check: If user changed, clear old cache
    final cachedUid = prefs.getString('user_uid');
    if (user != null && cachedUid != null && cachedUid != user.uid) {
      debugPrint("AuthCheck: UID Mismatch. Clearing old user data...");
      await SharedPrefsUtil.clearUserData();
    }

    bool isRegistered = prefs.getBool('isRegistered') ?? false;
    bool hasSeenIntro = prefs.getBool('hasSeenIntro') ?? false;

    // If we have a user, ensure their UID is cached
    if (user != null && cachedUid != user.uid) {
      await prefs.setString('user_uid', user.uid);
    }

    // Force re-sync if registered but cache might be empty (e.g. after clear)
    if (user != null && (prefs.getString('user_name') == null)) {
      isRegistered = false; 
    }

    // If local says not registered but we have a user, check Firestore
    if (user != null) {
      debugPrint("AuthCheck: Syncing data from Firestore for ${user.uid}...");
      try {
        final doc = await firestore.FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(firestore.GetOptions(source: firestore.Source.serverAndCache));

        if (doc.exists) {
          if (doc.data()?['isRegistered'] == true) {
            isRegistered = true;
            await prefs.setBool('isRegistered', true);

            // Restore profile data to SharedPreferences
            final data = doc.data()!;
            final map = {
              'user_name': data['name'],
              'user_username': data['username'],
              'user_hp': data['hp'],
              'user_address': data['address'],
              'med_dob': data['dob'],
              'med_blood': data['blood'],
              'med_weight': data['weight']?.toString(),
              'med_height': data['height']?.toString(),
              'med_conditions': data['conditions'],
              'med_medications': data['medications'],
              'ec_name': data['ec_name'],
              'ec_hp': data['ec_hp'],
              'ec_relation': data['ec_relation'],
              'user_photo': data['selfie_path'],
            };

            for (var entry in map.entries) {
              if (entry.value != null) {
                await prefs.setString(entry.key, entry.value.toString());
              }
            }
          }
        }
      } catch (e) {
        debugPrint("AuthCheck: Error syncing from Firestore: $e");
      }
    }

    return {
      'isRegistered': isRegistered,
      'isGuest': prefs.getBool('isGuest') ?? false,
      'hasSeenIntro': hasSeenIntro,
    };
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;

        // Only recreate the future if the user has changed
        if (user?.uid != _lastUid || _appStateFuture == null) {
          _lastUid = user?.uid;
          _appStateFuture = _getAppState(user);
        }

        return FutureBuilder<Map<String, bool>>(
          future: _appStateFuture,
          builder: (context, appState) {
            if (!appState.hasData) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final isRegistered = appState.data!['isRegistered']!;
            final isGuest = appState.data!['isGuest']!;
            final hasSeenIntro = appState.data!['hasSeenIntro'] ?? false;

            // --- WEB REDIRECT (Admin now handled externally) ---
            if (kIsWeb) {
              if (user == null) {
                return LoginPage(
                  cameras: widget.cameras,
                  onLocaleChanged: widget.onLocaleChanged,
                );
              }
              return const Scaffold(
                body: Center(
                  child: Text("The admin dashboard has moved to the web portal."),
                ),
              );
            }

            if (user == null && !isGuest) {
              return LoginPage(
                cameras: widget.cameras,
                onLocaleChanged: widget.onLocaleChanged,
              );
            }

            if (isGuest) {
              return EmergencyHomePage(
                cameras: widget.cameras,
                onThemeChanged: widget.onThemeChanged,
                onLocaleChanged: widget.onLocaleChanged,
              );
            }

            if (!isRegistered) {
              return AccountSetupPage(
                cameras: widget.cameras,
                onThemeChanged: widget.onThemeChanged,
                onLocaleChanged: widget.onLocaleChanged,
              );
            }

            if (!hasSeenIntro) {
              return OnboardingPage(
                cameras: widget.cameras,
                onThemeChanged: widget.onThemeChanged,
                onLocaleChanged: widget.onLocaleChanged,
              );
            }

            return EmergencyHomePage(
              cameras: widget.cameras,
              onThemeChanged: widget.onThemeChanged,
              onLocaleChanged: widget.onLocaleChanged,
            );
          },
        );
      },
    );
  }
}
