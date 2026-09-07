import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../widgets/common_widgets.dart';
import '../utils/app_design.dart';
import 'safety_chat_page.dart';
import 'package:camera/camera.dart';

class EmergencyHelperPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;

  const EmergencyHelperPage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
  });

  @override
  State<EmergencyHelperPage> createState() => _EmergencyHelperPageState();
}

class _EmergencyHelperPageState extends State<EmergencyHelperPage> {
  int _currentStep = 0;
  final List<Map<String, dynamic>> _history = [];

  final List<Map<String, dynamic>> _nodes = [
    {
      "id": 0,
      "question": "IS THE PERSON BREATHING?",
      "sub": "Look for chest movement and listen for breath.",
      "options": [
        {"text": "YES", "next": 1, "color": Colors.green},
        {"text": "NO / UNKNOWN", "next": 2, "color": Colors.red},
      ]
    },
    {
      "id": 1,
      "question": "IS THERE SEVERE BLEEDING?",
      "sub": "Look for heavy spurting or pooling blood.",
      "options": [
        {"text": "YES", "next": 3, "color": Colors.red},
        {"text": "NO", "next": 4, "color": Colors.green},
      ]
    },
    {
      "id": 2, // No Breathing
      "instruction": "START CPR IMMEDIATELY",
      "steps": [
        "Call 999 and request an AED.",
        "Push hard and fast in the center of the chest.",
        "100-120 compressions per minute.",
        "Allow chest to recoil completely."
      ],
      "isTerminal": true,
      "type": "emergency"
    },
    {
      "id": 3, // Severe Bleeding
      "instruction": "CONTROL THE BLEEDING",
      "steps": [
        "Apply direct pressure with a clean cloth.",
        "Do not remove the cloth if it soaks through.",
        "Elevate the wound if possible.",
        "Apply a tourniquet if bleeding is life-threatening."
      ],
      "isTerminal": true,
      "type": "emergency"
    },
    {
      "id": 4, // Stable but needs check
      "instruction": "MONITOR AND COMFORT",
      "steps": [
        "Keep them warm and calm.",
        "Check for other minor injuries.",
        "Stay with them until help arrives.",
        "Do not give them anything to eat or drink."
      ],
      "isTerminal": true,
      "type": "stable"
    }
  ];

  void _next(int nextId, String optionText) {
    setState(() {
      _history.add({"step": _currentStep, "choice": optionText});
      _currentStep = nextId;
    });
  }

  void _reset() {
    setState(() {
      _currentStep = 0;
      _history.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final node = _nodes.firstWhere((n) => n['id'] == _currentStep);
    final bool isTerminal = node['isTerminal'] ?? false;

    return Scaffold(
      body: Column(
        children: [
          StandardTopBar(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, size: 20, color: Colors.black),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    "EMERGENCY HELPER",
                    style: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.black),
                  ),
                ),
                if (_history.isNotEmpty)
                  TextButton(
                    onPressed: _reset,
                    child: const Text("RESET", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      if (!isTerminal) ...[
                        _buildStepIndicator(),
                        const SizedBox(height: 40),
                        Icon(Icons.help_outline_rounded, size: 64, color: isDark ? Colors.white24 : Colors.black12),
                        const SizedBox(height: 24),
                        Text(
                          node['question'],
                          textAlign: TextAlign.center,
                          style: GoogleFonts.spaceGrotesk(fontSize: 28, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          node['sub'],
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        const SizedBox(height: 60),
                        ... (node['options'] as List).map((opt) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _buildLargeOption(opt['text'], opt['color'], () => _next(opt['next'], opt['text'])),
                        )),
                      ] else ...[
                        _buildTerminalState(node, isDark),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          
          _buildAIFooter(isDark),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (index) {
        bool active = index <= _history.length;
        return Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: active ? AppColors.danger : Colors.grey.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }

  Widget _buildLargeOption(String text, Color color, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 72,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
      ),
    );
  }

  Widget _buildTerminalState(Map<String, dynamic> node, bool isDark) {
    final bool isEmergency = node['type'] == 'emergency';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isEmergency ? Colors.red.withValues(alpha: 0.1) : Colors.green.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isEmergency ? Icons.warning_rounded : Icons.check_circle_rounded,
            size: 64,
            color: isEmergency ? Colors.red : Colors.green,
          ),
        ),
        const SizedBox(height: 32),
        Text(
          node['instruction'],
          textAlign: TextAlign.center,
          style: GoogleFonts.spaceGrotesk(fontSize: 26, fontWeight: FontWeight.w900, color: isEmergency ? Colors.red : Colors.green),
        ),
        const SizedBox(height: 40),
        ... (node['steps'] as List).map((step) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.arrow_right_rounded, color: Colors.red),
              const SizedBox(width: 12),
              Expanded(child: Text(step, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.4))),
            ],
          ),
        )),
        const SizedBox(height: 40),
        SizedBox(
          width: double.infinity,
          height: 60,
          child: OutlinedButton(
            onPressed: _reset,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text("I NEED TO CHECK SOMETHING ELSE", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _buildAIFooter(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A1A1A) : Colors.grey[50],
        border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05))),
      ),
      child: Column(
        children: [
          const Text("Situation not listed?", style: TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SafetyChatPage(onThemeChanged: widget.onThemeChanged, cameras: widget.cameras))),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.aiGradientStart, AppColors.aiGradientEnd]),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                  SizedBox(width: 10),
                  Text("ASK EMERA AI FOR GUIDANCE", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
