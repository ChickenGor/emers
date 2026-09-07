import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:emers2/widgets/common_widgets.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class MedicalIDView extends StatefulWidget {
  const MedicalIDView({super.key});

  @override
  State<MedicalIDView> createState() => _MedicalIDViewState();
}

class _MedicalIDViewState extends State<MedicalIDView> {
  final Map<String, String> _medInfo = {
    'name': 'User',
    'dob': 'N/A',
    'blood': 'N/A',
    'weight': 'N/A',
    'height': 'N/A',
    'conditions': 'None',
    'medications': 'None',
    'photo': '',
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _medInfo['name'] = prefs.getString('user_name') ?? "User";
      _medInfo['dob'] = prefs.getString('med_dob') ?? "N/A";
      _medInfo['blood'] = prefs.getString('med_blood') ?? "N/A";
      _medInfo['weight'] = prefs.getString('med_weight') ?? "N/A";
      _medInfo['height'] = prefs.getString('med_height') ?? "N/A";
      _medInfo['conditions'] = prefs.getString('med_conditions') ?? "None";
      _medInfo['medications'] = prefs.getString('med_medications') ?? "None";
      _medInfo['photo'] = prefs.getString('user_photo') ?? "";
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.red, // High visibility background
      body: Column(
        children: [
          StandardTopBar(
            backgroundColor: Colors.red,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 8),
                Text(
                  "EMERGENCY MEDICAL ID",
                  style: GoogleFonts.spaceGrotesk(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? Colors.black : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // Paramedic Notice
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.medical_information, color: Colors.red),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "THIS INFORMATION IS FOR EMERGENCY RESPONDERS ONLY.",
                              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w900, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    
                    // Profile Header
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.grey[200],
                          backgroundImage: _medInfo['photo']!.isNotEmpty
                              ? FileImage(File(_medInfo['photo']!))
                              : null,
                          child: _medInfo['photo']!.isEmpty
                              ? const Icon(Icons.person, size: 50, color: Colors.grey)
                              : null,
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _medInfo['name']!.toUpperCase(),
                                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Date of Birth: ${_medInfo['dob']}",
                                style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                    
                    // Critical Metrics Grid
                    Row(
                      children: [
                        Expanded(child: _buildCriticalCard("BLOOD TYPE", _medInfo['blood']!, Icons.bloodtype, Colors.red)),
                        const SizedBox(width: 16),
                        Expanded(child: _buildCriticalCard("BMI CATEGORY", "NORMAL", Icons.monitor_weight, Colors.green)),
                      ],
                    ),
                    const SizedBox(height: 32),
                    
                    // Conditions & Medications (Large Font)
                    _buildConditionSection("MEDICAL CONDITIONS", _medInfo['conditions']!),
                    const SizedBox(height: 24),
                    _buildConditionSection("CURRENT MEDICATIONS", _medInfo['medications']!),
                    
                    const SizedBox(height: 40),
                    
                    // ICE Contacts
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "EMERGENCY CONTACTS (ICE)",
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.grey, letterSpacing: 1),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildIceContact("Emergency Helper", "999", isDark),
                    
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCriticalCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 32),
          const SizedBox(height: 12),
          Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  Widget _buildConditionSection(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1)),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildIceContact(String name, String phone, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(color: Colors.green, shape: BoxShape.circle),
            child: const Icon(Icons.phone, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 13)),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => launchUrl(Uri.parse("tel:$phone")),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            child: const Text("CALL"),
          ),
        ],
      ),
    );
  }
}
