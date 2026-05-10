import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../utils/app_constants.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'customer_service_screen.dart';
import 'rating_screen.dart';

class SettingsScreen extends StatefulWidget {
  final UserRole userRole;
  final String userName;
  final String userEmail;

  const SettingsScreen({
    super.key,
    required this.userRole,
    required this.userName,
    required this.userEmail,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late String _currentName;

  @override
  void initState() {
    super.initState();
    _currentName = widget.userName;
  }

  // ================= LOGOUT =================
  Future<void> _handleLogout(BuildContext context) async {
    try {
      await AuthService.logout();

      if (!context.mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Logout gagal'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ================= EDIT PROFILE =================
  void _navigateToEditProfile(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(
          currentName: _currentName,
          currentEmail: widget.userEmail,
          currentRole: widget.userRole,
        ),
      ),
    );

    if (result == true) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && mounted) {
        setState(() {
          _currentName = user.displayName ?? _currentName;
        });
      }
    }
  }


  // ================= LOGOUT CONFIRM =================
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Yakin ingin keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _handleLogout(context);
            },
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // ================= UI HELPER =================
  Widget _cardTile({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Color? color,
    bool showTrailing = true,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: color ?? kPrimaryColor),
        title: Text(
          title,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: subtitle != null ? Text(subtitle) : null,
        trailing: showTrailing
            ? const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey)
            : null,
        onTap: onTap,
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          fontSize: 14,
        ),
      ),
    );
  }

  // ================= UI =================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),

            // ===== PROFILE =====
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: kPrimaryColor.withValues(alpha: 0.15),
                  child: Icon(
                    widget.userRole == UserRole.teacher
                        ? Icons.school
                        : Icons.person,
                    color: kPrimaryColor,
                  ),
                ),
                title: Text(
                  _currentName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.userEmail),
                    const SizedBox(height: 4),
                    Text(
                      widget.userRole == UserRole.teacher ? 'Teacher' : 'Student',
                      style: TextStyle(
                        color: widget.userRole == UserRole.teacher
                            ? Colors.deepPurple
                            : Colors.blue,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () => _navigateToEditProfile(context),
              ),
            ),

            const SizedBox(height: 16),

            // ===== ACCOUNT =====
            _sectionTitle('ACCOUNT'),
            _cardTile(
              icon: Icons.person_outline,
              title: 'Edit Profile',
              subtitle: 'Update your information',
              onTap: () => _navigateToEditProfile(context),
            ),

            const SizedBox(height: 16),

            // ===== ABOUT =====
            _sectionTitle('ABOUT'),
            _cardTile(
              icon: Icons.support_agent_outlined,
              title: 'Customer Service',
              subtitle: 'FAQ & live chat bantuan',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CustomerServiceScreen()),
              ),
            ),
            _cardTile(
              icon: Icons.star_outline_rounded,
              title: 'Beri Rating',
              subtitle: 'Nilai pengalaman kamu',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RatingScreen()),
              ),
            ),

            _cardTile(
              icon: Icons.info_outline,
              title: 'App Version',
              subtitle: '1.0.0',
              onTap: () {},
            ),

            const SizedBox(height: 16),

            // ===== ACTION =====
            _sectionTitle('ACTIONS'),
            _cardTile(
              icon: Icons.logout,
              title: 'Logout',
              color: Colors.red,
              onTap: () => _showLogoutDialog(context),
              showTrailing: false,
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
