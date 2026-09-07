import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'firestore_service.dart';

class AppNotification {
  final String id;
  final String title;
  final String message;
  final String type; // 'urgent', 'warning', 'info', 'system', 'location', 'sos'
  final String source; // 'admin' or 'device'
  final DateTime timestamp;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.source,
    required this.timestamp,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'source': source,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
    };
  }

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      type: map['type'] ?? 'info',
      source: map['source'] ?? 'device',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      isRead: map['isRead'] ?? false,
    );
  }
}

class NotificationService {
  static const String _storageKey = 'emers_device_notifications';
  static const String _readAdminIdsKey = 'emers_read_admin_notification_ids';
  static const String _seenAnnouncementIdsKey = 'emers_seen_announcement_ids';

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;
  StreamSubscription? _adminUpdatesSub;

  // Android notification channels
  static const AndroidNotificationChannel _emergencyChannel = AndroidNotificationChannel(
    'emers_emergency_channel',
    '🚨 Emergency SOS & Critical Alerts',
    description: 'High priority alerts for life-critical SOS triggers and sirens',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel _adminChannel = AndroidNotificationChannel(
    'emers_admin_channel',
    '📢 Admin Broadcasts & Announcements',
    description: 'Community alerts and broadcast notifications from emergency admins',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel _deviceChannel = AndroidNotificationChannel(
    'emers_device_channel',
    '📱 Device & System Notices',
    description: 'EMERS local device safety notices and diagnostic status',
    importance: Importance.defaultImportance,
    playSound: true,
  );

  /// Initialize local notification plugins and create high-importance Android channels
  Future<void> initialize() async {
    if (_isInitialized) return;
    if (kIsWeb) {
      _isInitialized = true;
      return;
    }

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');

    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        debugPrint("Notification tapped: payload=${response.payload}");
      },
    );

    final androidImplementation = _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(_emergencyChannel);
      await androidImplementation.createNotificationChannel(_adminChannel);
      await androidImplementation.createNotificationChannel(_deviceChannel);

      // Request runtime notification permission on Android 13+
      await androidImplementation.requestNotificationsPermission();
    }

