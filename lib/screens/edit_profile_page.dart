import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:emers2/l10n/app_localizations.dart';
import '../services/firestore_service.dart';
import '../utils/shared_prefs_util.dart';

class EditProfilePage extends StatefulWidget {
  final String name;
  final String? username;
  final String? photoUrl;
  final Map<String, dynamic> medInfo;

  const EditProfilePage({
    super.key,
    required this.name,
    this.username,
    this.photoUrl,
    required this.medInfo,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _usernameController;
  late TextEditingController _dobController;
  late TextEditingController _weightController;
  late TextEditingController _heightController;
  late TextEditingController _conditionsController;
  late TextEditingController _medsController;

  String _selectedBlood = "O+";
  File? _newPhotoFile;
  String? _currentPhotoUrl;
  bool _isCheckingUsername = false;
  String? _usernameError;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;

  final List<String> _bloodTypes = ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _usernameController = TextEditingController(text: widget.username?.replaceAll('@', '') ?? '');
    _dobController = TextEditingController(text: widget.medInfo['DOB'] ?? '');
    _weightController = TextEditingController(text: widget.medInfo['Weight'] ?? '');
    _heightController = TextEditingController(text: widget.medInfo['Height'] ?? '');
    _conditionsController = TextEditingController(text: widget.medInfo['Conditions'] ?? '');
    _medsController = TextEditingController(text: widget.medInfo['Medications'] ?? '');

    _selectedBlood = widget.medInfo['Blood']?.toString().toUpperCase() ?? "O+";
    if (!_bloodTypes.contains(_selectedBlood)) {
      _selectedBlood = "O+";
    }
    _currentPhotoUrl = widget.photoUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _dobController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _conditionsController.dispose();
    _medsController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() {
        _newPhotoFile = File(picked.path);
      });

      // Upload immediately for quick visual feedback
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        setState(() => _isUploadingPhoto = true);
        final url = await FirestoreService().uploadProfilePhoto(_newPhotoFile!, user.uid);
        if (url != null) {
          await FirestoreService().updateProfilePhoto(user.uid, url);
          await SharedPrefsUtil.updateUserData({'user_photo': url});
          if (mounted) {
            setState(() {
              _currentPhotoUrl = url;
              _isUploadingPhoto = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Profile photo updated!"),
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 2),
              ),
            );
          }
        } else {
          setState(() => _isUploadingPhoto = false);
        }
      }
    } catch (e) {
      debugPrint("Photo pick/upload error: $e");
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _showPhotoOptions() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Change Profile Photo",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.photo_camera_rounded, color: Color(0xFF007AFF)),
                ),
                title: const Text("Take Photo with Camera", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF007AFF).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF007AFF)),
                ),
                title: const Text("Choose from Gallery", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickPhoto(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    DateTime initial = DateTime(1998, 1, 1);
    try {
      final parts = _dobController.text.trim().split('/');
      if (parts.length == 3) {
        initial = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
      }
    } catch (_) {}

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF007AFF),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final day = picked.day.toString().padLeft(2, '0');
      final month = picked.month.toString().padLeft(2, '0');
      final year = picked.year.toString();
      setState(() {
        _dobController.text = "$day/$month/$year";
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isSaving = true);

    try {
      String? finalUsername = widget.username;
      if (widget.username == null && _usernameController.text.trim().isNotEmpty) {
        final entered = "@${_usernameController.text.trim().toLowerCase()}";
        if (entered.length < 5) {
          setState(() {
            _usernameError = "Min 4 characters";
            _isSaving = false;
          });
          return;
        }

        setState(() => _isCheckingUsername = true);
        final available = await FirestoreService().isUsernameAvailable(entered);
        setState(() => _isCheckingUsername = false);

        if (!available) {
          setState(() {
            _usernameError = AppLocalizations.of(context)!.usernameTaken;
            _isSaving = false;
          });
          return;
        }

        finalUsername = entered;
        await FirestoreService().registerUsername(user.uid, finalUsername, user.email ?? "");
      }

      final profileData = {
        'name': _nameController.text.trim(),
        'dob': _dobController.text.trim(),
        'blood': _selectedBlood,
        'weight': double.tryParse(_weightController.text.trim()) ?? 0.0,
        'height': double.tryParse(_heightController.text.trim()) ?? 0.0,
        'conditions': _conditionsController.text.trim(),
        'medications': _medsController.text.trim(),
      };

      await FirestoreService().updateUserProfile(user.uid, profileData);

      await SharedPrefsUtil.updateUserData({
        'user_name': profileData['name'],
        'user_username': finalUsername,
        'med_dob': profileData['dob'],
        'med_blood': profileData['blood'],
        'med_weight': profileData['weight'].toString(),
        'med_height': profileData['height'].toString(),
        'med_conditions': profileData['conditions'],
        'med_medications': profileData['medications'],
      });

      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Profile changes saved successfully!"),
            backgroundColor: Color(0xFF007AFF),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint("Error saving profile: $e");
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error saving profile: $e"),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121214) : const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)!.editProfile,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
        foregroundColor: isDark ? Colors.white : const Color(0xFF1B1C20),
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF007AFF)))
                : Text(
                    AppLocalizations.of(context)!.save,
                    style: const TextStyle(
                      color: Color(0xFF007AFF),
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          children: [
            // Profile Avatar Header
            Center(
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: _showPhotoOptions,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFF007AFF), width: 2.5),
                      ),
                      child: CircleAvatar(
                        radius: 52,
                        backgroundColor: isDark ? const Color(0xFF2C2D35) : const Color(0xFFE8EEF5),
                        backgroundImage: _newPhotoFile != null
                            ? FileImage(_newPhotoFile!)
                            : (_currentPhotoUrl != null && _currentPhotoUrl!.isNotEmpty
                                ? NetworkImage(_currentPhotoUrl!) as ImageProvider
                                : null),
                        child: (_newPhotoFile == null && (_currentPhotoUrl == null || _currentPhotoUrl!.isEmpty))
                            ? Icon(Icons.person_rounded, size: 54, color: isDark ? Colors.white38 : Colors.black26)
                            : null,
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _showPhotoOptions,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF007AFF),
                          shape: BoxShape.circle,
                          border: Border.all(color: isDark ? const Color(0xFF121214) : Colors.white, width: 2.5),
                        ),
                        child: _isUploadingPhoto
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: _showPhotoOptions,
                icon: const Icon(Icons.edit_rounded, size: 15, color: Color(0xFF007AFF)),
                label: const Text("Change Photo", style: TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
            const SizedBox(height: 16),

            // Card 1: Personal Details
            _buildSectionHeader("PERSONAL DETAILS", Icons.person_outline_rounded, isDark),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F24) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 10, offset: const Offset(0, 3)),
                ],
              ),
              child: Column(
                children: [
                  _buildTextField(
                    controller: _nameController,
                    label: AppLocalizations.of(context)!.fullName,
                    icon: Icons.badge_outlined,
                    isDark: isDark,
                    validator: (v) => (v == null || v.trim().isEmpty) ? "Full name is required" : null,
                  ),
                  const SizedBox(height: 14),

                  // Username
                  if (widget.username == null) ...[
                    _buildTextField(
                      controller: _usernameController,
                      label: AppLocalizations.of(context)!.username,
                      icon: Icons.alternate_email_rounded,
                      prefixText: "@",
                      hint: "username",
                      isDark: isDark,
                      errorText: _usernameError,
                      onChanged: (_) {
                        if (_usernameError != null) setState(() => _usernameError = null);
                      },
                      suffix: _isCheckingUsername
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : null,
                    ),
                    const SizedBox(height: 14),
                  ] else ...[
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.alternate_email_rounded, color: Color(0xFF007AFF), size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Username", style: TextStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.grey[600])),
                              Text(widget.username!, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white10 : Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text("Locked", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Date of Birth
                  GestureDetector(
                    onTap: () => _selectDate(context),
                    child: AbsorbPointer(
                      child: _buildTextField(
                        controller: _dobController,
                        label: "${AppLocalizations.of(context)!.dateOfBirth} (DD/MM/YYYY)",
                        icon: Icons.calendar_today_rounded,
                        isDark: isDark,
                        hint: "DD/MM/YYYY",
                        suffix: const Icon(Icons.arrow_drop_down_rounded, color: Color(0xFF007AFF)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Card 2: Medical & Emergency Information
            _buildSectionHeader("EMERGENCY MEDICAL ID", Icons.medical_services_outlined, isDark),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F24) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05), blurRadius: 10, offset: const Offset(0, 3)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context)!.bloodGroup,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white70 : const Color(0xFF4A4D54),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _bloodTypes.map((type) {
                      final bool isSelected = _selectedBlood == type;
                      return ChoiceChip(
                        label: Text(type, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                        selected: isSelected,
                        selectedColor: const Color(0xFF007AFF),
                        backgroundColor: isDark ? const Color(0xFF282930) : const Color(0xFFF0F2F5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        onSelected: (val) {
                          if (val) setState(() => _selectedBlood = type);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Weight & Height
                  Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          controller: _weightController,
                          label: "${AppLocalizations.of(context)!.weight} (kg)",
                          icon: Icons.monitor_weight_outlined,
                          isDark: isDark,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildTextField(
                          controller: _heightController,
                          label: "${AppLocalizations.of(context)!.height} (cm)",
                          icon: Icons.height_rounded,
                          isDark: isDark,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  _buildTextField(
                    controller: _conditionsController,
                    label: AppLocalizations.of(context)!.medicalConditions,
                    icon: Icons.healing_outlined,
                    isDark: isDark,
                    maxLines: 2,
                    hint: "e.g. Asthma, Penicillin allergy, Diabetes",
                  ),
                  const SizedBox(height: 14),

                  _buildTextField(
                    controller: _medsController,
                    label: AppLocalizations.of(context)!.medications,
                    icon: Icons.medication_outlined,
                    isDark: isDark,
                    maxLines: 2,
                    hint: "e.g. Ventolin Inhaler, Insulin",
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Save Changes Button
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _saveProfile,
                icon: _isSaving
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Icon(Icons.check_circle_rounded, size: 20),
                label: Text(
                  _isSaving ? "Saving changes..." : "SAVE CHANGES",
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, bool isDark) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF007AFF)),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
            color: isDark ? Colors.white60 : Colors.grey[700],
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    String? prefixText,
    String? hint,
    String? errorText,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    Widget? suffix,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      validator: validator,
      style: TextStyle(
        fontSize: 14.5,
        color: isDark ? Colors.white : const Color(0xFF1B1C20),
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: isDark ? Colors.white60 : Colors.grey[600], fontSize: 13),
        hintText: hint,
        hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.grey[400], fontSize: 13),
        prefixText: prefixText,
        prefixStyle: const TextStyle(color: Color(0xFF007AFF), fontWeight: FontWeight.bold, fontSize: 15),
        prefixIcon: Icon(icon, color: const Color(0xFF007AFF), size: 20),
        suffixIcon: suffix,
        errorText: errorText,
        filled: true,
        fillColor: isDark ? const Color(0xFF282930) : const Color(0xFFF7F8FA),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF007AFF), width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
