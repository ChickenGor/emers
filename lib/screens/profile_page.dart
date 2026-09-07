import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:camera/camera.dart';

import 'package:emers2/l10n/app_localizations.dart';
import '../widgets/common_widgets.dart';

import 'auth_check.dart';
import 'emergency_contacts_page.dart';
import 'edit_profile_page.dart';
import 'feedback_page.dart';
import '../services/firestore_service.dart';
import '../services/admin_mode_service.dart';
import '../services/app_update_service.dart';
import '../utils/shared_prefs_util.dart';
import '../widgets/circular_crop_page.dart';

class ProfilePage extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final bool isTestMode;
  final Function(bool) onTestModeChanged;
  final Function(Locale) onLocaleChanged;
  const ProfilePage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.isTestMode,
    required this.onTestModeChanged,
    required this.onLocaleChanged,
  });

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  String _name = "User";
  String? _username;
  String? _photoUrl;
  int _points = 0;
  StreamSubscription? _userDataSubscription;

  final Map<String, String> _medInfo = {
    'DOB': '12/05/1995',
    'Blood': 'O+',
    'Weight': '0',
    'Height': '0',
    'Phone': 'N/A',
    'Conditions': 'None',
    'Medications': 'None',
  };

  @override
  void initState() {
    super.initState();
    _loadData();
    AdminModeService().isUserAdminNotifier.addListener(_onAdminStateChanged);
    AdminModeService().adminModeNotifier.addListener(_onAdminStateChanged);
  }

  void _onAdminStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AdminModeService().isUserAdminNotifier.removeListener(_onAdminStateChanged);
    AdminModeService().adminModeNotifier.removeListener(_onAdminStateChanged);
    _userDataSubscription?.cancel();
    super.dispose();
  }

  void _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final user = FirebaseAuth.instance.currentUser;
    
    // Load local cache first
    setState(() {
      _name = prefs.getString('user_name') ?? user?.displayName ?? "User";
      _username = prefs.getString('user_username');
      _photoUrl = prefs.getString('user_photo') ?? user?.photoURL;
      _medInfo['DOB'] = prefs.getString('med_dob') ?? "12/05/1995";
      _medInfo['Blood'] = prefs.getString('med_blood') ?? "O+";
      _medInfo['Weight'] = prefs.getString('med_weight') ?? "0";
      _medInfo['Height'] = prefs.getString('med_height') ?? "0";
      _medInfo['Phone'] = prefs.getString('user_hp') ?? "N/A";
      _medInfo['Conditions'] = prefs.getString('med_conditions') ?? "None";
      _medInfo['Medications'] = prefs.getString('med_medications') ?? "None";
    });

    // Listen to real-time updates from Firestore
    if (user != null) {
      final firestoreService = FirestoreService();
      _userDataSubscription = firestoreService.getUserDataStream(user.uid).listen((snapshot) {
        if (snapshot.exists && mounted) {
          final data = snapshot.data() as Map<String, dynamic>;
          final remotePhoto = data['photoUrl'] ?? data['selfie_path'];
          final remoteName = data['name'];
          setState(() {
            _points = data['points'] ?? 0;
            if (remoteName != null && (remoteName as String).isNotEmpty) {
              _name = remoteName;
            }
            if (remotePhoto != null && (remotePhoto as String).isNotEmpty) {
              _photoUrl = remotePhoto;
              prefs.setString('user_photo', remotePhoto);
            }
            
            // Sync username if set on server
            if (data['username'] != null && _username == null) {
              _username = data['username'];
              prefs.setString('user_username', _username!);
            }
          });
        }
      });
    }
  }

  String _calculateAge(String dob) {
    try {
      List<String> parts = dob.split('/');
      if (parts.length != 3) return "N/A";
      int day = int.parse(parts[0]);
      int month = int.parse(parts[1]);
      int year = int.parse(parts[2]);
      
      DateTime birthDate = DateTime(year, month, day);
      DateTime now = DateTime.now();
      
      int years = now.year - birthDate.year;
      int months = now.month - birthDate.month;
      
      if (months < 0 || (months == 0 && now.day < birthDate.day)) {
        years--;
        months += 12;
      }
      
      if (now.day < birthDate.day) {
        months--;
      }
      
      return "$years years old";
    } catch (e) {
      return "N/A";
    }
  }

  String _getBMICategory(String weightStr, String heightStr) {
    try {
      double weight = double.parse(weightStr);
      double heightCm = double.parse(heightStr);
      if (heightCm == 0) return "N/A";
      
      double heightM = heightCm / 100;
      double bmi = weight / (heightM * heightM);
      
      if (bmi < 18.5) return "Underweight";
      if (bmi < 25.0) return "Normal";
      if (bmi < 30.0) return "Overweight";
      return "Obese";
    } catch (e) {
      return "N/A";
    }
  }

  Future<void> _updatePhoto() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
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
                "Change Profile Photo",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Colors.blueAccent),
                title: const Text("Take Photo", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: Colors.purpleAccent),
                title: const Text("Choose from Gallery", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
    );
    if (image == null) return;

    if (!mounted) return;
    final File? croppedFile = await Navigator.push<File>(
      context,
      MaterialPageRoute(
        builder: (_) => CircularCropPage(
          imageFile: File(image.path),
          title: "Crop Profile Photo",
        ),
      ),
    );

    if (croppedFile == null) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      // Guest mode: save locally
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_photo', croppedFile.path);
      if (mounted) setState(() => _photoUrl = croppedFile.path);
      return;
    }

    // Show loading dialog
    if (!mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text("Uploading & syncing photo..."),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final firestoreService = FirestoreService();
      final downloadUrl = await firestoreService.uploadProfilePhoto(croppedFile, user.uid);

      if (downloadUrl != null) {
        // 1. Update Firestore user document
        await firestoreService.updateUserProfile(user.uid, {
          'photoUrl': downloadUrl,
          'selfie_path': downloadUrl,
        });

        // 2. Update FirebaseAuth user profile
        await user.updatePhotoURL(downloadUrl);

        // 3. Update SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_photo', downloadUrl);

        if (mounted) {
          setState(() => _photoUrl = downloadUrl);
          messenger.showSnackBar(
            const SnackBar(content: Text("Profile photo updated and synced successfully!")),
          );
        }
      } else {
        throw Exception("Storage returned empty download URL.");
      }
    } catch (e) {
      debugPrint("Photo upload error: $e");
      // Fallback: save photo locally so user photo is not lost on this device
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_photo', croppedFile.path);
      if (mounted) {
        setState(() => _photoUrl = croppedFile.path);
        final errStr = e.toString().replaceAll('Exception:', '').replaceAll('FirebaseException:', '').trim();
        messenger.showSnackBar(
          SnackBar(
            content: Text(errStr.contains('unauthorized')
                ? "Storage permission denied (check Firebase Storage rules). Photo saved on device."
                : "Online upload failed: $errStr. Photo saved on device."),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        navigator.pop(); // dismiss loading dialog
      }
    }
  }

  Future<void> _navigateToEditProfile() async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfilePage(
          name: _name,
          username: _username,
          photoUrl: _photoUrl,
          medInfo: Map<String, dynamic>.from(_medInfo),
        ),
      ),
    );

    if (updated == true) {
      _loadData();
    }
  }

  void _navigateToFeedback(String type) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FeedbackPage(initialType: type),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w900,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final user = FirebaseAuth.instance.currentUser;
    final bool isGuest = user == null;

    return Scaffold(
      body: Column(
        children: [
          StandardTopBar(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "Profile",
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                      fontSize: 20,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                if (!isGuest)
                  IconButton(
                    icon: const Icon(Icons.edit_note_rounded, color: Colors.red, size: 24),
                    onPressed: _navigateToEditProfile,
                    tooltip: AppLocalizations.of(context)!.editProfile,
                    padding: const EdgeInsets.all(8),
                    constraints: const BoxConstraints(),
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
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Section: Profile Photo, Name, and Email/Username
                      Row(
                        children: [
                          GestureDetector(
                            onTap: isGuest ? null : _updatePhoto,
                            child: CircleAvatar(
                              radius: 40,
                              backgroundColor: isDark ? Colors.white10 : Colors.grey[200],
                              backgroundImage: !isGuest && _photoUrl != null
                                  ? (_photoUrl!.startsWith('http')
                                        ? NetworkImage(_photoUrl!)
                                        : FileImage(File(_photoUrl!)) as ImageProvider)
                                  : null,
                              child: (isGuest || _photoUrl == null)
                                  ? const Icon(Icons.person, size: 40, color: Colors.grey)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 20),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isGuest ? "Guest User" : _name,
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                                Text(
                                  isGuest 
                                      ? "Login to sync your data" 
                                      : (_username ?? user.email ?? "No Email"),
                                  style: TextStyle(
                                    color: isDark ? Colors.white60 : Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                                if (!isGuest) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.stars_rounded, size: 14, color: Colors.red),
                                        const SizedBox(width: 4),
                                        Text(
                                          "$_points ${AppLocalizations.of(context)!.points}",
                                          style: const TextStyle(
                                            color: Colors.red,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      // Inner Medical Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFFD7FF00) : const Color(0xFFC8EA9F),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: isGuest 
                            ? _buildGuestLockedState()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildInfoRow(Icons.calendar_today, "Age", _calculateAge(_medInfo['DOB']!)),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(child: _buildInfoRow(Icons.monitor_weight_outlined, AppLocalizations.of(context)!.weight, "${_medInfo['Weight']} kg")),
                                      Expanded(child: _buildInfoRow(Icons.height_outlined, AppLocalizations.of(context)!.height, "${_medInfo['Height']} cm")),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  _buildBMIBadge(_getBMICategory(_medInfo['Weight']!, _medInfo['Height']!)),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 16),
                                    child: Divider(color: Colors.black12, height: 1),
                                  ),
                                  _buildInfoRow(Icons.bloodtype_outlined, AppLocalizations.of(context)!.bloodGroup, _medInfo['Blood']!),
                                  const SizedBox(height: 16),
                                  _buildInfoRow(Icons.warning_amber_rounded, AppLocalizations.of(context)!.medicalConditions, _medInfo['Conditions']!),
                                  const SizedBox(height: 16),
                                  _buildInfoRow(Icons.medication_outlined, AppLocalizations.of(context)!.medications, _medInfo['Medications']!),
                                ],
                              ),
                      ),
                      
                      _buildSectionHeader("Security", isDark),
                      _buildSecuritySection(isDark, isGuest),

                      _buildSectionHeader(AppLocalizations.of(context)!.language, isDark),
                      _buildLanguageSection(isDark),

                      _buildSectionHeader("Setting", isDark),
                      _buildSettingsSection(isDark),

                      _buildSectionHeader(AppLocalizations.of(context)!.supportAndFeedback, isDark),
                      _buildSupportSection(isDark),

                      const SizedBox(height: 40),
                      _buildLogoutButton(isDark, isGuest),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestLockedState() {
    return Column(
      children: [
        const Icon(Icons.lock_outline, size: 40, color: Colors.black26),
        const SizedBox(height: 12),
        const Text(
          "Medical ID Protected",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.black87),
        ),
        const Text(
          "Login to view your full profile",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54, fontSize: 12),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _handleExitGuestMode,
          style: ElevatedButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.1), foregroundColor: Colors.black),
          child: const Text("Login"),
        ),
      ],
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, {Color valueColor = Colors.black}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.black54),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.black54, fontSize: 11, fontWeight: FontWeight.bold)),
              Text(value, style: TextStyle(color: valueColor, fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBMIBadge(String category) {
    Color bgColor;
    Color textColor = Colors.black;
    switch (category) {
      case "Underweight": bgColor = Colors.blue.withValues(alpha: 0.2); break;
      case "Normal": bgColor = Colors.green.withValues(alpha: 0.2); break;
      case "Overweight": bgColor = Colors.orange.withValues(alpha: 0.2); break;
      case "Obese": bgColor = Colors.red.withValues(alpha: 0.2); break;
      default: bgColor = Colors.black.withValues(alpha: 0.1);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.black12),
      ),
      child: Text(
        category,
        style: TextStyle(color: textColor, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildSecuritySection(bool isDark, bool isGuest) {
    return Column(
      children: [
        _buildSettingTile(
          Icons.lock_outline,
          AppLocalizations.of(context)!.changePassword,
          isDark: isDark,
          onTap: isGuest ? null : () {},
        ),
        _buildSettingTile(
          Icons.fingerprint,
          AppLocalizations.of(context)!.biometricLock,
          trailing: Switch(
            value: true,
            onChanged: isGuest ? null : (v) {},
            activeThumbColor: Colors.blue,
          ),
          isDark: isDark,
        ),
        _buildSettingTile(
          Icons.contact_phone_outlined,
          AppLocalizations.of(context)!.emergencyContacts,
          isDark: isDark,
          onTap: isGuest 
              ? null 
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EmergencyContactsPage()),
                ),
        ),
      ],
    );
  }

  Widget _buildLanguageSection(bool isDark) {
    String currentLanguage = "English";
    final locale = Localizations.localeOf(context);
    if (locale.languageCode == 'ms') currentLanguage = "Bahasa Melayu";
    if (locale.languageCode == 'zh') currentLanguage = "Mandarin";

    return _buildSettingTile(
      Icons.language,
      AppLocalizations.of(context)!.language,
      trailing: Text(
        currentLanguage,
        style: const TextStyle(color: Colors.grey),
      ),
      isDark: isDark,
      onTap: () => _showLanguageDialog(isDark),
    );
  }

  void _showLanguageDialog(bool isDark) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        title: Text(AppLocalizations.of(context)!.language),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption("English", const Locale('en'), isDark),
            _buildLanguageOption("Bahasa Melayu", const Locale('ms'), isDark),
            _buildLanguageOption("Mandarin", const Locale('zh'), isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(String label, Locale locale, bool isDark) {
    final bool isSelected = Localizations.localeOf(context).languageCode == locale.languageCode;
    return ListTile(
      title: Text(
        label,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      trailing: isSelected ? const Icon(Icons.check, color: Colors.blue) : null,
      onTap: () {
        widget.onLocaleChanged(locale);
        Navigator.pop(context);
      },
    );
  }

  Widget _buildSettingsSection(bool isDark) {
    final adminService = AdminModeService();
    final bool isUserAdmin = adminService.isUserAdmin;
    final user = FirebaseAuth.instance.currentUser;
    final bool isGuest = user == null || user.isAnonymous;

    return Column(
      children: [
        if (!isGuest)
          _buildSettingTile(
            Icons.person_outline_rounded,
            AppLocalizations.of(context)!.editProfile,
            isDark: isDark,
            onTap: _navigateToEditProfile,
          ),
        _buildSettingTile(
          Icons.dark_mode,
          "Dark Mode",
          trailing: Switch(
            value: isDark,
            onChanged: (v) {
              widget.onThemeChanged(v);
              setState(() {});
            },
            activeThumbColor: Colors.blue,
          ),
          isDark: isDark,
        ),
        _buildSettingTile(
          Icons.bug_report_outlined,
          AppLocalizations.of(context)!.testMode,
          trailing: Switch(
            value: widget.isTestMode,
            onChanged: (v) {
              widget.onTestModeChanged(v);
              setState(() {});
            },
            activeThumbColor: Colors.orange,
          ),
          isDark: isDark,
        ),
        _buildSettingTile(
          Icons.system_update_rounded,
          "Check for Updates",
          subtitle: "Check for new releases on GitHub",
          isDark: isDark,
          onTap: () => AppUpdateService.checkForUpdates(context, silent: false),
        ),
        if (isUserAdmin)
          _buildSettingTile(
            Icons.admin_panel_settings_rounded,
            "Admin Mode",
            subtitle: "Enable admin tools & management features",
            iconColor: Colors.red,
            trailing: Switch(
              value: adminService.isAdminModeEnabled,
              onChanged: (v) async {
                await adminService.setAdminMode(v);
                setState(() {});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          Icon(
                            v ? Icons.admin_panel_settings_rounded : Icons.person_outline_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              v
                                  ? "Admin Mode ON. All admin features unlocked."
                                  : "Admin Mode OFF. Viewing app as regular user.",
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: v ? const Color(0xFF1E8E3E) : Colors.grey[800],
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              activeThumbColor: Colors.red,
            ),
            isDark: isDark,
          ),
      ],
    );
  }

  Widget _buildSupportSection(bool isDark) {
    return Column(
      children: [
        _buildSettingTile(
          Icons.feedback_outlined,
          AppLocalizations.of(context)!.submitFeedback,
          isDark: isDark,
          onTap: () => _navigateToFeedback('feedback'),
        ),
        _buildSettingTile(
          Icons.bug_report_rounded,
          AppLocalizations.of(context)!.reportBug,
          isDark: isDark,
          onTap: () => _navigateToFeedback('bug'),
        ),
      ],
    );
  }

  Widget _buildSettingTile(
    IconData icon,
    String title, {
    Widget? trailing,
    required bool isDark,
    VoidCallback? onTap,
    String? subtitle,
    Color? iconColor,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: iconColor ?? (isDark ? Colors.white70 : Colors.black87)),
      title: Text(
        title,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : Colors.grey[600],
              ),
            )
          : null,
      trailing:
          trailing ??
          (onTap != null
              ? Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: isDark ? Colors.white38 : Colors.black38,
                )
              : null),
    );
  }

  Widget _buildLogoutButton(bool isDark, bool isGuest) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isGuest ? _handleExitGuestMode : () async {
          await FirebaseAuth.instance.signOut();
          await SharedPrefsUtil.clearUserData();
          
          if (mounted) {
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(
                builder: (_) => AuthCheck(
                  cameras: widget.cameras,
                  onThemeChanged: widget.onThemeChanged,
                  onLocaleChanged: widget.onLocaleChanged,
                ),
              ),
              (route) => false,
            );
          }
        },
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          side: BorderSide(color: isGuest ? Colors.grey : Colors.red),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          isGuest ? AppLocalizations.of(context)!.exitGuestMode : AppLocalizations.of(context)!.logout,
          style: TextStyle(color: isGuest ? Colors.grey : Colors.red, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _handleExitGuestMode() async {
    await SharedPrefsUtil.clearUserData();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => AuthCheck(
            cameras: widget.cameras,
            onThemeChanged: widget.onThemeChanged,
            onLocaleChanged: widget.onLocaleChanged,
          ),
        ),
        (route) => false,
      );
    }
  }
}
