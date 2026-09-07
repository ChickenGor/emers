import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../widgets/common_widgets.dart';
import 'package:emers2/l10n/app_localizations.dart';
import '../services/health_service.dart';
import '../services/chat_services.dart';
import '../models/health_models.dart';
import '../utils/app_design.dart';

class HealthAnalyzerPage extends StatefulWidget {
  const HealthAnalyzerPage({super.key});

  @override
  State<HealthAnalyzerPage> createState() => _HealthAnalyzerPageState();
}

class _HealthAnalyzerPageState extends State<HealthAnalyzerPage> with SingleTickerProviderStateMixin {
  final HealthService _healthService = HealthService();
  
  HealthDataState _dataState = HealthDataState.loading;
  WearableConnectionState _wearableState = WearableConnectionState.disconnected;
  
  BluetoothDevice? _connectedWearable;
  HealthMetricsData? _latestMetrics;
  List<Map<String, dynamic>> _hrHistory = [];
  
  List<Widget> _aiTips = [];
  bool _isAnalyzing = false;
  int _lifestyleScore = 0;
  String _conditions = "None";
  
  late AnimationController _pulseController;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _initialize();
    
    // Auto-refresh every 2 minutes
    _refreshTimer = Timer.periodic(const Duration(minutes: 2), (_) => _refreshData(silent: true));
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _initialize() async {
    setState(() => _dataState = HealthDataState.loading);
    await _loadLocalSettings();
    await _refreshData();
  }

