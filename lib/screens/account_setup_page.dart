import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart' as firestore;
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:emers2/l10n/app_localizations.dart';
import 'package:emers2/services/firestore_service.dart';
import '../utils/phone_number_formatter.dart';
import '../utils/app_design.dart';
import '../widgets/circular_crop_page.dart';
import 'auth_check.dart';

class AccountSetupPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Function(bool) onThemeChanged;
  final Function(Locale) onLocaleChanged;

  const AccountSetupPage({
    super.key,
    required this.cameras,
    required this.onThemeChanged,
    required this.onLocaleChanged,
  });

  @override
  State<AccountSetupPage> createState() => _AccountSetupPageState();
}

class _AccountSetupPageState extends State<AccountSetupPage> {
  // ---------------------------------------------------------------------------
  // 1. STATE VARIABLES & CONTROLLERS
  // ---------------------------------------------------------------------------
  final _pageController = PageController();
  int _currentStep = 0;
  bool _isSaving = false;

  // Personal Info
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _hpController = TextEditingController();
  final _addressController = TextEditingController();
  final _postcodeController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();

  // Medical Info
  final _dobController = TextEditingController();
  final _dayController = TextEditingController();
  final _monthController = TextEditingController();
  final _yearController = TextEditingController();
  final _bloodController = TextEditingController();
  final _bloodType = TextEditingController();
  final _rhFactor = TextEditingController();
  final _rareBloodController = TextEditingController();
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _conditionsController = TextEditingController();
  final _medsController = TextEditingController();

  // Emergency Contact
  final _ecNameController = TextEditingController();
  final _ecHpController = TextEditingController();
  final _ecRelationController = TextEditingController();
  final _otherRelationController = TextEditingController();

  // Identity
  String? _selfiePath;
  final _firestoreService = FirestoreService();