    _isInitialized = true;
  }

  /// Show a real system-level mobile heads-up notification in Android / iOS tray
  Future<void> showSystemNotification({
    int? id,
    required String title,
    required String body,
    String type = 'info',
    String? payload,
  }) async {
    if (kIsWeb) return;
    await initialize();

    final int notifId = id ?? (DateTime.now().millisecondsSinceEpoch.remainder(100000));

    AndroidNotificationDetails androidDetails;
    if (type == 'sos') {
      androidDetails = AndroidNotificationDetails(
        _emergencyChannel.id,
        _emergencyChannel.name,
        channelDescription: _emergencyChannel.description,
        importance: Importance.max,
        priority: Priority.max,
        ticker: '🚨 Emergency SOS Alert',
        icon: '@mipmap/launcher_icon',
        color: const Color(0xFFFF3B30),
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 500, 200, 500, 200, 1000]),
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: 'EMERS Life Safety',
        ),
        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
      );
    } else if (type == 'urgent' || type == 'warning' || type == 'broadcast') {
      androidDetails = AndroidNotificationDetails(
        _adminChannel.id,
        _adminChannel.name,
        channelDescription: _adminChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        ticker: '📢 EMERS Broadcast',
        icon: '@mipmap/launcher_icon',
        color: const Color(0xFFFF9500),
        enableVibration: true,
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: 'EMERS Admin Broadcast',
        ),
        category: AndroidNotificationCategory.message,
      );
    } else {
      androidDetails = AndroidNotificationDetails(
        _deviceChannel.id,
        _deviceChannel.name,
        channelDescription: _deviceChannel.description,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        ticker: 'EMERS Notice',
        icon: '@mipmap/launcher_icon',
        color: const Color(0xFF0A84FF),
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
        ),
      );
    }

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _localNotifications.show(
        id: notifId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload ?? type,
      );
    } catch (e) {
      debugPrint("Failed to display system notification: $e");
    }
  }

  /// Listen to Cloud Firestore admin announcements and trigger a mobile heads-up notification when new ones arrive
  void startListeningToAdminAnnouncements() {
    if (kIsWeb) return;
    if (_adminUpdatesSub != null) return;

    bool isFirstSnapshot = true;

    _adminUpdatesSub = FirestoreService().getAdminUpdatesStream().listen((announcements) async {
      if (announcements.isEmpty) return;

      try {
        final prefs = await SharedPreferences.getInstance();
        List<String> seenIds = prefs.getStringList(_seenAnnouncementIdsKey) ?? [];

        if (isFirstSnapshot) {
          isFirstSnapshot = false;
          // On first app launch, record existing announcement IDs so we don't spam popups for old messages
          bool changed = false;
          for (final a in announcements) {
            final id = a['id'] as String?;
            if (id != null && !seenIds.contains(id)) {
              seenIds.add(id);
              changed = true;
            }
          }
          if (changed) {
            await prefs.setStringList(_seenAnnouncementIdsKey, seenIds);
          }
          return;
        }

        // On subsequent updates, pop up notifications for new announcements
        for (final a in announcements) {
          final id = a['id'] as String?;
          if (id != null && !seenIds.contains(id)) {
            seenIds.add(id);
            await prefs.setStringList(_seenAnnouncementIdsKey, seenIds);

            final title = a['title'] ?? 'Emergency Announcement';
            final body = a['message'] ?? '';
            final type = a['type'] ?? 'urgent';

            await showSystemNotification(
              title: "📢 $title",
              body: body,
              type: type,
              payload: id,
            );
          }
        }
      } catch (e) {
        debugPrint("Error processing admin announcement notification: $e");
      }
    }, onError: (e) {
      debugPrint("Error listening to admin announcements for notifications: $e");
    });
  }

  /// Load all local device notifications
  Future<List<AppNotification>> getDeviceNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final String? rawJson = prefs.getString(_storageKey);

    if (rawJson == null || rawJson.isEmpty) {
      // Seed default initial notifications if first time
      final seeded = _getInitialDeviceNotifications();
      await _saveList(seeded);
      return seeded;
    }

    try {
      final List<dynamic> list = jsonDecode(rawJson);
      return list.map((item) => AppNotification.fromMap(item as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint("Error parsing device notifications: $e");
      return [];
    }
  }

  /// Add a new device notification and trigger a phone mobile notification popup
  Future<void> addDeviceNotification({
    required String title,
    required String message,
    required String type,
    String source = 'device',
    bool showMobilePopup = true,
  }) async {
    final list = await getDeviceNotifications();
    final newNotif = AppNotification(
      id: 'device_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      message: message,
      type: type,
      source: source,
      timestamp: DateTime.now(),
      isRead: false,
    );

    list.insert(0, newNotif);
    // Keep max 50 items
    if (list.length > 50) {
      list.removeRange(50, list.length);
    }

    await _saveList(list);

    if (showMobilePopup) {
      await showSystemNotification(
        title: title,
        body: message,
        type: type,
        payload: newNotif.id,
      );
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    await _localNotifications.cancelAll();
  }

  void dispose() {
    _adminUpdatesSub?.cancel();
    _adminUpdatesSub = null;
  }

  /// Mark single notification as read
  Future<void> markAsRead(String id, {bool isAdmin = false}) async {
    if (isAdmin) {
      final prefs = await SharedPreferences.getInstance();
      final readIds = prefs.getStringList(_readAdminIdsKey) ?? [];
      if (!readIds.contains(id)) {
        readIds.add(id);
        await prefs.setStringList(_readAdminIdsKey, readIds);
      }
    } else {
      final list = await getDeviceNotifications();
      for (final item in list) {
        if (item.id == id) {
          item.isRead = true;
          break;
        }
      }
      await _saveList(list);
    }
  }

  /// Mark all notifications as read
  Future<void> markAllAsRead({List<String> adminIds = const []}) async {
    // 1. Mark device notifications
    final list = await getDeviceNotifications();
    for (final item in list) {
      item.isRead = true;
    }
    await _saveList(list);

    // 2. Mark admin notifications
    if (adminIds.isNotEmpty) {
      final prefs = await SharedPreferences.getInstance();
      final readIds = prefs.getStringList(_readAdminIdsKey) ?? [];
      for (final id in adminIds) {
        if (!readIds.contains(id)) readIds.add(id);
      }
      await prefs.setStringList(_readAdminIdsKey, readIds);
    }
  }

  /// Check which admin notifications are marked as read
  Future<Set<String>> getReadAdminIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_readAdminIdsKey) ?? []).toSet();
  }

  /// Clear all device notifications
  Future<void> clearAllDeviceNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<void> _saveList(List<AppNotification> list) async {
    final prefs = await SharedPreferences.getInstance();
    final rawJson = jsonEncode(list.map((e) => e.toMap()).toList());
    await prefs.setString(_storageKey, rawJson);
  }

  List<AppNotification> _getInitialDeviceNotifications() {
    final now = DateTime.now();
    return [
      AppNotification(
        id: 'seed_1',
        title: "EMERS Safety Engine Active",
        message: "24/7 background emergency SOS monitoring and live location readiness initialized.",
        type: 'system',
        source: 'device',
        timestamp: now.subtract(const Duration(minutes: 25)),
        isRead: false,
      ),
      AppNotification(
        id: 'seed_2',
        title: "GPS Location Tracking Connected",
        message: "Location services calibrated for 30-second live coordinates broadcast.",
        type: 'location',
        source: 'device',
        timestamp: now.subtract(const Duration(hours: 1, minutes: 10)),
        isRead: false,
      ),
      AppNotification(
        id: 'seed_3',
        title: "Medical ID Profile Synchronized",
        message: "Your emergency contacts and blood type profile are secured for first responders.",
        type: 'info',
        source: 'device',
        timestamp: now.subtract(const Duration(hours: 3)),
        isRead: true,
      ),
    ];
  }
}
