import 'package:flutter/material.dart';
import '../utils/app_constants.dart'; // ✅ SUMBER UserRole
import '../widgets/role_selection_buttons.dart';

// lib/screens/role_selection_screen.dart

class RoleSelectionScreen extends StatefulWidget {
  final String email;

  const RoleSelectionScreen({super.key, required this.email});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  UserRole _selectedRole = UserRole.student;
  bool _submitting = false;

  void _onConfirmRole() {
    setState(() => _submitting = true);

    Future.delayed(const Duration(milliseconds: 500), () {
      if (!mounted) return;

      // ✅ KIRIM ROLE KEMBALI KE LOGIN
      Navigator.pop(context, _selectedRole);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Select Your Role',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.person_pin_circle_outlined,
                  size: 80, color: kPrimaryColor),
              const SizedBox(height: 24),

              const Text(
                'Anda Pengguna Baru!',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              Text(
                'Pilih peran Anda untuk melanjutkan.\nEmail: ${widget.email}',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 40),

              // ✅ ROLE BUTTONS
              RoleSelectionButtons(
                selectedRole: _selectedRole,
                onRoleChanged: (role) {
                  setState(() => _selectedRole = role);
                },
              ),

              const SizedBox(height: 40),

              // ✅ CONFIRM
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _onConfirmRole,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _submitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Lanjutkan',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                ),
              ),

              const SizedBox(height: 16),

              // ✅ CANCEL
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => Navigator.pop(context, null),
                child: Text(
                  'Batal & Keluar',
                  style: TextStyle(
                      color: Colors.red[400], fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
