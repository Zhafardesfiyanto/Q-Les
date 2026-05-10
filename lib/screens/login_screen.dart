// lib/screens/login_screen.dart (FINAL CODE CLEANED)

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/custom_text_field.dart';
import '../utils/app_constants.dart'; // <<<--- kPrimaryColor DIIMPOR DARI SINI
import '../services/api_service.dart';
import 'register_screen.dart';
import 'student_dashboard_screen.dart';
import 'teacher_dashboard_screen.dart';
import 'role_selection_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ================= LOGIKA FIREBASE (TETAP SAMA) =================
  Future<void> _onLoginPressed() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showError('Email dan Password harus diisi');
      return;
    }
    try {
      setState(() => _isLoading = true);
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      await _handleAfterLogin(credential.user!);
    } on FirebaseAuthException catch (e) {
      _showError(e.message ?? 'Login gagal');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _onGoogleLoginPressed() async {
    try {
      setState(() => _isLoading = true);
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        _showError('Login dibatalkan');
        return;
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      await _handleAfterLogin(userCredential.user!);
    } catch (e) {
      debugPrint('GOOGLE LOGIN ERROR: $e');
      _showError('Google login gagal');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleAfterLogin(User user) async {
    final userRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);
    final snapshot = await userRef.get();
    final String currentAuthEmail = user.email ?? '';

    if (!mounted) return;
    if (!snapshot.exists || snapshot.data()?['role'] == null) {
      final selectedRole = await Navigator.push<UserRole?>(
        context,
        MaterialPageRoute(
          builder: (_) => RoleSelectionScreen(email: currentAuthEmail),
        ),
      );
      if (selectedRole == null) {
        await FirebaseAuth.instance.signOut();
        await GoogleSignIn().signOut();
        return;
      }
      await userRef.set({
        'name': user.displayName ?? '',
        'email': currentAuthEmail,
        'role': selectedRole.name,
        'created_at': FieldValue.serverTimestamp(),
      });
    } else {
      final String? firestoreEmail = snapshot.data()!['email'];
      if (firestoreEmail != currentAuthEmail) {
        await userRef.update({'email': currentAuthEmail});
      }
    }

    // ─── Sambungkan ke Laravel Backend (background) ───────────────
    // Jalan di background — login tidak tertunda walau server lambat

    // 🔑 DEBUG: Print token untuk testing Postman (hapus setelah selesai test)
    final idToken = await user.getIdToken();
    debugPrint('==================================================');
    debugPrint('🔑 FIREBASE ID TOKEN (copy ke Postman):');
    debugPrint(idToken ?? 'null');
    debugPrint('==================================================');

    ApiService.loginWithFirebase().catchError((e) {
      debugPrint('[Login] Laravel background sync gagal: $e');
    });
    // ──────────────────────────────────────────────────────────────

    if (!mounted) return;
    await _navigateByRole(user.uid);
  }

  Future<void> _navigateByRole(String uid) async {
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    final role = userDoc.data()?['role'];
    if (!mounted) return;

    if (role == UserRole.teacher.name) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const TeacherDashboardScreen()),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const StudentDashboardScreen()),
      );
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: Colors.red, content: Text(message)),
    );
  }

  void _onRegisterPressed() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
  }

  // ================= UI (DESAIN TERBARU) =================
  @override
  Widget build(BuildContext context) {
    // KPRIMARYCOLOR DIAMBIL LANGSUNG DARI IMPORT, TIDAK ADA DEKLARASI DI SINI

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                Image.asset('assets/images/q_logo.png', height: 90),
                const SizedBox(height: 12),
                const Text(
                  'Q-Les',
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Learn and teach together',
                  style: TextStyle(color: Colors.grey[600]),
                ),
                const SizedBox(height: 40),

                // --- INPUT EMAIL ---
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Email',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _emailController,
                  hintText: 'Enter your email',
                ),
                const SizedBox(height: 20),

                // --- INPUT PASSWORD ---
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Password',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 8),
                CustomTextField(
                  controller: _passwordController,
                  hintText: 'Enter your password',
                  obscureText: true,
                ),
                const SizedBox(height: 26),

                // --- TOMBOL GOOGLE ---
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _onGoogleLoginPressed,
                    icon: Image.asset(
                      'assets/images/google_logo.png',
                      height: 20,
                    ),
                    label: const Text(
                      'Google',
                      style: TextStyle(color: Colors.black54),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.grey.shade300, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // --- TOMBOL LOGIN ---
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _isLoading ? null : _onLoginPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: _isLoading
                        ? const SizedBox(width: 0)
                        : const Icon(
                            Icons.watch_later_outlined,
                            color: Colors.white,
                            size: 20,
                          ),
                    label: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Login',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 22),

                // --- LINK REGISTER ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Don't have an account? ",
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    GestureDetector(
                      onTap: _onRegisterPressed,
                      child: const Text(
                        'Register',
                        style: TextStyle(
                          color: kPrimaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
