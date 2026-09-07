import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/admin_mode_service.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final NotificationService _notifService = NotificationService();
  final FirestoreService _firestoreService = FirestoreService();

  List<AppNotification> _deviceNotifications = [];
  Set<String> _readAdminIds = {};
  bool _isLoadingDevice = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadDeviceData();
    _isAdmin = AdminModeService().isAdminModeActive;
    AdminModeService().adminModeNotifier.addListener(_onAdminModeChanged);
  }

  void _onAdminModeChanged() {
    if (mounted) {
      setState(() {
        _isAdmin = AdminModeService().isAdminModeActive;
      });
    }
  }

  @override
  void dispose() {
    AdminModeService().adminModeNotifier.removeListener(_onAdminModeChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadDeviceData() async {
    final devList = await _notifService.getDeviceNotifications();
    final readIds = await _notifService.getReadAdminIds();
    if (mounted) {
      setState(() {
        _deviceNotifications = devList;
        _readAdminIds = readIds;
        _isLoadingDevice = false;
      });
    }
  }

  Future<void> _markAllAsRead(List<String> adminIds) async {
    HapticFeedback.mediumImpact();
    await _notifService.markAllAsRead(adminIds: adminIds);
    await _loadDeviceData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("All notifications marked as read"),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _openSendAnnouncementModal() {
    if (!_isAdmin) return;
    HapticFeedback.lightImpact();
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    String selectedType = 'urgent';
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1A1C20)
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;

          return Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, bottomInset + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF3B30).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.campaign_rounded,
                          color: Color(0xFFFF3B30),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Send Announcement",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                            Text(
                              "Broadcast a message to all user devices",
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white60 : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Category Type Selector
                  Text(
                    "PRIORITY LEVEL",
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                      color: isDark ? Colors.white60 : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildTypeChip("Urgent Alert", 'urgent', Icons.emergency_rounded, const Color(0xFFFF3B30), selectedType, (val) => setModalState(() => selectedType = val)),
                      _buildTypeChip("Warning", 'warning', Icons.warning_amber_rounded, const Color(0xFFFF9500), selectedType, (val) => setModalState(() => selectedType = val)),
                      _buildTypeChip("Information", 'info', Icons.info_outline_rounded, const Color(0xFF0A84FF), selectedType, (val) => setModalState(() => selectedType = val)),
                      _buildTypeChip("General", 'general', Icons.campaign_outlined, const Color(0xFF30D158), selectedType, (val) => setModalState(() => selectedType = val)),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Title Field
                  TextField(
                    controller: titleController,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      labelText: "Announcement Title",
                      hintText: "e.g., Severe Weather Advisory",
                      filled: true,
                      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF6F8FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Message Field
                  TextField(
                    controller: messageController,
                    maxLines: 4,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      labelText: "Announcement Content",
                      hintText: "Enter the detailed message for community members...",
                      filled: true,
                      fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF6F8FA),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: isSending
                          ? null
                          : () async {
                              final title = titleController.text.trim();
                              final msg = messageController.text.trim();

                              if (title.isEmpty || msg.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text("Please fill in both title and message")),
                                );
                                return;
                              }

                              setModalState(() => isSending = true);
                              try {
                                final user = FirebaseAuth.instance.currentUser;
                                await _firestoreService.sendAdminNotification(
                                  title: title,
                                  message: msg,
                                  type: selectedType,
                                  sender: user?.displayName ?? "Admin",
                                );
                                if (context.mounted) {
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text("Announcement broadcasted successfully!")),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text("Failed to broadcast: $e")),
                                  );
                                }
                              } finally {
                                if (ctx.mounted) {
                                  setModalState(() => isSending = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF3B30),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 0,
                      ),
                      child: isSending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              "Broadcast Announcement",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.3,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeChip(
    String label,
    String value,
    IconData icon,
    Color color,
    String selected,
    Function(String) onSelect,
  ) {
    final bool isSelected = selected == value;
    return ChoiceChip(
      avatar: Icon(icon, size: 16, color: isSelected ? Colors.white : color),
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => onSelect(value),
      selectedColor: color,
      labelStyle: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 12,
        color: isSelected ? Colors.white : color,
      ),
      backgroundColor: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? color : color.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  void _showNotificationDetails(AppNotification notif) {
    HapticFeedback.selectionClick();
    _notifService.markAsRead(notif.id, isAdmin: notif.source == 'admin');
    _loadDeviceData();

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF1C1E22) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              _buildTypeIcon(notif.type, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  notif.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: notif.source == 'admin'
                          ? const Color(0xFFFF3B30).withValues(alpha: 0.15)
                          : const Color(0xFF0A84FF).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      notif.source == 'admin' ? "ADMIN BROADCAST" : "DEVICE SYSTEM ALERT",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: notif.source == 'admin' ? const Color(0xFFFF3B30) : const Color(0xFF0A84FF),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    DateFormat('MMM d, h:mm a').format(notif.timestamp),
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white54 : Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                notif.message,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: isDark ? Colors.white70 : const Color(0xFF333333),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Close", style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _simulateDeviceAlert() async {
    HapticFeedback.mediumImpact();
    final alerts = [
      {
        'title': "Battery Saver Triggered",
        'message': "Device battery optimization enabled for sustained emergency SOS readiness.",
        'type': 'system',
      },
      {
        'title': "Live Location Synchronized",
        'message': "GPS coordinates locked to Kampar campus with high accuracy.",
        'type': 'location',
      },
      {
        'title': "AED Proximity Check",
        'message': "2 verified AED stations detected within 1.2km of your location.",
        'type': 'info',
      },
      {
        'title': "Emergency Beacon Test",
        'message': "Manual diagnostic passed: audio siren, strobe flash, and cloud sync operational.",
        'type': 'urgent',
      },
    ];

    alerts.shuffle();
    final alert = alerts.first;
    await _notifService.addDeviceNotification(
      title: alert['title']!,
      message: alert['message']!,
      type: alert['type']!,
      source: 'device',
    );
    await _loadDeviceData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.notifications_active_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text("Mobile alert sent: ${alert['title']}"),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF1C1C1E),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F0F11) : const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF0F0F11) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: isDark ? Colors.white : const Color(0xFF1A1C20),
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Notifications",
          style: TextStyle(
            color: isDark ? Colors.white : const Color(0xFF1A1C20),
            fontWeight: FontWeight.w900,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: false,
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: "Send Announcement (Admin)",
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.campaign_rounded,
                  color: Color(0xFFFF3B30),
                  size: 20,
                ),
              ),
              onPressed: _openSendAnnouncementModal,
            ),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
            onSelected: (val) {
              if (val == 'simulate') {
                _simulateDeviceAlert();
              } else if (val == 'clear_device') {
                _notifService.clearAllDeviceNotifications();
                _loadDeviceData();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'simulate',
                child: Row(
                  children: [
                    Icon(Icons.notifications_active_rounded, size: 18, color: Colors.blueAccent),
                    SizedBox(width: 8),
                    Text("Test Mobile Notification"),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'clear_device',
                child: Row(
                  children: [
                    Icon(Icons.clear_all_rounded, size: 18, color: Colors.redAccent),
                    SizedBox(width: 8),
                    Text("Clear Device Alerts"),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Container(
            height: 44,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1C1E22) : const Color(0xFFE9ECF0),
              borderRadius: BorderRadius.circular(14),
            ),
            child: TabBar(
              controller: _tabController,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.all(Colors.transparent),
              indicator: BoxDecoration(
                color: isDark ? const Color(0xFF2A2D33) : Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              labelColor: isDark ? Colors.white : const Color(0xFF1A1C20),
              unselectedLabelColor: isDark ? Colors.white54 : Colors.grey[600],
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              tabs: const [
                Tab(text: "All"),
                Tab(text: "📢 Admin"),
                Tab(text: "📱 Device"),
              ],
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _firestoreService.getAdminUpdatesStream(),
        builder: (context, snapshot) {
          final List<Map<String, dynamic>> adminRaw = snapshot.data ?? [];
          final List<String> allAdminIds = adminRaw.map((e) => e['id'] as String).toList();

          // Convert adminRaw to AppNotification
          final List<AppNotification> adminNotifs = adminRaw.map((doc) {
            final String id = doc['id'] ?? '';
            DateTime ts = DateTime.now();
            if (doc['timestamp'] is Timestamp) {
              ts = (doc['timestamp'] as Timestamp).toDate();
            }
            return AppNotification(
              id: id,
              title: doc['title'] ?? 'System Announcement',
              message: doc['message'] ?? '',
              type: doc['type'] ?? 'info',
              source: 'admin',
              timestamp: ts,
              isRead: _readAdminIds.contains(id),
            );
          }).toList();

          // Combine and sort
          final List<AppNotification> allNotifs = [...adminNotifs, ..._deviceNotifications];
          allNotifs.sort((a, b) => b.timestamp.compareTo(a.timestamp));

          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 0: All Notifications
              _buildNotificationList(
                allNotifs,
                isDark,
                emptyMessage: "No notifications yet",
                onMarkAllRead: () => _markAllAsRead(allAdminIds),
              ),

              // Tab 1: Admin Announcements
              _buildNotificationList(
                adminNotifs,
                isDark,
                emptyMessage: "No admin announcements broadcasted",
                onMarkAllRead: () => _markAllAsRead(allAdminIds),
              ),

              // Tab 2: Device System Alerts
              _buildNotificationList(
                _deviceNotifications,
                isDark,
                emptyMessage: "No device alerts recorded",
                onMarkAllRead: () => _markAllAsRead(allAdminIds),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _openSendAnnouncementModal,
              backgroundColor: const Color(0xFFFF3B30),
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded, size: 22),
              label: const Text(
                "Send Notification",
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
              ),
            )
          : null,
    );
  }

  Widget _buildNotificationList(
    List<AppNotification> list,
    bool isDark, {
    required String emptyMessage,
    required VoidCallback onMarkAllRead,
  }) {
    if (_isLoadingDevice) {
      return const Center(child: CircularProgressIndicator());
    }

    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 56,
              color: isDark ? Colors.white24 : Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white60 : Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    final int unreadCount = list.where((n) => !n.isRead).length;

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: list.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          // Top bar indicating count and mark read
          return Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  unreadCount > 0 ? "$unreadCount Unread" : "All read",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: unreadCount > 0
                        ? const Color(0xFFFF3B30)
                        : (isDark ? Colors.white54 : Colors.grey[600]),
                  ),
                ),
                if (unreadCount > 0)
                  GestureDetector(
                    onTap: onMarkAllRead,
                    child: Text(
                      "Mark all as read",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDark ? const Color(0xFF64D2FF) : const Color(0xFF007AFF),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        final notif = list[index - 1];
        return _buildNotificationCard(notif, isDark);
      },
    );
  }

  Widget _buildNotificationCard(AppNotification notif, bool isDark) {
    final String timeAgo = _formatRelativeTime(notif.timestamp);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17191C) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: !notif.isRead
              ? (notif.source == 'admin'
                  ? const Color(0xFFFF3B30).withValues(alpha: 0.35)
                  : const Color(0xFF0A84FF).withValues(alpha: 0.35))
              : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
          width: !notif.isRead ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showNotificationDetails(notif),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon Avatar
                _buildTypeIcon(notif.type),
                const SizedBox(width: 14),

                // Text Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // Source Chip
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: notif.source == 'admin'
                                  ? const Color(0xFFFF3B30).withValues(alpha: 0.12)
                                  : const Color(0xFF0A84FF).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              notif.source == 'admin' ? "ADMIN" : "DEVICE",
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: notif.source == 'admin' ? const Color(0xFFFF3B30) : const Color(0xFF0A84FF),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            timeAgo,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark ? Colors.white54 : Colors.grey[500],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (!notif.isRead) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFF3B30),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        notif.title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: notif.isRead ? FontWeight.bold : FontWeight.w900,
                          color: isDark ? Colors.white : const Color(0xFF181A1F),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notif.message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.3,
                          color: isDark ? Colors.white70 : const Color(0xFF555555),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTypeIcon(String type, {double size = 20}) {
    Color bg;
    Color fg;
    IconData icon;

    switch (type.toLowerCase()) {
      case 'urgent':
      case 'sos':
        bg = const Color(0xFFFF3B30).withValues(alpha: 0.15);
        fg = const Color(0xFFFF3B30);
        icon = Icons.emergency_rounded;
        break;
      case 'warning':
        bg = const Color(0xFFFF9500).withValues(alpha: 0.15);
        fg = const Color(0xFFFF9500);
        icon = Icons.warning_amber_rounded;
        break;
      case 'location':
        bg = const Color(0xFF30D158).withValues(alpha: 0.15);
        fg = const Color(0xFF30D158);
        icon = Icons.my_location_rounded;
        break;
      case 'system':
        bg = const Color(0xFF5E5CE6).withValues(alpha: 0.15);
        fg = const Color(0xFF5E5CE6);
        icon = Icons.settings_suggest_rounded;
        break;
      default:
        bg = const Color(0xFF0A84FF).withValues(alpha: 0.15);
        fg = const Color(0xFF0A84FF);
        icon = Icons.campaign_rounded;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: fg, size: size),
    );
  }

  String _formatRelativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inSeconds < 60) return "Just now";
    if (diff.inMinutes < 60) return "${diff.inMinutes}m ago";
    if (diff.inHours < 24) return "${diff.inHours}h ago";
    if (diff.inDays == 1) return "Yesterday";
    return DateFormat('MMM d').format(time);
  }
}
