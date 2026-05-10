// lib/widgets/role_selection_buttons.dart

import 'package:flutter/material.dart';
import '../utils/app_constants.dart'; // <-- TAMBAH INI

class RoleSelectionButtons extends StatelessWidget {
  const RoleSelectionButtons({
    super.key,
    required this.selectedRole,
    required this.onRoleChanged,
  });

  final UserRole selectedRole; // FIXED: UserRole ditemukan
  final ValueChanged<UserRole> onRoleChanged; // FIXED: UserRole ditemukan

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Tombol Student
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ElevatedButton(
              onPressed: () => onRoleChanged(UserRole.student), // FIXED: UserRole ditemukan
              style: ElevatedButton.styleFrom(
                backgroundColor: selectedRole == UserRole.student ? kPrimaryColor : Colors.white, // FIXED: kPrimaryColor ditemukan
                foregroundColor: selectedRole == UserRole.student ? Colors.white : kPrimaryColor, // FIXED: kPrimaryColor ditemukan
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: selectedRole == UserRole.student ? kPrimaryColor : Colors.grey.shade300, width: 1.5), // FIXED: kPrimaryColor ditemukan
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Student', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
        
        // Tombol Teacher
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: ElevatedButton(
              onPressed: () => onRoleChanged(UserRole.teacher), // FIXED: UserRole ditemukan
              style: ElevatedButton.styleFrom(
                backgroundColor: selectedRole == UserRole.teacher ? kPrimaryColor : Colors.white, // FIXED: kPrimaryColor ditemukan
                foregroundColor: selectedRole == UserRole.teacher ? Colors.white : kPrimaryColor, // FIXED: kPrimaryColor ditemukan
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: selectedRole == UserRole.teacher ? kPrimaryColor : Colors.grey.shade300, width: 1.5), // FIXED: kPrimaryColor ditemukan
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Teacher', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      ],
    );
  }
}