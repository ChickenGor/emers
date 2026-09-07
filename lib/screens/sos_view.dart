import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:geocoding/geocoding.dart';
import 'package:torch_light/torch_light.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:action_slider/action_slider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:camera/camera.dart';
import 'package:emers2/l10n/app_localizations.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../widgets/common_widgets.dart';
import '../services/firestore_service.dart';
import 'report_page.dart';
import 'emergency_helper_page.dart';

class SOSView extends StatefulWidget {
  final Function(bool) onThemeChanged;
  final List<CameraDescription> cameras;
  final String triggerType;

  const SOSView({
    super.key,
    required this.onThemeChanged,
    required this.cameras,
    this.triggerType = "SOS Triggered",
  });

  @override
  State<SOSView> createState() => _SOSViewState();
}

class _SOSViewState extends State<SOSView> {
  double _lat = 0, _lng = 0;
  String _address = "Locating...";
  bool _isFlashOn = false;
  bool _isSirenOn = false;
  final AudioPlayer _sirenPlayer = AudioPlayer();
  final AudioPlayer _aedBeepPlayer = AudioPlayer();
  Timer? _aedTimer;
  bool _isAedBeepOn = false;
  int _aedBpm = 110;
  bool _aedPulse = false;
  bool _isCprGuidanceOn = false;

  @override
  void initState() {
    super.initState();
    _startSOSSequence();
  }

  String? _reportId;

