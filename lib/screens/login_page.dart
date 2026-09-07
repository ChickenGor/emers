import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:camera/camera.dart';
import 'package:emers2/l10n/app_localizations.dart';
import 'package:emers2/services/firestore_service.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../utils/app_design.dart';
import 'auth_check.dart';

class LoginPage extends StatefulWidget {
  final List<CameraDescription> cameras;
  final Function(Locale) onLocaleChanged;
  const LoginPage({super.key, required this.cameras, required this.onLocaleChanged});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // ---------------------------------------------------------------------------
  // 1. STATE VARIABLES & CONTROLLERS
  // ---------------------------------------------------------------------------
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  
  bool _isLogin = true;
  bool _isLoading = false;

  // ---------------------------------------------------------------------------
  // 2. LIFECYCLE
  // ---------------------------------------------------------------------------
  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // 3. AUTHENTICATION LOGIC
  // ---------------------------------------------------------------------------
  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      final googleSignIn = GoogleSignIn.instance;
      await googleSignIn.signOut();
      final googleUser = await googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      final authz = await googleUser.authorizationClient.authorizationForScopes(['email']);
      final credential = GoogleAuthProvider.credential(
        accessToken: authz?.accessToken,
        idToken: googleAuth.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(credential);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Login Failed: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleEmailAction() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      if (_isLogin) {
        String loginEmail = _emailController.text.trim();
        if (!loginEmail.contains('@') || loginEmail.startsWith('@')) {
          final mappedEmail = await _firestoreService.getEmailFromUsername(loginEmail);
          if (mappedEmail == null) throw FirebaseAuthException(code: 'user-not-found', message: "Username not found");
          loginEmail = mappedEmail;
        }
        await FirebaseAuth.instance.signInWithEmailAndPassword(email: loginEmail, password: _passwordController.text.trim());
      } else {
        final username = _usernameController.text.trim();
        final email = _emailController.text.trim();
        final isAvailable = await _firestoreService.isUsernameAvailable(username);
        if (!isAvailable) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.usernameInUse), backgroundColor: Colors.red));
          setState(() => _isLoading = false);
          return;
        }
        final userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(email: email, password: _passwordController.text.trim());
        if (userCredential.user != null) await _firestoreService.registerUsername(userCredential.user!.uid, username, email);
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? "Authentication Failed"), backgroundColor: Colors.red));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally { if (mounted) setState(() => _isLoading = false); }
  }

  Future<void> _continueAsGuest() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isGuest', true);
    if (mounted) Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => AuthCheck(cameras: widget.cameras, onThemeChanged: (v) {}, onLocaleChanged: widget.onLocaleChanged)), (route) => false);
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
        child: _isLoading 
          ? Center(child: CircularProgressIndicator(color: isDark ? Colors.white : Colors.black))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildLogo(),
                      const SizedBox(height: 32),
                      _buildBrandText(isDark),
                      const SizedBox(height: 60),
                      _buildForm(isDark),
                      const SizedBox(height: 32),
                      _buildActionButtons(isDark),
                      _buildGuestOption(),
                    ],
                  ),
                ),
              ),
            ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. UI COMPONENT BUILDERS (PRIVATE)
  // ---------------------------------------------------------------------------
  Widget _buildLogo() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.neonLime, shape: BoxShape.circle, boxShadow: AppStyles.deepShadow),
      child: const Icon(Icons.shield_rounded, size: 60, color: Colors.black),
    );
  }

  Widget _buildBrandText(bool isDark) {
    return Column(
      children: [
        Text("EMERS", style: TextStyle(fontSize: 42, fontWeight: FontWeight.w900, letterSpacing: -2, color: isDark ? Colors.white : Colors.black)),
        Text("EMERGENCY RESPONSE SYSTEM", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 2, color: isDark ? Colors.white70 : Colors.black54)),
      ],
    );
  }

  Widget _buildForm(bool isDark) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (!_isLogin) ...[
            _buildTextField(controller: _usernameController, label: AppLocalizations.of(context)!.username, icon: Icons.alternate_email, hint: "@username", isDark: isDark, validator: (v) {
              if (v == null || v.isEmpty) return AppLocalizations.of(context)!.usernameRequired;
              if (!v.startsWith('@') || v.length < 4) return AppLocalizations.of(context)!.invalidUsername;
              return null;
            }),
            const SizedBox(height: 20),
          ],
          _buildTextField(controller: _emailController, label: _isLogin ? AppLocalizations.of(context)!.emailOrUsername : AppLocalizations.of(context)!.email, icon: _isLogin ? Icons.person_outline : Icons.email_outlined, isDark: isDark, type: _isLogin ? TextInputType.text : TextInputType.emailAddress, validator: (v) => v == null || v.isEmpty ? AppLocalizations.of(context)!.required : null),
          const SizedBox(height: 20),
          _buildTextField(controller: _passwordController, label: AppLocalizations.of(context)!.password, icon: Icons.lock_outline, isDark: isDark, isPassword: true, validator: (v) => v == null || v.length < 6 ? "6+ chars" : null),
        ],
      ),
    );
  }

  Widget _buildActionButtons(bool isDark) {
    return Column(
      children: [
        SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _handleEmailAction, style: ElevatedButton.styleFrom(backgroundColor: Colors.black, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 20), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0), child: Text(_isLogin ? AppLocalizations.of(context)!.login : AppLocalizations.of(context)!.signUp, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1)))),
        const SizedBox(height: 12),
        TextButton(onPressed: () => setState(() => _isLogin = !_isLogin), child: Text(_isLogin ? "Don't have an account? ${AppLocalizations.of(context)!.signUp}" : "Already have an account? ${AppLocalizations.of(context)!.login}", style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontWeight: FontWeight.bold))),
        const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: Row(children: [Expanded(child: Divider()), Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text("OR", style: TextStyle(color: Colors.grey, fontSize: 11, fontWeight: FontWeight.w900))), Expanded(child: Divider())])),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: _signInWithGoogle, icon: const Icon(Icons.login, size: 20), label: Text(AppLocalizations.of(context)!.continueWithGoogle, style: const TextStyle(fontWeight: FontWeight.w900)), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 20), foregroundColor: isDark ? Colors.white : Colors.black, side: BorderSide(color: isDark ? Colors.white24 : Colors.black12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))))),
      ],
    );
  }

  Widget _buildGuestOption() {
    if (kIsWeb) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: SizedBox(width: double.infinity, child: TextButton(onPressed: _continueAsGuest, style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16), foregroundColor: Colors.red), child: Text(AppLocalizations.of(context)!.emergencyGuest.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 12)))),
    );
  }

  Widget _buildTextField({required TextEditingController controller, required String label, required IconData icon, bool isPassword = false, bool isDark = false, String? hint, TextInputType? type, String? Function(String?)? validator}) {
    return TextFormField(
      controller: controller, obscureText: isPassword, keyboardType: type, validator: validator,
      style: const TextStyle(fontWeight: FontWeight.bold),
      decoration: InputDecoration(
        labelText: label, hintText: hint, filled: true,
        fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
        prefixIcon: Icon(icon, size: 20, color: isDark ? Colors.white70 : Colors.black54),
        labelStyle: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.bold),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppColors.neonLime, width: 2)),
        contentPadding: const EdgeInsets.all(20),
      ),
    );
  }
}
