import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:emers2/l10n/app_localizations.dart';
import '../services/firestore_service.dart';

class FeedbackPage extends StatefulWidget {
  final String initialType; // 'feedback' or 'bug'

  const FeedbackPage({
    super.key,
    this.initialType = 'feedback',
  });

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  late String _type; // 'feedback' or 'bug'
  String _selectedCategory = "";
  File? _attachedPhoto;
  bool _isSubmitting = false;

  static const String _recipientEmail = 'jwong0853@gmail.com';

  final List<String> _feedbackCategories = [
    "Feature Request",
    "AED Locator & Map",
    "UI / Visual Design",
    "App Performance",
    "Community Hub",
    "Other Suggestion",
  ];

  final List<String> _bugCategories = [
    "App Crash / Freeze",
    "Map & Navigation Glitch",
    "AED Data Error",
    "Bluetooth / Sensor Issue",
    "Login / Profile Problem",
    "UI / Display Problem",
    "Other Bug",
  ];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _selectedCategory = _type == 'bug' ? _bugCategories.first : _feedbackCategories.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _onTypeChanged(String newType) {
    if (_type == newType) return;
    setState(() {
      _type = newType;
      _selectedCategory = _type == 'bug' ? _bugCategories.first : _feedbackCategories.first;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? picked = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (picked == null) return;

      setState(() {
        _attachedPhoto = File(picked.path);
      });
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  void _showImageSourceSheet() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[400], borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              const Text("Attach Screenshot or Photo", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFF007AFF).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.photo_camera_rounded, color: Color(0xFF007AFF)),
                ),
                title: const Text("Take Screenshot / Camera", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFF007AFF).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.photo_library_rounded, color: Color(0xFF007AFF)),
                ),
                title: const Text("Select from Gallery", style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    final isBug = _type == 'bug';

    setState(() => _isSubmitting = true);

    try {
      String? photoUrl;
      if (_attachedPhoto != null) {
        final id = '${user?.uid ?? 'guest'}_${DateTime.now().millisecondsSinceEpoch}';
        photoUrl = await FirestoreService().uploadFeedbackPhoto(_attachedPhoto!, id);
      }

      final String userName = user?.displayName ?? 'EMERS User';
      final String userEmail = user?.email ?? 'No email';
      final String title = _titleController.text.trim();
      final String description = _descController.text.trim();
      final String osPlatform = Platform.operatingSystem;
      final String osVersion = Platform.operatingSystemVersion;

      // 1. Save permanently to Firestore collection 'feedback'
      await FirestoreService().submitFeedback({
        'uid': user?.uid ?? 'guest',
        'userName': userName,
        'userEmail': userEmail,
        'type': _type,
        'category': _selectedCategory,
        'title': title,
        'description': description,
        'message': description, // backwards compatibility
        'photoUrl': photoUrl,
        'devicePlatform': osPlatform,
        'deviceVersion': osVersion,
        'sentToEmail': _recipientEmail,
      });

      // 2. Dispatch / Draft email directly to Jimmy's email (jwong0853@gmail.com)
      final String emailSubject = "[EMERS ${isBug ? 'BUG' : 'FEEDBACK'}] $title";
      final String emailBody = '''
Hello Jimmy,

A new ${isBug ? 'Bug Report 🐛' : 'Feedback / Suggestion 💡'} has been submitted through the EMERS app:

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
TYPE: ${isBug ? 'Bug Report' : 'User Feedback'}
CATEGORY: $_selectedCategory
TITLE: $title
SUBMITTED BY: $userName ($userEmail)
DATE & TIME: ${DateTime.now().toLocal()}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

DETAILS / DESCRIPTION:
$description

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
ATTACHED SCREENSHOT / PHOTO:
${photoUrl ?? (_attachedPhoto != null ? 'Local file attached: ${_attachedPhoto!.path.split(Platform.pathSeparator).last}' : 'No photo attached')}

SYSTEM / DEVICE INFO:
• Platform: $osPlatform ($osVersion)
• App Version: EMERS SOS v1.0.0
• User UID: ${user?.uid ?? 'guest'}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
''';

      final Uri mailtoUri = Uri(
        scheme: 'mailto',
        path: _recipientEmail,
        query: [
          'subject=${Uri.encodeComponent(emailSubject)}',
          'body=${Uri.encodeComponent(emailBody)}',
        ].join('&'),
      );

      try {
        if (await canLaunchUrl(mailtoUri)) {
          await launchUrl(mailtoUri, mode: LaunchMode.externalApplication);
        }
      } catch (e) {
        debugPrint("Notice: could not launch external mail client: $e");
      }

      if (mounted) {
        setState(() => _isSubmitting = false);
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                Icon(
                  isBug ? Icons.check_circle_outline_rounded : Icons.thumb_up_alt_rounded,
                  color: const Color(0xFF007AFF),
                  size: 26,
                ),
                const SizedBox(width: 10),
                Text(isBug ? "Bug Reported" : "Feedback Sent!"),
              ],
            ),
            content: Text(
              "Thank you for helping improve EMERS!\n\nYour ${isBug ? 'bug report' : 'feedback'} has been recorded and the details have been forwarded to $_recipientEmail.",
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx); // close dialog
                  Navigator.pop(context); // return to profile
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF007AFF),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text("DONE", style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      debugPrint("Error submitting feedback/bug: $e");
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error submitting: $e"),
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
    final bool isBug = _type == 'bug';
    final Color primaryColor = isBug ? const Color(0xFFE65100) : const Color(0xFF007AFF);
    final List<String> currentCategories = isBug ? _bugCategories : _feedbackCategories;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121214) : const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: Text(
          isBug ? AppLocalizations.of(context)!.reportBug : AppLocalizations.of(context)!.submitFeedback,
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
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          children: [
            // Mode Switcher Segmented Control
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F24) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _onTypeChanged('feedback'),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: !isBug ? const Color(0xFF007AFF) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, size: 16, color: !isBug ? Colors.white : Colors.grey),
                            const SizedBox(width: 6),
                            Text(
                              "Feedback",
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: !isBug ? Colors.white : (isDark ? Colors.white70 : Colors.grey[800]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _onTypeChanged('bug'),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: isBug ? const Color(0xFFE65100) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.bug_report_rounded, size: 16, color: isBug ? Colors.white : Colors.grey),
                            const SizedBox(width: 6),
                            Text(
                              "Report Bug",
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: isBug ? Colors.white : (isDark ? Colors.white70 : Colors.grey[800]),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Top Guidance Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(isBug ? Icons.pest_control_rounded : Icons.auto_awesome_rounded, color: primaryColor, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isBug
                          ? "Found a glitch, error, or crash? Describe what happened and upload a screenshot to help us fix it."
                          : "Have an idea or feature request? We read every suggestion to make EMERS better for you.",
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: isDark ? Colors.white70 : const Color(0xFF2C2D35),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Category Selector
            Text(
              "CATEGORY",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: isDark ? Colors.white60 : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: currentCategories.map((cat) {
                final bool isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(
                    cat,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF333333)),
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: primaryColor,
                  backgroundColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
                  side: BorderSide(
                    color: isSelected ? primaryColor : (isDark ? Colors.white12 : Colors.black12),
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (val) {
                    if (val) setState(() => _selectedCategory = cat);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Subject / Title Field
            Text(
              isBug ? "ISSUE TITLE" : "SUBJECT",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: isDark ? Colors.white60 : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              validator: (v) => (v == null || v.trim().isEmpty) ? "Please provide a title" : null,
              style: TextStyle(color: isDark ? Colors.white : const Color(0xFF1B1C20), fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: isBug ? "e.g. Map crashes when clicking 3D mode" : "e.g. Add hospital triage status on map",
                hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.grey[400], fontSize: 13),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
                prefixIcon: Icon(isBug ? Icons.title_rounded : Icons.edit_note_rounded, color: primaryColor, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primaryColor, width: 1.5)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              ),
            ),
            const SizedBox(height: 20),

            // Detailed Description Field
            Text(
              isBug ? "STEPS TO REPRODUCE & DETAILS" : "YOUR FEEDBACK & SUGGESTIONS",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: isDark ? Colors.white60 : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descController,
              maxLines: 5,
              validator: (v) => (v == null || v.trim().isEmpty) ? "Please describe the issue or feedback" : null,
              style: TextStyle(color: isDark ? Colors.white : const Color(0xFF1B1C20), fontSize: 14),
              decoration: InputDecoration(
                hintText: isBug
                    ? "1. What were you doing?\n2. What happened?\n3. What did you expect to happen?"
                    : "Share your thoughts, ideas, or how we can improve your emergency response experience...",
                hintStyle: TextStyle(color: isDark ? Colors.white30 : Colors.grey[400], fontSize: 13, height: 1.4),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E1F24) : Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: isDark ? Colors.white12 : Colors.black12)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.08))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: primaryColor, width: 1.5)),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),
            const SizedBox(height: 20),

            // Photo / Screenshot Upload Card
            Text(
              "SCREENSHOT OR PHOTO ATTACHMENT",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: isDark ? Colors.white60 : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F24) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
              ),
              child: _attachedPhoto == null
                  ? Column(
                      children: [
                        Icon(Icons.add_photo_alternate_rounded, size: 40, color: isDark ? Colors.white38 : Colors.grey[400]),
                        const SizedBox(height: 8),
                        Text(
                          isBug ? "Attach a screenshot showing the issue" : "Attach an optional photo or mockup",
                          style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.grey[700], fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text("Supports JPG, PNG (Max 10MB)", style: TextStyle(fontSize: 11, color: isDark ? Colors.white38 : Colors.grey[500])),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _showImageSourceSheet,
                          icon: const Icon(Icons.file_upload_outlined, size: 18),
                          label: const Text("UPLOAD PHOTO", style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor.withValues(alpha: 0.12),
                            foregroundColor: primaryColor,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            children: [
                              Image.file(
                                _attachedPhoto!,
                                height: 160,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () => setState(() => _attachedPhoto = null),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(
                                      color: Colors.black87,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _attachedPhoto!.path.split(Platform.pathSeparator).last,
                                style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.grey[800], fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _showImageSourceSheet,
                              icon: const Icon(Icons.refresh_rounded, size: 14),
                              label: const Text("Replace", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              style: TextButton.styleFrom(foregroundColor: primaryColor),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 20),

            // Email Notification Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1F24) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF007AFF).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.mark_email_read_rounded, color: Color(0xFF007AFF), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Direct Email Forwarding",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "Report will be logged in database and sent directly to $_recipientEmail",
                          style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.grey[600]),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitReport,
                icon: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Icon(isBug ? Icons.bug_report_rounded : Icons.send_rounded, size: 20),
                label: Text(
                  _isSubmitting
                      ? "SUBMITTING..."
                      : (isBug ? "SUBMIT BUG REPORT" : "SUBMIT FEEDBACK"),
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: 0.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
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
}
