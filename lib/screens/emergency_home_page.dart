import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:camera/camera.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';

import '../widgets/home_widgets.dart';
import '../utils/app_design.dart';
import 'package:emers2/services/health_service.dart';
import 'package:emers2/models/health_models.dart';
import 'injury_scan_page.dart';
import 'safety_chat_page.dart';
import 'health_analyzer_page.dart';
import 'profile_page.dart';
import 'medical_id_view.dart';
import 'aed_view.dart';
import 'sos_view.dart';
import 'nearby_hospitals_page.dart';
import 'notifications_page.dart';
import '../services/notification_service.dart';
import '../services/app_update_service.dart';

class EmergencyHomePage extends StatefulWidget {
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
  State<EmergencyHomePage> createState() => _EmergencyHomePageState();
}

class _EmergencyHomePageState extends State<EmergencyHomePage> {
  // ---------------------------------------------------------------------------
  // 1. STATE VARIABLES
  // ---------------------------------------------------------------------------
  int _selectedIndex = 0;
  String _userName = "User";
  String? _photoUrl;
  StreamSubscription? _userDocSubscription;
  String _locality = "";
  geo.Position? _currentPosition;
  bool _isTestMode = false;
  bool _isHoldingSOS = false;
  String _sosTriggerType = "SOS Triggered";

  // Location Refresh & Alert State
  Timer? _locationTimer;
  String? _lastLocationUpdate;
  bool _isLocationServiceDisabled = false;
  bool _isRefreshingLocation = false;

  double _simHeartRate = 72;
  bool _simHeartRateEnabled = true;
  double _simSpO2 = 98;
  bool _simSpO2Enabled = true;
  double _simSystolic = 120;
  bool _simSystolicEnabled = true;
  double _simDiastolic = 80;
  bool _simDiastolicEnabled = true;
  double _simTemp = 36.8;
  bool _simTempEnabled = true;
  bool _isSyncingSim = false;