  void _startSOSSequence() async {
    try {
      final pos = await geo.Geolocator.getCurrentPosition();
      List<Placemark> placemarks = await Geocoding().placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      );
      
      double latVal = pos.latitude;
      double lngVal = pos.longitude;
      String addrVal = "Locating...";
      if (placemarks.isNotEmpty) {
        final p = placemarks[0];
        addrVal = "${p.street ?? ''}, ${p.locality ?? ''}, ${p.administrativeArea ?? ''}".trim();
        if (addrVal.startsWith(",")) addrVal = addrVal.substring(1).trim();
        if (addrVal.endsWith(",")) addrVal = addrVal.substring(0, addrVal.length - 1).trim();
        if (addrVal.isEmpty) addrVal = "Unknown Location";
      }

      if (mounted) {
        setState(() {
          _lat = latVal;
          _lng = lngVal;
          _address = addrVal;
        });
      }

      // Automatically post this emergency dispatch to Firestore database
      final id = await FirestoreService().submitSOSReport(
        lat: latVal,
        lng: lngVal,
        address: addrVal,
        type: widget.triggerType,
      );
      if (mounted) {
        setState(() {
          _reportId = id;
        });
        debugPrint("SOS dispatch document successfully posted. ID: $id");
      }
    } catch (e) {
      debugPrint("Error creating active SOS dispatch: $e");
    }
  }

  Future<void> _toggleFlashlight() async {
    try {
      if (_isFlashOn) {
        await TorchLight.disableTorch();
      } else {
        await TorchLight.enableTorch();
      }
      if (!mounted) return;
      setState(() => _isFlashOn = !_isFlashOn);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.flashOn),
        ),
      );
    }
  }

  Future<void> _toggleSiren() async {
    try {
      if (_isSirenOn) {
        await _sirenPlayer.stop();
      } else {
        await _sirenPlayer.setReleaseMode(ReleaseMode.loop);
        await _sirenPlayer.setVolume(1.0);
        await _sirenPlayer.play(AssetSource('sounds/siren.mp3'));
      }
      if (!mounted) return;
      setState(() => _isSirenOn = !_isSirenOn);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.sirenOff)),
      );
    }
  }

  Future<void> _playAedBeepTick() async {
    try {
      await _aedBeepPlayer.stop();
      await _aedBeepPlayer.play(AssetSource('sounds/beep.mp3'));
    } catch (_) {}
  }

  void _triggerAedPulse() {
    if (!mounted || !_isAedBeepOn) return;
    setState(() => _aedPulse = true);
    Future.delayed(const Duration(milliseconds: 160), () {
      if (!mounted || !_isAedBeepOn) return;
      setState(() => _aedPulse = false);
    });
  }

  Future<void> _startAedBeep() async {
    _aedTimer?.cancel();
    final interval = Duration(milliseconds: (60000 / _aedBpm).round());
    setState(() => _isAedBeepOn = true);
    await _playAedBeepTick();
    _triggerAedPulse();
    _aedTimer = Timer.periodic(interval, (_) {
      _playAedBeepTick();
      _triggerAedPulse();
    });
  }

  Future<void> _stopAedBeep() async {
    _aedTimer?.cancel();
    _aedTimer = null;
    await _aedBeepPlayer.stop();
    if (!mounted) return;
    setState(() {
      _isAedBeepOn = false;
      _aedPulse = false;
    });
  }

  Future<void> _showAedBpmSheet() async {
    int tempBpm = _aedBpm;
    await showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.of(context)!.aedBeepSpeed,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                RadioGroup<int>(
                  groupValue: tempBpm,
                  onChanged: (value) => setSheetState(() => tempBpm = value!),
                  child: Column(
                    children: [
                      RadioListTile<int>(
                        title: const Text("100 BPM"),
                        value: 100,
                      ),
                      RadioListTile<int>(
                        title: const Text("110 BPM (Default)"),
                        value: 110,
                      ),
                      RadioListTile<int>(
                        title: const Text("120 BPM"),
                        value: 120,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          setState(() => _aedBpm = tempBpm);
                          await _stopAedBeep();
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                        },
                        child: Text(AppLocalizations.of(context)!.stop),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          setState(() => _aedBpm = tempBpm);
                          await _startAedBeep();
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                        },
                        child: Text("${AppLocalizations.of(context)!.start} ($tempBpm BPM)"),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _call999(ActionSliderController controller) async {
    controller.loading();
    final Uri uri = Uri(scheme: 'tel', path: '999');
    final bool launched = await launchUrl(uri);

    if (!mounted) return;
    if (launched) {
      controller.success();
    } else {
      controller.failure();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Unable to open dialer for 999.")),
      );
    }
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    controller.reset();
  }

  Future<void> _showReportDialog(ActionSliderController controller) async {
    controller.loading();
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    controller.success();
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    controller.reset();

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ReportPage(cameras: widget.cameras)),
    );
  }

  Future<void> _showCprGuidance() async {
    setState(() => _isCprGuidanceOn = true);
    final List<Map<String, String>> drsabcd = [
      {
        "step": "D - Danger",
        "guide":
            "Check for danger to yourself, the person, and others before helping.",
      },
      {
        "step": "R - Response",
        "guide": "Check response: talk loudly and gently tap shoulders.",
      },
      {
        "step": "S - Send for Help",
        "guide": "Call 999 immediately and ask for an AED if available.",
      },
      {
        "step": "A - Airway",
        "guide": "Open airway with head tilt and chin lift.",
      },
      {
        "step": "B - Breathing",
        "guide":
            "Look, listen, and feel for normal breathing for up to 10 seconds.",
      },
      {
        "step": "C - CPR",
        "guide":
            "Start chest compressions: 100-120/min, depth 5-6 cm, center of chest.",
      },
      {
        "step": "D - Defibrillation",
        "guide": "Use AED as soon as possible and follow voice prompts.",
      },
    ];
    final List<IconData> stepIcons = [
      Icons.warning_amber_rounded,
      Icons.record_voice_over_rounded,
      Icons.call_rounded,
      Icons.air_rounded,
      Icons.favorite_rounded,
      Icons.front_hand_rounded,
      Icons.bolt_rounded,
    ];

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final bool isDark = Theme.of(ctx).brightness == Brightness.dark;
        final PageController pageController = PageController();
        int currentIndex = 0;

        return StatefulBuilder(
          builder: (context, setModalState) => Dialog(
            elevation: 0,
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.zero,
            child: SafeArea(
              child: Container(
                width: double.infinity,
                height: double.infinity,
                color: isDark ? Colors.black : Colors.white,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocalizations.of(context)!.cprGuidanceTitle,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.close,
                              color: isDark ? Colors.white : Colors.black,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        children: [
                          Icon(
                            Icons.swipe_rounded,
                            size: 18,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppLocalizations.of(context)!.swipeSteps,
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white70 : Colors.black54,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: PageView.builder(
                        controller: pageController,
                        itemCount: drsabcd.length,
                        onPageChanged: (value) =>
                            setModalState(() => currentIndex = value),
                        itemBuilder: (context, index) {
                          final item = drsabcd[index];
                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                color: isDark
                                    ? const Color(0xFF121212)
                                    : const Color(0xFFF8F5F0),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.2 : 0.08,
                                    ),
                                    blurRadius: 20,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: Colors.red.withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          stepIcons[index],
                                          color: Colors.red,
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          "${AppLocalizations.of(context)!.step} ${index + 1}",
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.red,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  Text(
                                    item["step"]!,
                                    style: TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    item["guide"]!,
                                    style: TextStyle(
                                      fontSize: 16,
                                      height: 1.5,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? Colors.white12
                                          : Colors.black.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      AppLocalizations.of(context)!.cprTip,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark
                                            ? Colors.white60
                                            : Colors.black54,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          drsabcd.length,
                          (dotIndex) => AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: currentIndex == dotIndex ? 20 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: currentIndex == dotIndex
                                  ? Colors.red
                                  : Colors.grey.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: ElevatedButton.icon(
                        onPressed: _showAedBpmSheet,
                        icon: Transform.scale(
                          scale: (_isAedBeepOn && _aedPulse) ? 1.25 : 1.0,
                          child: Icon(
                            _isAedBeepOn ? Icons.graphic_eq : Icons.monitor_heart,
                            color: (_isAedBeepOn && _aedPulse)
                                ? Colors.yellowAccent
                                : Colors.white,
                          ),
                        ),
                        label: Text(
                          _isAedBeepOn
                              ? "AED Rhythm Active ($_aedBpm BPM)"
                              : "Open AED Rhythm",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          backgroundColor: _isAedBeepOn
                              ? Colors.red
                              : const Color(0xFF003D33),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _isCprGuidanceOn = false);
  }

  @override
  void dispose() {
    _aedTimer?.cancel();
    _aedBeepPlayer.dispose();
    _sirenPlayer.dispose();
    TorchLight.disableTorch().catchError((_) {});
    if (_reportId != null) {
      debugPrint("Closing active SOS dispatch session: $_reportId");
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isActive = _isFlashOn || _isSirenOn || _isAedBeepOn;

    return Scaffold(
      backgroundColor: Colors.red, // Solid Red Header area
      body: Column(
        children: [
          StandardTopBar(
            backgroundColor: Colors.red,
            child: Row(
              children: [
                if (Navigator.canPop(context))
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 36),
                Expanded(
                  child: Center(
                    child: Text(
                      isActive 
                          ? AppLocalizations.of(context)!.emergencySignalActive.toUpperCase()
                          : "EMERGENCY COMMAND CENTER",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 36),
              ],
            ),
          ),
          
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF121212) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                child: Stack(
                  children: [
                    // Background Pulse Animation (when active)
                    if (isActive)
                      _buildPulseBackground(isDark),

                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Location Dashboard
                          _buildLocationCard(isDark),
                          const SizedBox(height: 32),

                          // 2. Critical Action Zone (999 & Report)
                          const Text(
                            "IMMEDIATE ASSISTANCE",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2),
                          ),
                          const SizedBox(height: 12),
                          MainCard(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                ActionSlider.standard(
                                  sliderBehavior: SliderBehavior.stretch,
                                  width: double.infinity,
                                  height: 60,
                                  toggleColor: Colors.red,
                                  backgroundColor: Colors.red.withValues(alpha: 0.1),
                                  boxShadow: const [],
                                  action: _call999,
                                  child: Text(
                                    AppLocalizations.of(context)!.slideToCall999,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ActionSlider.standard(
                                  sliderBehavior: SliderBehavior.stretch,
                                  width: double.infinity,
                                  height: 60,
                                  toggleColor: Colors.grey[800]!,
                                  backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                  boxShadow: const [],
                                  action: _showReportDialog,
                                  child: Text(
                                    AppLocalizations.of(context)!.slideToReport,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),

                          // 3. Emergency Helper (AI/Logic Triage)
                          const Text(
                            "SITUATIONAL GUIDANCE",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2),
                          ),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EmergencyHelperPage(
                                  cameras: widget.cameras,
                                  onThemeChanged: widget.onThemeChanged,
                                ),
                              ),
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.blue.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(color: Colors.blue, borderRadius: BorderRadius.circular(16)),
                                    child: const Icon(Icons.psychology_outlined, color: Colors.white, size: 28),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppLocalizations.of(context)!.emergencyHelper.toUpperCase(),
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.blue),
                                        ),
                                        const Text(
                                          "Interactive step-by-step triage",
                                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.blue, size: 16),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 32),

                          // 4. Utility Grid
                          const Text(
                            "RESCUE UTILITIES",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2),
                          ),
                          const SizedBox(height: 12),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.3,
                            children: [
                              _buildUtilityCard(
                                icon: _isFlashOn ? Icons.flash_on : Icons.flash_off,
                                label: _isFlashOn ? "FLASH ON" : "FLASH OFF",
                                isActive: _isFlashOn,
                                onTap: _toggleFlashlight,
                                color: Colors.orange,
                                isDark: isDark,
                              ),
                              _buildUtilityCard(
                                icon: _isSirenOn ? Icons.volume_up : Icons.volume_off,
                                label: _isSirenOn ? "SIREN ON" : "SIREN OFF",
                                isActive: _isSirenOn,
                                onTap: _toggleSiren,
                                color: Colors.redAccent,
                                isDark: isDark,
                              ),
                              _buildUtilityCard(
                                icon: Icons.graphic_eq,
                                label: "AED RHYTHM",
                                isActive: _isAedBeepOn,
                                onTap: _showAedBpmSheet,
                                color: Colors.teal,
                                isDark: isDark,
                                subLabel: _isAedBeepOn ? "$_aedBpm BPM" : "Inactive",
                              ),
                              _buildUtilityCard(
                                icon: Icons.health_and_safety,
                                label: "CPR GUIDE",
                                isActive: _isCprGuidanceOn,
                                onTap: _showCprGuidance,
                                color: Colors.blue,
                                isDark: isDark,
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 140),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPulseBackground(bool isDark) {
    return Center(
      child: Container(
        width: 300,
        height: 300,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.red.withValues(alpha: 0.1),
        ),
      ).animate(onPlay: (c) => c.repeat()).scale(
        begin: const Offset(1, 1),
        end: const Offset(3, 3),
        duration: 2.seconds,
        curve: Curves.easeOut,
      ).fadeOut(duration: 2.seconds),
    );
  }

  Widget _buildLocationCard(bool isDark) {
    return MainCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.my_location, color: Colors.red, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "CURRENT ADDRESS",
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1),
                    ),
                    Text(
                      _address,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildLocationStat("LATITUDE", _lat.toStringAsFixed(4)),
              _buildLocationStat("LONGITUDE", _lng.toStringAsFixed(4)),
              _buildLocationStat("ACCURACY", "HIGH"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStat(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.w900, letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }

  Widget _buildUtilityCard({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
    required Color color,
    required bool isDark,
    String? subLabel,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        opacity: isActive ? 0.9 : 0.6,
        borderColor: isActive ? color.withValues(alpha: 0.5) : null,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isActive ? color : Colors.grey, size: 28),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: isActive ? (isDark ? Colors.white : Colors.black87) : Colors.grey,
              ),
            ),
            if (subLabel != null)
              Text(
                subLabel,
                style: const TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold),
              ),
          ],
        ),
      ),
    );
  }
}
