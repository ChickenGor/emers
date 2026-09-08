import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firestore_service.dart';

class AdminModeService {
  static final AdminModeService _instance = AdminModeService._internal();
  factory AdminModeService() => _instance;

  AdminModeService._internal() {
    init();
  }

  static const String _prefKey = 'emers_admin_mode_enabled';

  final ValueNotifier<bool> adminModeNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> isUserAdminNotifier = ValueNotifier<bool>(false);

  bool _isUserAdmin = false;
  bool _adminModeEnabled = true;
  bool _isInitialized = false;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;

  bool get isUserAdmin => _isUserAdmin;
  bool get isAdminModeEnabled => _adminModeEnabled;

  /// Returns true ONLY if the current user has verified admin rights AND the Admin Mode toggle is ON.
  bool get isAdminModeActive => _isUserAdmin && _adminModeEnabled;

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      _adminModeEnabled = prefs.getBool(_prefKey) ?? true;
    } catch (_) {}

    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      _userDocSub?.cancel();
      if (user != null) {
        if (user.email == 'adminmaster@emers.com') {
          _isUserAdmin = true;
          _updateState();
        }

        _userDocSub = FirestoreService().getUserDataStream(user.uid).listen((snapshot) {
          if (snapshot.exists) {
            final data = snapshot.data();
            final roles = data?['roles'] is List ? List<String>.from(data!['roles']) : <String>[];
            final bool adminFlag = data?['isAdmin'] == true ||
                data?['role']?.toString().toLowerCase() == 'admin' ||
                roles.contains('developer') ||
                roles.contains('system_admin') ||
                user.email == 'adminmaster@emers.com';
            _isUserAdmin = adminFlag;
            _updateState();
          } else {
            _isUserAdmin = user.email == 'adminmaster@emers.com';
            _updateState();
          }
        }, onError: (_) {
          _isUserAdmin = user.email == 'adminmaster@emers.com';
          _updateState();
        });
      } else {
        _isUserAdmin = false;
        _updateState();
      }
    });
  }

  void _updateState() {
    isUserAdminNotifier.value = _isUserAdmin;
    adminModeNotifier.value = isAdminModeActive;
    debugPrint("ADMIN_MODE_SERVICE: isUserAdmin=$_isUserAdmin, adminModeEnabled=$_adminModeEnabled, active=$isAdminModeActive");
  }

  Future<void> setAdminMode(bool enabled) async {
    _adminModeEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, enabled);
    } catch (_) {}
    _updateState();
  }

  void dispose() {
    _authSub?.cancel();
    _userDocSub?.cancel();
  }
}