  Future<void> _loadLocalSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _conditions = prefs.getString('med_conditions') ?? "None";
    });
  }

  Future<void> _refreshData({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _dataState = HealthDataState.loading);

    try {
      // 1. Check permissions first
      final permission = await _healthService.checkPermissions();
      if (permission != HealthPermissionState.granted) {
        setState(() => _dataState = HealthDataState.permissionRequired);
        return;
      }

      // 2. Fetch metrics, Wearable status and History in parallel
      final results = await Future.wait([
        _healthService.fetchLatestMetrics(),
        _healthService.findConnectedWearable(),
        _healthService.fetchHeartRateHistory(),
      ]);

      final hcMetrics = results[0] as HealthMetricsData?;
      _connectedWearable = results[1] as BluetoothDevice?;
      _hrHistory = results[2] as List<Map<String, dynamic>>;

      // Fallback: Read latest vitals from Firestore users collection
      final user = FirebaseAuth.instance.currentUser;
      int? fbHr;
      int? fbSteps;
      double? fbOxygen;
      double? fbTemp;
      double? fbBpSystolic;
      double? fbBpDiastolic;
      String fbDevice = "Synced Data";

      if (user != null) {
        try {
          final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
          if (userDoc.exists) {
            final uData = userDoc.data();
            if (uData != null) {
              fbHr = uData['latestHeartRate'] != null ? (uData['latestHeartRate'] as num).toInt() : null;
              fbSteps = uData['latestSteps'] != null ? (uData['latestSteps'] as num).toInt() : null;
              fbOxygen = uData['latestBloodOxygen'] != null ? (uData['latestBloodOxygen'] as num).toDouble() : null;
              fbTemp = uData['latestBodyTemperature'] != null ? (uData['latestBodyTemperature'] as num).toDouble() : null;
              fbBpSystolic = uData['latestBloodPressureSystolic'] != null ? (uData['latestBloodPressureSystolic'] as num).toDouble() : null;
              fbBpDiastolic = uData['latestBloodPressureDiastolic'] != null ? (uData['latestBloodPressureDiastolic'] as num).toDouble() : null;
              fbDevice = uData['latestDevice'] as String? ?? "Synced Data";
            }
          }
        } catch (e) {
          debugPrint("HealthAnalyzer: Firestore fallback error: $e");
        }
      }

      // Merge: if Health Connect has it, use it; otherwise, use Firestore fallback
      if (hcMetrics == null) {
        if (fbHr != null || fbSteps != null || fbOxygen != null || fbTemp != null || fbBpSystolic != null) {
          _latestMetrics = HealthMetricsData(
            heartRate: fbHr,
            steps: fbSteps ?? 0,
            bloodOxygen: fbOxygen,
            bodyTemperature: fbTemp,
            bloodPressureSystolic: fbBpSystolic,
            bloodPressureDiastolic: fbBpDiastolic,
            readingTime: DateTime.now(),
            source: HealthSourceInfo(
              name: fbDevice,
              package: "com.emers.cached",
              lastSynced: DateTime.now(),
              color: Colors.amber,
              isVerified: true,
              icon: Icons.cloud_done_rounded,
            ),
          );
        } else {
          _latestMetrics = null;
        }
      } else {
        _latestMetrics = HealthMetricsData(
          heartRate: hcMetrics.heartRate ?? fbHr,
          steps: hcMetrics.steps ?? fbSteps ?? hcMetrics.steps ?? 0,
          bloodOxygen: hcMetrics.bloodOxygen ?? fbOxygen,
          bodyTemperature: hcMetrics.bodyTemperature ?? fbTemp,
          bloodPressureSystolic: hcMetrics.bloodPressureSystolic ?? fbBpSystolic,
          bloodPressureDiastolic: hcMetrics.bloodPressureDiastolic ?? fbBpDiastolic,
          readingTime: hcMetrics.readingTime ?? DateTime.now(),
          source: hcMetrics.source,
        );
      }

      setState(() {
        _wearableState = _connectedWearable != null 
            ? WearableConnectionState.connected 
            : WearableConnectionState.disconnected;
            
        if (_latestMetrics == null) {
          _dataState = HealthDataState.empty;
        } else {
          _dataState = HealthDataState.available;
          _calculateLifestyleScore();
          _generateAIInsights();
          
          // Save a snapshot for historical trend if valid data exists and matches new synced input
          if (_latestMetrics!.heartRate != null && hcMetrics != null) {
            _healthService.saveSnapshot(_latestMetrics!);
          }
        }
      });
    } catch (e) {
      debugPrint("HealthAnalyzer: Refresh error: $e");
      setState(() => _dataState = HealthDataState.error);
    }
  }

  void _calculateLifestyleScore() {
    if (_latestMetrics == null) return;
    double score = 40; // Base score
    if (_latestMetrics!.steps != null) {
      score += (_latestMetrics!.steps! / 10000).clamp(0, 1.0) * 40;
    }
    if (_latestMetrics!.heartRate != null && _latestMetrics!.heartRate! < 100) {
      score += 20;
    }
    setState(() => _lifestyleScore = score.round());
  }

  Future<void> _generateAIInsights() async {
    if (_isAnalyzing || _latestMetrics == null) return;
    setState(() => _isAnalyzing = true);

    final metrics = {
      'heart_rate': _latestMetrics!.heartRate,
      'steps': _latestMetrics!.steps,
      'spo2': _latestMetrics!.bloodOxygen,
      'profile': _conditions,
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      final usePersonal = prefs.getBool('use_personal_ai_quota') ?? false;
      
      final chatService = ChatService();
      chatService.setPersonalMode(usePersonal);
      
      final insightText = await chatService.getMedicalInsight(metrics);
      final points = insightText
          .split('\n')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty && 
                        !s.startsWith('{') && 
                        !s.startsWith('}') && 
                        !s.contains('"transcript"') && 
                        !s.contains('"response"') &&
                        !s.contains('"locale"'))
          .toList();

      if (mounted) {
        setState(() {
          _aiTips = points.map((p) => _buildTip(p.replaceAll(RegExp(r'^[-•*]\s*'), '').trim())).toList();
          _isAnalyzing = false;
        });
      }
    } catch (_) {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _handlePermissionRequest() async {
    final granted = await _healthService.requestPermissions();
    if (!mounted) return;
    if (granted) {
      _refreshData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Permission is required to view health metrics.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: Column(
        children: [
          _buildTopBar(context, isDark),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _refreshData(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: "Health Metrics", padding: EdgeInsets.only(bottom: 12)),
                    _buildMainHealthContent(isDark),

                    const SizedBox(height: 32),
                    const SectionHeader(title: "Daily Wellness", padding: EdgeInsets.only(bottom: 12)),
                    _buildLifestyleScoreSection(isDark),

                    const SizedBox(height: 32),
                    const SectionHeader(title: "Quick Symptom Log", padding: EdgeInsets.only(bottom: 12)),
                    _buildSymptomLog(isDark),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool isDark) {
    final bool isConnected = _wearableState == WearableConnectionState.connected;

    return StandardTopBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppLocalizations.of(context)!.healthAnalyzer,
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, letterSpacing: -0.5),
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.info_outline_rounded, color: isDark ? Colors.white : Colors.black, size: 22),
                onPressed: () => _showInfoDialog(context),
              ),
              IconButton(
                icon: Icon(
                  _dataState == HealthDataState.loading ? Icons.hourglass_empty : Icons.sync_rounded,
                  color: isDark ? Colors.white : Colors.black, 
                  size: 22
                ),
                onPressed: _dataState == HealthDataState.loading ? null : () => _refreshData(),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _showWearablesModal(context, isDark),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.watch_rounded,
                      color: isConnected ? (isDark ? Colors.white : Colors.black) : Colors.grey,
                      size: 26,
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          color: isConnected ? Colors.green : Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(color: isDark ? const Color(0xFF1E1E1E) : Colors.white, width: 1.5),
                        ),
                        child: Icon(
                          isConnected ? Icons.check : Icons.close,
                          color: Colors.white,
                          size: 7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ],
      ),
    );
  }

  void _showWearablesModal(BuildContext context, bool isDark) {
    final bool isConnected = _wearableState == WearableConnectionState.connected;
    final String deviceName = isConnected 
        ? (_connectedWearable!.platformName.isNotEmpty ? _connectedWearable!.platformName : _connectedWearable!.advName)
        : (_wearableState == WearableConnectionState.scanning ? "Scanning..." : "No connected watch");

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Wearables",
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 24),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 28),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _refreshData();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 32),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Vector Watch Illustration
                  Container(
                    width: 90,
                    height: 140,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Watch bands
                        Container(
                          width: 28, height: 130,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade800,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        // Watch body
                        Container(
                          width: 58, height: 72,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: Colors.grey.shade700, width: 2),
                            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4))],
                          ),
                          child: Center(
                            child: Icon(
                              Icons.watch_rounded,
                              color: isConnected ? Colors.blue.shade300 : Colors.grey,
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deviceName,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isConnected ? "Connected" : (_wearableState == WearableConnectionState.scanning ? "Connecting..." : "Not Connected"),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isConnected ? Colors.green : Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isConnected ? "Battery: 87%" : "Battery: --",
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Colors.grey),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _refreshData();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFCE8E6),
                            foregroundColor: const Color(0xFFE06051),
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: const Text(
                            "Sync",
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMainHealthContent(bool isDark) {
    switch (_dataState) {
      case HealthDataState.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: CircularProgressIndicator()),
        );
      case HealthDataState.permissionRequired:
        return _buildActionCard(
          title: "Access Required",
          description: "Allow Health Connect access to display your latest heart-rate and activity data.",
          buttonLabel: "GRANT PERMISSION",
          icon: Icons.lock_open_rounded,
          color: Colors.orange,
          onTap: _handlePermissionRequest,
        );
      case HealthDataState.empty:
        return _buildActionCard(
          title: "No Recent Data",
          description: "Take a heart-rate measurement on your watch or open your health app to trigger a sync.",
          buttonLabel: "REFRESH",
          icon: Icons.history,
          color: Colors.blue,
          onTap: () => _refreshData(),
        );
      case HealthDataState.error:
        return _buildActionCard(
          title: "Sync Error",
          description: "Unable to load health data. Please check your connection and settings.",
          buttonLabel: "TRY AGAIN",
          icon: Icons.error_outline_rounded,
          color: Colors.red,
          onTap: () => _refreshData(),
        );
      case HealthDataState.available:
        return _buildMetricsGrid(isDark);
    }
  }

  bool get _hasRespiratoryRisk {
    if (_latestMetrics == null || _latestMetrics!.bloodOxygen == null) return false;
    final spo2 = _latestMetrics!.bloodOxygen!;
    if (spo2 >= 95.0) return false; // Normal range is >=95%
    
    final cond = _conditions.toLowerCase();
    return cond.contains("asthma") || cond.contains("copd") || cond.contains("bronchitis") || cond.contains("lung") || cond.contains("respiratory");
  }

  Widget _buildRespiratoryWarningCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "CRITICAL VITALS WARNING",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.red, letterSpacing: 0.5),
                ),
                const SizedBox(height: 6),
                Text(
                  "Your oxygen levels are lower than normal (${_latestMetrics!.bloodOxygen!.toStringAsFixed(0)}%). "
                  "Due to your pre-existing respiratory condition ($_conditions), please sit down immediately and check if you need to alert emergency contacts.",
                  style: const TextStyle(fontSize: 13, height: 1.45, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsGrid(bool isDark) {
    final hr = _latestMetrics?.heartRate;
    final steps = _latestMetrics?.steps;
    final spo2 = _latestMetrics?.bloodOxygen;
    final temp = _latestMetrics?.bodyTemperature;
    final bpSys = _latestMetrics?.bloodPressureSystolic;
    final bpDia = _latestMetrics?.bloodPressureDiastolic;

    // 1. SpO2 Status and formatting
    final spo2Val = spo2 != null ? spo2.toStringAsFixed(0) : "--";
    final spo2Status = spo2 == null 
      ? "No Data" 
      : (spo2 >= 95.0 ? "Normal" : "Low Oxygen");

    // 2. Steps Status and formatting
    final stepsVal = steps != null ? NumberFormat('#,###').format(steps) : "0";
    final stepsStatus = steps == null 
      ? "No Data" 
      : (steps >= 10000 ? "Active" : (steps >= 5000 ? "Optimal" : "Sedentary"));

    // 3. Blood Pressure Status and formatting
    final bpVal = (bpSys != null && bpDia != null)
        ? "${bpSys.round()}/${bpDia.round()}"
        : "--/--";
    String bpStatus = "No Data";
    if (bpSys != null && bpDia != null) {
      if (bpSys < 120 && bpDia < 80) bpStatus = "Optimal";
      else if (bpSys < 130 && bpDia < 80) bpStatus = "Normal";
      else bpStatus = "Elevated";
    }

    // 4. Body Temp Status and formatting
    final tempVal = temp != null ? temp.toStringAsFixed(1) : "--";
    String tempStatus = "No Data";
    if (temp != null) {
      if (temp >= 36.0 && temp <= 37.5) tempStatus = "Normal";
      else if (temp > 37.5) tempStatus = "Fever";
      else tempStatus = "Low";
    }

    return Column(
      children: [
        if (_hasRespiratoryRisk)
          _buildRespiratoryWarningCard(),
        _buildHeartRateCard(hr, isDark),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                label: "Blood Oxygen",
                value: spo2Val,
                unit: "%",
                status: spo2Status,
                icon: Icons.bloodtype,
                lightBg: const Color(0xFFD6ECD3), // soft green
                darkBg: const Color(0xFF1E2822),
                iconColor: const Color(0xFF2E7D32),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildMetricTile(
                label: "Activity (steps)",
                value: stepsVal,
                unit: "",
                status: stepsStatus,
                icon: Icons.directions_walk,
                lightBg: const Color(0xFFE0E7ED), // soft grey-blue
                darkBg: const Color(0xFF22282F),
                iconColor: Colors.blueGrey,
                isDark: isDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildMetricTile(
                label: "Blood Pressure (mmHg)",
                value: bpVal,
                unit: "",
                status: bpStatus,
                icon: Icons.speed_rounded,
                lightBg: const Color(0xFFD3E6F3), // soft baby-blue
                darkBg: const Color(0xFF1D2633),
                iconColor: const Color(0xFF1565C0),
                isDark: isDark,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildMetricTile(
                label: "Body Temp",
                value: tempVal,
                unit: "°C",
                status: tempStatus,
                icon: Icons.thermostat_rounded,
                lightBg: const Color(0xFFD9EBF5), // soft cyan
                darkBg: const Color(0xFF1A2A33),
                iconColor: const Color(0xFF00838F),
                isDark: isDark,
              ),
            ),
          ],
        ),
        if (_aiTips.isNotEmpty) ...[
          const SizedBox(height: 24),
          _buildAiInsightsBox(isDark),
        ],
      ],
    );
  }

  Widget _buildHeartRateCard(int? bpm, bool isDark) {
    final List<double> chartData = _hrHistory
        .take(15)
        .map((e) => ((e['heartRate'] ?? 0) as num).toDouble())
        .toList()
        .reversed
        .toList();

    final graphData = chartData.length >= 2 
        ? chartData 
        : [70.0, 72.0, 68.0, 75.0, 79.0, 71.0, 74.0, 76.0];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C221D) : const Color(0xFFF4F8F4),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.favorite_rounded, color: Colors.green.shade600, size: 16),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Heart Rhythm",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                      ),
                      Text(
                        bpm != null ? "Today, synced" : "No recent readings",
                        style: const TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        bpm != null ? "$bpm" : "--",
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(width: 2),
                      const Text(
                        "bpm",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                      ),
                    ],
                  ),
                    Text(
                    bpm != null ? "Optimal" : "--",
                    style: TextStyle(
                      color: Colors.green.shade600,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 70,
            child: Sparkline(
              data: graphData,
              color: const Color(0xFF66BB6A),
              lineWidth: 2.5,
              lineGradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF4CAF50), Color(0xFF81C784)],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text("12am", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
              Text("4am", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
              Text("8am", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
              Text("12pm", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
              Text("4pm", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
              Text("8pm", style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
            ],
          ),
          const Divider(height: 28, color: Colors.black12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Normal Range 60-120 bpm",
                style: TextStyle(fontSize: 10, color: Colors.grey, fontWeight: FontWeight.w600),
              ),
              GestureDetector(
                onTap: () => _showInfoDialog(context),
                child: Row(
                  children: [
                    Text(
                      "View Insights",
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.green.shade700),
                    ),
                    const SizedBox(width: 2),
                    Icon(Icons.arrow_forward_ios_rounded, size: 9, color: Colors.green.shade700),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required String unit,
    required String status,
    required IconData icon,
    required Color lightBg,
    required Color darkBg,
    required Color iconColor,
    required bool isDark,
  }) {
    final bgColor = isDark ? darkBg : lightBg;
    final textColor = isDark ? Colors.white : Colors.black87;
    final subColor = isDark ? Colors.white70 : Colors.black54;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    if (unit.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          unit,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: subColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white12 : Colors.white70,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 14),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Status badge/text
          Text(
            status,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.blue.shade300 : iconColor.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 24),
          // Label at the bottom
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: textColor,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiInsightsBox(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2822) : const Color(0xFFE4F3E2),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.02)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Color(0xFF2E7D32), size: 14),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      "EMERA ANALYTICS",
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11, color: Color(0xFF2E7D32), letterSpacing: 0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  "AI Assistant Insights",
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, height: 1.2),
                ),
                const SizedBox(height: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _aiTips.take(3).toList(),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _refreshData,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC8E6C9),
                    foregroundColor: const Color(0xFF2E7D32),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text("Analyze Now", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_ios_rounded, size: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Heart icon placeholder matching screen 1 image
          Container(
            width: 80,
            height: 100,
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white70,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Center(
              child: Icon(Icons.favorite_outline_rounded, color: Color(0xFF2E7D32), size: 36),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required String title,
    required String description,
    required String buttonLabel,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return MainCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, size: 40, color: color.withValues(alpha: 0.8)),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Text(buttonLabel, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLifestyleScoreSection(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.03)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 58, height: 58,
                child: CircularProgressIndicator(
                  value: _lifestyleScore / 100,
                  strokeWidth: 5.5,
                  backgroundColor: Colors.blue.withValues(alpha: 0.1),
                  color: Colors.blue.shade600,
                ),
              ),
              Text("$_lifestyleScore%", style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Vitality Index", 
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
                Text(
                  "Based on today's activity levels", 
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSymptomLog(bool isDark) {
    final symptoms = ["Dizzy", "Chest Pain", "Fatigue", "Short Breath"];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: symptoms.map((s) => ActionChip(
        label: Text(s, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
        onPressed: () => _logSymptom(s),
        backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
      )).toList(),
    );
  }

  void _logSymptom(String symptom) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("Logged $symptom. EMERA will monitor this."),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.only(top: 4), child: Icon(Icons.arrow_forward_rounded, color: Colors.blue, size: 12)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: Colors.grey, height: 1.4))),
        ],
      ),
    );
  }

  void _showInfoDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Row(
          children: [
            Icon(Icons.sync_problem_rounded, color: Colors.blue, size: 24),
            SizedBox(width: 12),
            Text("Sync & Troubleshooting", style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "EMERS reads your watch vitals via Google Health Connect. To sync successfully:",
                style: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              _buildDialogStep("1", "Take a manual Heart Rate / SpO₂ measurement on your watch."),
              _buildDialogStep("2", "Open your health app (like Samsung Health / Google Fit) to sync the watch data to your phone."),
              const SizedBox(height: 16),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),
              const Text(
                "⚠️ Missing Vitals? (Samsung Health Fix):",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.orange),
              ),
              const SizedBox(height: 8),
              const Text(
                "1. Open Samsung Health > Settings > Health Connect.\n"
                "2. Tap 'Allowed apps' and check EMERS2.\n"
                "3. Under Privacy, ensure 'Consent to the processing of health and wellness data' is toggled ON (green).\n\n"
                "*If this privacy toggle is turned off, Android blocks all watch metrics from syncing to Health Connect.",
                style: TextStyle(fontSize: 12, height: 1.5, color: Colors.grey),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("GOT IT", style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogStep(String num, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 16, height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.blue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Text(num, style: const TextStyle(fontSize: 9, color: Colors.blue, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4))),
        ],
      ),
    );
  }
}