  // ---------------------------------------------------------------------------
  // 2. LIFECYCLE METHODS
  // ---------------------------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _loadExistingData();
    _postcodeController.addListener(_onPostcodeChanged);
  }

  @override
  void dispose() {
    _postcodeController.removeListener(_onPostcodeChanged);
    _nameController.dispose();
    _usernameController.dispose();
    _hpController.dispose();
    _addressController.dispose();
    _postcodeController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _dobController.dispose();
    _bloodController.dispose();
    _rareBloodController.dispose();
    _conditionsController.dispose();
    _medsController.dispose();
    _ecNameController.dispose();
    _ecHpController.dispose();
    _ecRelationController.dispose();
    _otherRelationController.dispose();
    _dayController.dispose();
    _monthController.dispose();
    _yearController.dispose();
    _bloodType.dispose();
    _rhFactor.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // 3. LOGIC & DATA METHODS
  // ---------------------------------------------------------------------------
  void _onPostcodeChanged() {
    String postcode = _postcodeController.text.trim();
    if (postcode.length == 5) {
      _updateStateFromPostcode(postcode);
    }
  }

  void _updateStateFromPostcode(String postcode) {
    int? code = int.tryParse(postcode);
    if (code == null) return;
    String state = "";
    if (code >= 1000 && code <= 2999) {
      state = "Perlis";
    } else if (code >= 5000 && code <= 9999) state = "Kedah";
    else if (code >= 10000 && code <= 14999) state = "Pulau Pinang";
    else if (code >= 15000 && code <= 18999) state = "Kelantan";
    else if (code >= 20000 && code <= 24999) state = "Terengganu";
    else if (code >= 25000 && code <= 28999) state = "Pahang";
    else if (code >= 30000 && code <= 36999) state = "Perak";
    else if (code >= 39000 && code <= 39299) state = "Pahang";
    else if ((code >= 40000 && code <= 48999) || (code >= 63000 && code <= 67999) || (code >= 68000 && code <= 68199)) state = "Selangor";
    else if (code >= 49000 && code <= 49999) state = "Pahang";
    else if (code >= 50000 && code <= 60999) state = "Kuala Lumpur";
    else if (code >= 62000 && code <= 62999) state = "Putrajaya";
    else if (code >= 69000 && code <= 69999) state = "Pahang";
    else if (code >= 70000 && code <= 73999) state = "Negeri Sembilan";
    else if (code >= 75000 && code <= 78999) state = "Melaka";
    else if (code >= 79000 && code <= 86999) state = "Johor";
    else if (code >= 87000 && code <= 87999) state = "Labuan";
    else if (code >= 88000 && code <= 91999) state = "Sabah";
    else if (code >= 93000 && code <= 98999) state = "Sarawak";

    if (state.isNotEmpty) {
      setState(() => _stateController.text = state);
    }
  }

  Future<void> _loadExistingData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    _nameController.text = user.displayName ?? "";
    
    // Auto-fill from Google Account if available
    if (user.photoURL != null && _selfiePath == null) {
      _selfiePath = user.photoURL;
    }

    try {
      final doc = await firestore.FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          if (data['name'] != null) _nameController.text = data['name'];
          if (data['username'] != null) _usernameController.text = data['username'];
          if (data['hp'] != null) _hpController.text = data['hp'];
          if (data['address'] != null) {
            String addr = data['address'];
            List<String> parts = addr.split(',');
            if (parts.isNotEmpty) _addressController.text = parts[0].trim();
          }
          if (data['dob'] != null) {
            String dob = data['dob'];
            _dobController.text = dob;
            List<String> parts = dob.split('/');
            if (parts.length == 3) {
              _dayController.text = parts[0]; _monthController.text = parts[1]; _yearController.text = parts[2];
            }
          }
          if (data['blood'] != null) {
            String blood = data['blood'];
            _bloodController.text = blood;
            if (blood.startsWith('Rare')) {
              _bloodType.text = "Rare Type";
              _rareBloodController.text = blood.replaceAll("Rare Type:", "").trim();
            } else if (blood.isNotEmpty) {
              _bloodType.text = blood.substring(0, blood.length - 1);
              _rhFactor.text = blood.substring(blood.length - 1);
            }
          }
          if (data['weight'] != null) _weightController.text = data['weight'].toString();
          if (data['height'] != null) _heightController.text = data['height'].toString();
          if (data['conditions'] != null) _conditionsController.text = data['conditions'];
          if (data['medications'] != null) _medsController.text = data['medications'];
          if (data['ec_name'] != null) _ecNameController.text = data['ec_name'];
          if (data['ec_hp'] != null) _ecHpController.text = data['ec_hp'];
          if (data['ec_relation'] != null) {
            String rel = data['ec_relation'];
            if (["Family", "Friend", "Spouse", "Parent", "Sibling"].contains(rel)) {
              _ecRelationController.text = rel;
            } else { _ecRelationController.text = "Other"; _otherRelationController.text = rel; }
          }
          if (data['photoUrl'] != null) {
            _selfiePath = data['photoUrl'];
          } else if (data['selfie_path'] != null) {
            _selfiePath = data['selfie_path'];
          }
        });
      }
    } catch (e) { debugPrint("Error pre-filling data: $e"); }
  }

  Future<void> _pickSelfie() async {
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
                "Select Profile Photo",
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: Colors.blueAccent),
                title: const Text("Take Selfie (Camera)", style: TextStyle(fontWeight: FontWeight.w600)),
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
    final File? cropped = await Navigator.push<File>(
      context,
      MaterialPageRoute(
        builder: (_) => CircularCropPage(
          imageFile: File(image.path),
          title: "Crop Profile Photo",
        ),
      ),
    );

    if (cropped != null && mounted) {
      setState(() => _selfiePath = cropped.path);
    }
  }

  Future<void> _saveAccountData() async {
    setState(() => _isSaving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      String? finalPhotoUrl = _selfiePath;

      // OPTIMIZATION: Only upload to Firebase Storage if it's a local file path
      // If it starts with 'http', it's already a web URL (like Google Photo)
      if (_selfiePath != null && !_selfiePath!.startsWith('http')) {
        finalPhotoUrl = await _firestoreService.uploadProfilePhoto(File(_selfiePath!), user.uid);
      }

      final fullAddress = "${_addressController.text}, ${_postcodeController.text} ${_cityController.text}, ${_stateController.text}";
      final dob = "${_dayController.text.padLeft(2, '0')}/${_monthController.text.padLeft(2, '0')}/${_yearController.text}";
      String blood = _bloodType.text == "Rare Type" ? "Rare Type: ${_rareBloodController.text}" : "${_bloodType.text}${_rhFactor.text}";

      final userData = {
        'name': _nameController.text, 
        'username': _usernameController.text.trim(),
        'hp': _hpController.text, 
        'address': fullAddress, 
        'dob': dob, 
        'blood': blood,
        'weight': double.tryParse(_weightController.text) ?? 0.0, 
        'height': double.tryParse(_heightController.text) ?? 0.0,
        'conditions': _conditionsController.text, 
        'medications': _medsController.text, 
        'ec_name': _ecNameController.text,
        'ec_hp': _ecHpController.text, 
        'ec_relation': _ecRelationController.text == "Other" ? _otherRelationController.text : _ecRelationController.text,
        'selfie_path': finalPhotoUrl, 
        'photoUrl': finalPhotoUrl,
        'isRegistered': true, 
        'setupTimestamp': firestore.FieldValue.serverTimestamp(),
      };

      await firestore.FirebaseFirestore.instance.collection('users').doc(user.uid).set(userData, firestore.SetOptions(merge: true));

      if (finalPhotoUrl != null) {
        await user.updatePhotoURL(finalPhotoUrl);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_photo', finalPhotoUrl);
      }

      // Also register the username in the unique usernames collection
      final newUsername = _usernameController.text.trim();
      final userDoc = await firestore.FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final oldUsername = userDoc.data()?['username'];

      if (newUsername.isNotEmpty && newUsername != oldUsername) {
        await _firestoreService.registerUsername(user.uid, newUsername, user.email ?? "");
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_name', _nameController.text); await prefs.setBool('isRegistered', true);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => AuthCheck(cameras: widget.cameras, onThemeChanged: widget.onThemeChanged, onLocaleChanged: widget.onLocaleChanged)), (route) => false);
    } catch (e) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error saving data: $e"))); }
    finally { setState(() => _isSaving = false); }
  }

  // ---------------------------------------------------------------------------
  // 4. MAIN BUILD METHOD
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.backgroundDark : AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            _buildProgressBar(isDark),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _currentStep = i),
                children: [
                  _buildStep(AppLocalizations.of(context)!.personalDetails, [
                    _buildField(AppLocalizations.of(context)!.fullName, _nameController, Icons.person),
                    _buildField(AppLocalizations.of(context)!.username, _usernameController, Icons.alternate_email, hint: "@username"),
                    _buildPhoneField(AppLocalizations.of(context)!.phoneNumber, _hpController),
                    _buildField(AppLocalizations.of(context)!.streetAddress, _addressController, Icons.home, maxLines: 2),
                    Row(children: [
                      Expanded(child: _buildField(AppLocalizations.of(context)!.postcode, _postcodeController, Icons.location_on, type: TextInputType.number)),
                      const SizedBox(width: 16),
                      Expanded(child: _buildField(AppLocalizations.of(context)!.city, _cityController, Icons.location_city)),
                    ]),
                    _buildField(AppLocalizations.of(context)!.state, _stateController, Icons.map),
                  ]),
                  _buildStep(AppLocalizations.of(context)!.emergencyContact, [
                    _buildField(AppLocalizations.of(context)!.contactName, _ecNameController, Icons.person_add),
                    _buildPhoneField(AppLocalizations.of(context)!.phoneNumber, _ecHpController),
                    _buildRelationshipSelector(),
                  ]),
                  _buildStep(AppLocalizations.of(context)!.medicalId, [
                    _buildBirthdayInput(),
                    Row(children: [
                      Expanded(child: _buildField("Weight (kg)", _weightController, Icons.monitor_weight_outlined, type: TextInputType.number)),
                      const SizedBox(width: 16),
                      Expanded(child: _buildField("Height (cm)", _heightController, Icons.height_outlined, type: TextInputType.number)),
                    ]),
                    _buildBloodGroupSelector(),
                    _buildChipInput(AppLocalizations.of(context)!.medicalConditions, _conditionsController, ["None", "Heart Attack", "Asthma", "Diabetic"]),
                    _buildChipInput(AppLocalizations.of(context)!.medications, _medsController, ["None", "GTN", "Salbutamol", "Insulin"]),
                  ]),
                  _buildSelfieStep(),
                ],
              ),
            ),
            _buildNavigationButtons(isDark),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. UI COMPONENT BUILDERS (PRIVATE)
  // ---------------------------------------------------------------------------
  Widget _buildProgressBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      child: Row(
        children: List.generate(4, (index) => Expanded(
          child: Container(
            height: 6, margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: index <= _currentStep ? AppColors.neonLime : (isDark ? Colors.white10 : Colors.black12),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        )),
      ),
    );
  }

  Widget _buildNavigationButtons(bool isDark) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Row(
        children: [
          if (_currentStep > 0)
            Expanded(child: OutlinedButton(
              onPressed: () => _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), side: BorderSide(color: isDark ? Colors.white24 : Colors.black12)),
              child: Text(AppLocalizations.of(context)!.back, style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.bold)),
            )),
          if (_currentStep > 0) const SizedBox(width: 16),
          Expanded(flex: 2, child: ElevatedButton(
            onPressed: _isSaving ? null : () async {
              if (_validateCurrentStep()) {
                if (_currentStep == 0) {
                  setState(() => _isSaving = true);
                  final user = FirebaseAuth.instance.currentUser;
                  final newUsername = _usernameController.text.trim();
                  
                  // Only check availability if it's different from current
                  final doc = await firestore.FirebaseFirestore.instance.collection('users').doc(user?.uid).get();
                  final currentUsername = doc.data()?['username'];
                  
                  if (newUsername != currentUsername) {
                    final isAvailable = await _firestoreService.isUsernameAvailable(newUsername);
                    if (!isAvailable) {
                      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.usernameTaken), backgroundColor: Colors.red));
                      setState(() => _isSaving = false);
                      return;
                    }
                  }
                  setState(() => _isSaving = false);
                }

                if (_currentStep < 3) {
                  if (_currentStep == 2) {
                    if (mounted) FocusScope.of(context).unfocus();
                  }
                  _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                } else {
                  _saveAccountData();
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
            child: _isSaving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(_currentStep == 3 ? AppLocalizations.of(context)!.completeSetup : AppLocalizations.of(context)!.continueButton, style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1)),
          )),
        ],
      ),
    );
  }

  Widget _buildStep(String title, List<Widget> fields) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(), // Use clamping to ensure pressability
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.5)),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context)!.medicalInfoGuide, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 40),
          ...fields,
        ],
      ),
    );
  }

  Widget _buildField(String label, TextEditingController controller, IconData icon, {TextInputType? type, int maxLines = 1, String? hint, List<TextInputFormatter>? formatters, bool readOnly = false, VoidCallback? onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: TextField(
        controller: controller, keyboardType: type, maxLines: maxLines, readOnly: readOnly, onTap: onTap, inputFormatters: formatters,
        style: const TextStyle(fontWeight: FontWeight.bold),
        decoration: InputDecoration(
          labelText: label, hintText: hint, filled: true,
          fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          prefixIcon: Icon(icon, size: 20, color: isDark ? Colors.white70 : Colors.black54),
          labelStyle: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.bold),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: isDark ? BorderSide.none : const BorderSide(color: Colors.black12)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: AppColors.neonLime, width: 2)),
          contentPadding: const EdgeInsets.all(20),
        ),
      ),
    );
  }

  Widget _buildPhoneField(String label, TextEditingController controller) {
    return _buildField(label, controller, Icons.phone, type: TextInputType.phone, formatters: [FilteringTextInputFormatter.digitsOnly, PhoneNumberFormatter()]);
  }

  Widget _buildBirthdayInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context)!.dateOfBirth, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _buildSmallField("DD", _dayController, 2)),
          const SizedBox(width: 12),
          Expanded(child: _buildSmallField("MM", _monthController, 2)),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: _buildSmallField("YYYY", _yearController, 4)),
        ]),
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildSmallField(String label, TextEditingController controller, int maxLen) {
    return TextField(
      controller: controller, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(maxLen)],
      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: label, filled: true,
        fillColor: Theme.of(context).brightness == Brightness.dark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: Theme.of(context).brightness == Brightness.dark ? BorderSide.none : const BorderSide(color: Colors.black12)),
        floatingLabelAlignment: FloatingLabelAlignment.center,
      ),
      onChanged: (v) { if (v.length == maxLen) FocusScope.of(context).nextFocus(); },
    );
  }

  Widget _buildBloodGroupSelector() {
    final types = ["A", "B", "AB", "O", "Rare Type"];
    final rh = ["+", "-"];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context)!.bloodGroup, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 12, children: types.map((type) {
          final isSelected = _bloodType.text == type;
          return ChoiceChip(
            label: Text(type, style: const TextStyle(fontWeight: FontWeight.bold)),
            selected: isSelected, onSelected: (selected) => setState(() => _bloodType.text = type),
            selectedColor: AppColors.neonLime, checkmarkColor: Colors.black,
            labelStyle: TextStyle(color: isSelected ? Colors.black : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black)),
          );
        }).toList()),
        if (_bloodType.text != "Rare Type" && _bloodType.text.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(spacing: 12, children: rh.map((factor) {
            final isSelected = _rhFactor.text == factor;
            return ChoiceChip(
              label: Text(factor, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              selected: isSelected, onSelected: (selected) => setState(() => _rhFactor.text = factor),
              selectedColor: Colors.red, labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.red),
            );
          }).toList()),
        ],
        if (_bloodType.text == "Rare Type") ...[
          const SizedBox(height: 20),
          _buildField(AppLocalizations.of(context)!.specifyRareBlood, _rareBloodController, Icons.edit, hint: "e.g. Bombay blood group"),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildChipInput(String label, TextEditingController controller, List<String> options) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String currentText = controller.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: options.map((option) {
          final bool isSelected = option == "None" 
              ? currentText == "None" 
              : currentText.split(',').map((e) => e.trim()).contains(option);

          return ActionChip(
            label: Text(option, style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: () { setState(() {
              if (option == "None") {
                controller.text = "None";
              } else {
                if (controller.text == "None" || controller.text.isEmpty) {
                  controller.text = option;
                } else if (!controller.text.contains(option)) controller.text += ", $option";
              }
            }); },
            backgroundColor: isSelected ? AppColors.neonLime : (isDark ? Colors.white10 : Colors.white),
            labelStyle: TextStyle(color: isSelected ? Colors.black : (isDark ? Colors.white : Colors.black)),
            side: isSelected ? BorderSide.none : BorderSide(color: isDark ? Colors.white10 : Colors.black12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          );
        }).toList()),
        const SizedBox(height: 12),
        _buildField(label, controller, Icons.edit_note, maxLines: 2),
      ],
    );
  }

  Widget _buildRelationshipSelector() {
    final options = ["Family", "Friend", "Spouse", "Parent", "Sibling", "Other"];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppLocalizations.of(context)!.relationship, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 16),
        Wrap(spacing: 12, runSpacing: 12, children: options.map((option) {
          final isSelected = _ecRelationController.text == option;
          return ChoiceChip(
            label: Text(option, style: const TextStyle(fontWeight: FontWeight.bold)),
            selected: isSelected, onSelected: (selected) => setState(() => _ecRelationController.text = option),
            selectedColor: AppColors.neonLime, checkmarkColor: Colors.black,
            labelStyle: TextStyle(color: isSelected ? Colors.black : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black)),
          );
        }).toList()),
        if (_ecRelationController.text == "Other") ...[
          const SizedBox(height: 20),
          _buildField("Specify Relationship", _otherRelationController, Icons.edit, hint: "e.g. Neighbor"),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildSelfieStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppLocalizations.of(context)!.identityVerification, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.5)),
          const SizedBox(height: 12),
          Text(AppLocalizations.of(context)!.selfieGuide, style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 60),
          Center(child: GestureDetector(
            onTap: _pickSelfie,
            child: Container(
              width: 240, height: 240,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.03), shape: BoxShape.circle, border: Border.all(color: Colors.black12, width: 3)),
              child: _selfiePath != null 
                  ? ClipOval(child: _selfiePath!.startsWith('http') 
                      ? Image.network(_selfiePath!, fit: BoxFit.cover) 
                      : Image.file(File(_selfiePath!), fit: BoxFit.cover))
                  : Column(mainAxisAlignment: MainAxisAlignment.center, children: [const Icon(Icons.camera_alt_rounded, size: 50, color: Colors.black26), const SizedBox(height: 12), Text(AppLocalizations.of(context)!.takeSelfie, style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w900))]),
            ),
          )),
        ],
      ),
    );
  }

  bool _validateCurrentStep() {
    if (_currentStep == 0) {
      final username = _usernameController.text.trim();
      if (username.isEmpty || !username.startsWith('@') || username.length < 4) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.invalidUsername)));
        return false;
      }
      return _nameController.text.isNotEmpty && _hpController.text.isNotEmpty && _addressController.text.isNotEmpty;
    } else if (_currentStep == 1) {
      return _ecNameController.text.isNotEmpty && _ecHpController.text.isNotEmpty;
    } else if (_currentStep == 2) {
      return _bloodType.text.isNotEmpty && _weightController.text.isNotEmpty && _heightController.text.isNotEmpty;
    } else if (_currentStep == 3) {
      return _selfiePath != null;
    }
    return true;
  }
}