  // ---------------------------------------------------------------------------
  // 2. LIFECYCLE & DATA FETCHING
  // ---------------------------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _loadProfile();
    _listenToUserProfile();
    _checkAndGetLocation();
    _startLocationRefreshTimer();
    _loadTestMode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppUpdateService.checkForUpdates(context, silent: true);
    });
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    _userDocSubscription?.cancel();
    super.dispose();
  }

  void _startLocationRefreshTimer() {
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkAndGetLocation(isAutoRefresh: true);
    });
  }

  void _loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final user = FirebaseAuth.instance.currentUser;

    // 1. Immediate local / auth cache
    if (mounted) {
      setState(() {
        _userName = prefs.getString('user_name') ?? user?.displayName ?? _userName;
        _photoUrl = prefs.getString('user_photo') ?? user?.photoURL ?? _photoUrl;
      });
    }

    // 2. Fetch remote document from Firestore
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
        if (doc.exists && mounted) {
          final data = doc.data();
          final remotePhoto = data?['photoUrl'] ?? data?['selfie_path'];
          final remoteName = data?['name'];
          setState(() {
            if (remoteName != null && (remoteName as String).isNotEmpty) {
              _userName = remoteName;
            }
            if (remotePhoto != null && (remotePhoto as String).isNotEmpty) {
              _photoUrl = remotePhoto;
            }
          });
          if (remotePhoto != null) {
            await prefs.setString('user_photo', remotePhoto);
          }
        }
      } catch (e) {
        debugPrint("Error loading profile: $e");
      }
    }
  }

  void _listenToUserProfile() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userDocSubscription?.cancel();
      _userDocSubscription = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .listen((doc) {
        if (doc.exists && mounted) {
          final data = doc.data();
          final remotePhoto = data?['photoUrl'] ?? data?['selfie_path'];
          final remoteName = data?['name'];
          setState(() {
            if (remoteName != null && (remoteName as String).isNotEmpty) {
              _userName = remoteName;
            }
            if (remotePhoto != null && (remotePhoto as String).isNotEmpty) {
              _photoUrl = remotePhoto;
            }
          });
        }
      });
    }
  }

  Future<void> _checkAndGetLocation({bool isAutoRefresh = false}) async {
    if (_isRefreshingLocation && isAutoRefresh) return;

    if (mounted) {
      setState(() => _isRefreshingLocation = true);
    }

    try {
      // 1. Check if location service is enabled
      final bool serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() {
            _isLocationServiceDisabled = true;
            _isRefreshingLocation = false;
          });
        }
        return;
      }

      // 2. Check and request location permission
      geo.LocationPermission permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) {
          if (mounted) {
            setState(() {
              _isLocationServiceDisabled = true;
              _isRefreshingLocation = false;
            });
          }
          return;
        }
      }

      if (permission == geo.LocationPermission.deniedForever) {
        if (mounted) {
          setState(() {
            _isLocationServiceDisabled = true;
            _isRefreshingLocation = false;
          });
        }
        return;
      }

      // Location service and permissions are active
      final geo.Position position = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final now = DateTime.now();
      // Format as e.g. "4.57pm"
      final String formattedTime = DateFormat('h.mma').format(now).toLowerCase();

      String resolvedAddress = _locality;
      try {
        final List<Placemark> placemarks = await Geocoding().placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final p = placemarks[0];
          final street = p.street != null && p.street!.isNotEmpty ? "${p.street}, " : "";
          final loc = p.locality != null && p.locality!.isNotEmpty ? "${p.locality}, " : "";
          final admin = p.administrativeArea ?? "";
          String full = "$street$loc$admin".trim();
          if (full.endsWith(',')) full = full.substring(0, full.length - 1);
          if (full.isNotEmpty) resolvedAddress = full;
        }
      } catch (e) {
        debugPrint("Geocoding error: $e");
      }

      if (mounted) {
        setState(() {
          _currentPosition = position;
          _locality = resolvedAddress;
          _lastLocationUpdate = formattedTime;
          _isLocationServiceDisabled = false;
        });
      }
    } catch (e) {
      debugPrint("Location error: $e");
    } finally {
      if (mounted) {
        setState(() => _isRefreshingLocation = false);
      }
    }
  }

  Future<void> _requestEnableLocation() async {
    try {
      final bool serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await geo.Geolocator.openLocationSettings();
      } else {
        final permission = await geo.Geolocator.checkPermission();
        if (permission == geo.LocationPermission.denied ||
            permission == geo.LocationPermission.deniedForever) {
          await geo.Geolocator.openAppSettings();
        }
      }
    } catch (e) {
      debugPrint("Error opening location settings: $e");
    }
    // Re-check right away
    await _checkAndGetLocation();
  }

  void _loadTestMode() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() { _isTestMode = prefs.getBool('is_test_mode') ?? false; });
  }

  void _toggleTestMode(bool val) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_test_mode', val);
    setState(() => _isTestMode = val);
    HapticFeedback.mediumImpact();
  }

  // ---------------------------------------------------------------------------
  // 3. MAIN BUILD METHOD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<Widget> pages = [
      _buildDashboard(isDark),
      const AEDView(),
      const HealthAnalyzerPage(),
      ProfilePage(
        cameras: widget.cameras,
        onThemeChanged: widget.onThemeChanged,
        isTestMode: _isTestMode,
        onTestModeChanged: _toggleTestMode,
        onLocaleChanged: widget.onLocaleChanged,
      ),
    ];

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : const Color(0xFFF7F8FA),
      body: pages[_selectedIndex],
      bottomNavigationBar: _buildFloatingNavBar(isDark),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. UI COMPONENT BUILDERS (PRIVATE)
  // ---------------------------------------------------------------------------
  Widget _buildFloatingNavBar(bool isDark) {
    return HomeFloatingNavBar(
      selectedIndex: _selectedIndex,
      isDark: isDark,
      onTabSelected: (idx) {
        setState(() => _selectedIndex = idx);
        if (idx == 0) {
          _loadProfile();
        }
      },
    );
  }

  void _triggerSOS() {
    HapticFeedback.heavyImpact();
    setState(() => _sosTriggerType = "SOS Triggered");

    // Automatically record an emergency device alert
    NotificationService().addDeviceNotification(
      title: "🚨 Emergency SOS Activated",
      message: "SOS alert beacon was triggered from the home dashboard at ${DateFormat('h:mm a').format(DateTime.now())}.",
      type: 'sos',
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SOSView(
          onThemeChanged: widget.onThemeChanged,
          cameras: widget.cameras,
          triggerType: _sosTriggerType,
        ),
      ),
    );
  }

  Widget _buildDashboard(bool isDark) {
    return Stack(
      children: [
        Column(
          children: [
            SafeArea(
              bottom: false,
              child: DashboardHeader(
                name: _userName.split(' ')[0],
                photoUrl: _photoUrl,
                onProfileTap: () => setState(() => _selectedIndex = 3),
                onNotificationTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsPage(),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EmergencySOSHero(
                      onTrigger: _triggerSOS,
                      onHoldingChanged: (val) =>
                          setState(() => _isHoldingSOS = val),
                    ),
                    const SizedBox(height: 24),
                    _buildQuickActionsRow(),
                    const SizedBox(height: 24),
                    if (_isLocationServiceDisabled)
                      LocationOffBanner(onEnable: _requestEnableLocation),
                    _buildLocationCard(),
                    if (_isTestMode) ...[
                      const SizedBox(height: 24),
                      _buildTestModeSimulationCard(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_isHoldingSOS) _buildGlowingEdge(isDark),
      ],
    );
  }

  Widget _buildGlowingEdge(bool isDark) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder: (context, value, child) {
        return IgnorePointer(
          child: Stack(
            children: [
              // Top glow
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 100,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.red.withValues(alpha: 0.6 * value),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Bottom glow
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: 150,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.red.withValues(alpha: 0.6 * value),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Side glows
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.red.withValues(alpha: 0.3 * value),
                    width: 4,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildQuickActionsRow() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 1. Nearest Hospital
          QuickActionItem(
            icon: Icon(
              Icons.local_hospital_rounded,
              color: isDark ? Colors.white : const Color(0xFF1E2022),
              size: 28,
            ),
            label: "Nearest Hospital",
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const NearbyHospitalsPage(),
              ),
            ),
          ),

          // 2. Injury Scan
          QuickActionItem(
            icon: Icon(
              Icons.camera_alt_rounded,
              color: isDark ? Colors.white : const Color(0xFF1E2022),
              size: 28,
            ),
            label: "Injury Scan",
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InjuryScanPage(cameras: widget.cameras),
              ),
            ),
          ),

          // 3. MED ID
          QuickActionItem(
            icon: Icon(
              Icons.badge_outlined,
              color: isDark ? Colors.white : const Color(0xFF1E2022),
              size: 28,
            ),
            label: "MED ID",
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const MedicalIDView(),
              ),
            ),
          ),

          // 4. EMERA AI
          QuickActionItem(
            icon: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 28,
            ),
            label: "EMERA AI",
            isAi: true,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SafetyChatPage(
                  onThemeChanged: widget.onThemeChanged,
                  cameras: widget.cameras,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _shareLocation() {
    final double lat = _currentPosition?.latitude ?? 4.3299;
    final double lng = _currentPosition?.longitude ?? 101.1457;
    final String googleMapsUrl =
        "https://www.google.com/maps/search/?api=1&query=$lat,$lng";
    final String addressPart =
        _locality.isNotEmpty ? "\nAddress: $_locality" : "";
    final String shareText =
        "My emergency location on Google Maps: $googleMapsUrl$addressPart";

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1E2024)
          : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                "Google Maps Location",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.share_rounded, color: Colors.blueAccent),
                title: const Text("Share Google Maps Link", style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("Send via WhatsApp, Telegram, SMS, etc."),
                onTap: () {
                  Navigator.pop(ctx);
                  // ignore: deprecated_member_use
                  Share.share(shareText);
                },
              ),
              ListTile(
                leading: const Icon(Icons.map_rounded, color: Colors.green),
                title: const Text("Open in Google Maps", style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text("View live GPS pin in Google Maps app"),
                onTap: () async {
                  Navigator.pop(ctx);
                  final uri = Uri.parse(googleMapsUrl);
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: Colors.purpleAccent),
                title: const Text("Copy Link to Clipboard", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  Clipboard.setData(ClipboardData(text: googleMapsUrl));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Google Maps link copied to clipboard")),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationCard() {
    return HomeLocationCard(
      locality: _locality,
      status: _locality.isEmpty ? "Locating..." : "Available",
      lat: _currentPosition?.latitude,
      lng: _currentPosition?.longitude,
      lastUpdate: _lastLocationUpdate,
      isLocationOff: _isLocationServiceDisabled,
      isRefreshing: _isRefreshingLocation,
      onViewMap: () => setState(() => _selectedIndex = 1),
      onShare: _shareLocation,
      onRefresh: () => _checkAndGetLocation(),
      onEnableLocation: _requestEnableLocation,
    );
  }

  Widget _buildTestModeSimulationCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.amber.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.amber.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.build_circle_rounded, color: Colors.amber, size: 20),
                SizedBox(width: 10),
                Text(
                  "TEST MODE SIMULATOR",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.amber, letterSpacing: 0.5),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              "Presentation Demo Controls:",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            
            // Heart Rate Slider
            _buildSimSlider(
              "Heart Rate", 
              _simHeartRateEnabled, 
              _simHeartRate, 50, 180, "BPM", 
              (toggle) => setState(() => _simHeartRateEnabled = toggle),
              (val) => setState(() => _simHeartRate = val)
            ),
            const SizedBox(height: 8),
            
            // SpO2 Slider
            _buildSimSlider(
              "Oxygen (SpO₂)", 
              _simSpO2Enabled, 
              _simSpO2, 80, 100, "%", 
              (toggle) => setState(() => _simSpO2Enabled = toggle),
              (val) => setState(() => _simSpO2 = val)
            ),
            const SizedBox(height: 8),
            
            // Systolic BP Slider
            _buildSimSlider(
              "Blood Pressure (Systolic)", 
              _simSystolicEnabled, 
              _simSystolic, 70, 200, "mmHg", 
              (toggle) => setState(() => _simSystolicEnabled = toggle),
              (val) => setState(() => _simSystolic = val)
            ),
            const SizedBox(height: 8),
            
            // Diastolic BP Slider
            _buildSimSlider(
              "Blood Pressure (Diastolic)", 
              _simDiastolicEnabled, 
              _simDiastolic, 40, 120, "mmHg", 
              (toggle) => setState(() => _simDiastolicEnabled = toggle),
              (val) => setState(() => _simDiastolic = val)
            ),
            const SizedBox(height: 8),
            
            // Temperature Slider
            _buildSimSlider(
              "Body Temp", 
              _simTempEnabled, 
              _simTemp, 35.0, 41.0, "°C", 
              (toggle) => setState(() => _simTempEnabled = toggle),
              (val) => setState(() => _simTemp = val), 
              decimals: 1
            ),
            
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSyncingSim ? null : _syncSimulatedVitals,
                    icon: _isSyncingSim 
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.sync_rounded),
                    label: Text(_isSyncingSim ? "SYNCING..." : "SYNC VITALS"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _simulateWatchFall,
                    icon: const Icon(Icons.personal_injury_rounded),
                    label: const Text("FALL ALERT"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSimSlider(
    String label,
    bool enabled,
    double value,
    double min,
    double max,
    String unit,
    Function(bool) onToggle,
    Function(double) onChanged, {
    int decimals = 0,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                SizedBox(
                  height: 24, width: 34,
                  child: Switch(
                    value: enabled,
                    onChanged: onToggle,
                    activeThumbColor: Colors.amber,
                  ),
                ),
                const SizedBox(width: 8),
                Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
            Text(
              enabled ? "${value.toStringAsFixed(decimals)} $unit" : "Disabled",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: enabled ? Colors.amber : Colors.grey,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          activeColor: enabled ? Colors.amber : Colors.grey.shade400,
          inactiveColor: enabled ? Colors.amber.withValues(alpha: 0.2) : Colors.grey.shade300,
          onChanged: enabled ? onChanged : null,
        ),
      ],
    );
  }

  void _syncSimulatedVitals() async {
    setState(() => _isSyncingSim = true);
    
    try {
      final HealthService healthService = HealthService();
      final simulatedMetrics = HealthMetricsData(
        heartRate: _simHeartRateEnabled ? _simHeartRate.round() : null,
        steps: 1250, 
        bloodOxygen: _simSpO2Enabled ? _simSpO2 : null,
        bodyTemperature: _simTempEnabled ? _simTemp : null,
        bloodPressureSystolic: _simSystolicEnabled ? _simSystolic : null,
        bloodPressureDiastolic: _simDiastolicEnabled ? _simDiastolic : null,
        readingTime: DateTime.now(),
        source: HealthSourceInfo(
          name: "Galaxy Watch6 (Simulated)",
          package: "com.emers.simulator",
          lastSynced: DateTime.now(),
          color: Colors.amber,
          isVerified: true,
          icon: Icons.offline_bolt_rounded,
        ),
      );
      
      await healthService.saveSnapshot(simulatedMetrics);
      
      if (mounted) {
        setState(() {
          _isSyncingSim = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Simulated watch vitals successfully synced!"),
            backgroundColor: Colors.amber,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSyncingSim = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Sync failed: $e"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _simulateWatchFall() {
    int countdown = 10;
    Timer? timer;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            timer ??= Timer.periodic(const Duration(seconds: 1), (t) {
              if (countdown > 1) {
                setModalState(() {
                  countdown--;
                });
              } else {
                t.cancel();
                Navigator.pop(ctx); // Close countdown dialog
                _triggerAutomaticFallSOS();
              }
            });

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
              backgroundColor: const Color(0xFF1E0E0E),
              title: const Row(
                children: [
                  Icon(Icons.warning_rounded, color: Colors.red, size: 28),
                  SizedBox(width: 12),
                  Text(
                    "Fall Detected!",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    "A critical fall was detected via your Galaxy Watch6.",
                    style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 80, height: 80,
                        child: CircularProgressIndicator(
                          value: countdown / 10,
                          strokeWidth: 6,
                          color: Colors.red,
                          backgroundColor: Colors.white10,
                        ),
                      ),
                      Text(
                        "$countdown",
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    "Sending emergency dispatch automatically if you do not cancel.",
                    style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    timer?.cancel();
                    Navigator.pop(ctx);
                  },
                  child: const Text("CANCEL", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    ).then((_) {
      timer?.cancel();
    });
  }

  void _triggerAutomaticFallSOS() {
    if (mounted) {
      _sosTriggerType = "Fall Detected";
      _triggerSOS();
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Automated SOS Dispatched: Watch Fall Incident Registered."),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
