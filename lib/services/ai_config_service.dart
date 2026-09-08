import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AiConfigService {
  static final AiConfigService _instance = AiConfigService._internal();
  factory AiConfigService() => _instance;
  AiConfigService._internal();

  static const String _byokPrefKey = 'custom_gemini_api_key';
  static const String _userCallsPrefKey = 'user_ai_calls_today_count';
  static const String _userCallsDatePrefKey = 'user_ai_calls_last_date';

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> get _configDoc =>
      _db.collection('system_config').doc('ai_settings');

  /// Stream global AI settings from Firestore (limit, request load, etc.)
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamSettings() {
    return _configDoc.snapshots();
  }

  /// Get current global daily limit (default: 10 if document doesn't exist yet)
  Future<int> getGlobalDailyLimit() async {
    try {
      final doc = await _configDoc.get();
      if (doc.exists && doc.data() != null) {
        return doc.data()!['global_daily_limit'] ?? 10;
      }
    } catch (e) {
      debugPrint("AiConfigService error getting limit: $e");
    }
    return 10;
  }

  /// Admin method: Update global daily limit
  Future<void> setGlobalDailyLimit(int newLimit) async {
    try {
      await _configDoc.set({
        'global_daily_limit': newLimit,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("AiConfigService error updating limit: $e");
    }
  }

  /// Admin method: Reset total requests counter
  Future<void> resetTotalRequestsToday() async {
    try {
      await _configDoc.set({
        'total_requests_today': 0,
        'last_reset_date': DateTime.now().toIso8601String().substring(0, 10),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("AiConfigService error resetting total requests: $e");
    }
  }

  /// Check user's daily local calls count (auto resets if new day)
  Future<int> getUserDailyCallsCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final lastDate = prefs.getString(_userCallsDatePrefKey);

      if (lastDate != todayStr) {
        await prefs.setString(_userCallsDatePrefKey, todayStr);
        await prefs.setInt(_userCallsPrefKey, 0);
        return 0;
      }

      return prefs.getInt(_userCallsPrefKey) ?? 0;
    } catch (e) {
      return 0;
    }
  }

  /// Record an AI request: increments local user counter & global Firestore total
  Future<int> recordAiCall() async {
    int currentCalls = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final lastDate = prefs.getString(_userCallsDatePrefKey);

      if (lastDate != todayStr) {
        await prefs.setString(_userCallsDatePrefKey, todayStr);
        currentCalls = 1;
      } else {
        currentCalls = (prefs.getInt(_userCallsPrefKey) ?? 0) + 1;
      }
      await prefs.setInt(_userCallsPrefKey, currentCalls);

      // Increment global Firestore count silently
      _configDoc.set({
        'total_requests_today': FieldValue.increment(1),
        'last_request_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).catchError((e) {
        debugPrint("Silent Firestore increment error: $e");
      });
    } catch (e) {
      debugPrint("AiConfigService error recording call: $e");
    }
    return currentCalls;
  }

  /// Get active remote model name configured by Admin (default: gemini-3.1-flash-lite)
  Future<String> getActiveModelName() async {
    try {
      final doc = await _configDoc.get();
      if (doc.exists && doc.data() != null) {
        final model = doc.data()!['active_model_name']?.toString().trim();
        if (model != null && model.isNotEmpty) return model;
      }
    } catch (_) {}
    return 'gemini-3.1-flash-lite';
  }

  /// Get remote server API key configured by Admin
  Future<String?> getServerApiKey() async {
    try {
      final doc = await _configDoc.get();
      if (doc.exists && doc.data() != null) {
        final key = doc.data()!['server_api_key']?.toString().trim();
        if (key != null && key.isNotEmpty) return key;
      }
    } catch (_) {}
    return null;
  }

  /// Admin method: Update remote server API key & active model name
  Future<void> setServerRemoteConfig({String? apiKey, String? modelName}) async {
    try {
      await _configDoc.set({
        if (apiKey != null) 'server_api_key': apiKey.trim(),
        if (modelName != null) 'active_model_name': modelName.trim(),
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint("AiConfigService error updating remote server config: $e");
    }
  }

  /// Get custom BYOK API key saved by user
  Future<String?> getCustomApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getString(_byokPrefKey)?.trim();
      if (key != null && key.isNotEmpty) return key;
    } catch (_) {}
    return null;
  }

  /// Save or clear custom BYOK API key
  Future<void> setCustomApiKey(String? key) async {
    final prefs = await SharedPreferences.getInstance();
    if (key == null || key.trim().isEmpty) {
      await prefs.remove(_byokPrefKey);
    } else {
      await prefs.setString(_byokPrefKey, key.trim());
    }
  }
}