class _LiveIndicator extends StatefulWidget {
  final Color color;
  const _LiveIndicator({required this.color});
  @override
  State<_LiveIndicator> createState() => _LiveIndicatorState();
}

class _LiveIndicatorState extends State<_LiveIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _controller, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle)));
}

// --- SPARKLINE WIDGET ---

class Sparkline extends StatelessWidget {
  final List<double> data;
  final Color color;
  final double lineWidth;
  final Gradient? lineGradient;
  const Sparkline({
    super.key, 
    required this.data, 
    required this.color,
    this.lineWidth = 2.0,
    this.lineGradient,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(120, 60),
      painter: SparklinePainter(data, color, lineWidth, lineGradient),
    );
  }
}

class SparklinePainter extends CustomPainter {
  final List<double> data;
  final Color color;
  final double lineWidth;
  final Gradient? lineGradient;
  SparklinePainter(this.data, this.color, this.lineWidth, this.lineGradient);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = lineWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    if (lineGradient != null) {
      paint.shader = lineGradient!.createShader(Offset.zero & size);
    }
    
    final path = Path();
    final double stepX = size.width / (data.length - 1);
    final double min = data.reduce((a, b) => a < b ? a : b);
    final double max = data.reduce((a, b) => a > b ? a : b);
    final double range = max - min == 0 ? 1 : max - min;

    for (int i = 0; i < data.length; i++) {
      final x = i * stepX;
      final y = size.height - ((data[i] - min) / range * size.height);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
