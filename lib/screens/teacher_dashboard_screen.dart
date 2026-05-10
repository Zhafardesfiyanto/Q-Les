// lib/screens/teacher_dashboard_screen.dart

import 'settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/custom_text_field.dart';
import 'edit_profile_screen.dart';
import 'class_detail_screen.dart';
import '../utils/app_constants.dart';
import '../data/class_manager.dart';
import '../services/class_service.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final TextEditingController _classNameController = TextEditingController();
  bool _isCreateClassVisible = false;

  // STATE VARIABLES UNTUK DATA LIVE
  String _currentName = 'Loading...';
  String _currentEmail = '';
  UserRole _currentRole = UserRole.teacher;
  String? _currentPhotoUrl;
  bool _isProfileLoading = true; // Status loading data profil

  bool _isCreatingClass = false;

  // Daftar kelas yang dibuat guru (diambil dari Firestore)
  List<ClassData> _createdClasses = [];

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  @override
  void dispose() {
    _classNameController.dispose();
    super.dispose();
  }

  Future<void> _loadTeacherData() async {
    await _fetchUserData();
    await _fetchTeacherClasses();
  }

  Future<void> _fetchTeacherClasses() async {
    try {
      final classes = await ClassService.fetchTeacherClasses();
      if (mounted) {
        setState(() {
          _createdClasses = classes;
        });
      }
    } catch (e) {
      // Gagal fetch — tampilkan list kosong
    }
  }

  // ================= FUNGSI PENGAMBIL DATA FIREBASE =================
  Future<void> _fetchUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isProfileLoading = false);
      return;
    }

    final userRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);
    final snapshot = await userRef.get();
    final String emailDariAuth = user.email ?? 'Email Not Found';

    if (mounted) {
      setState(() {
        if (snapshot.exists) {
          final data = snapshot.data()!;
          UserRole role = UserRole.values.firstWhere(
            (e) => e.toString().split('.').last == data['role'],
            orElse: () => UserRole.teacher,
          );
          _currentName = data['name'] ?? user.displayName ?? 'Teacher';
          _currentRole = role;
          _currentPhotoUrl = data['photoUrl'] ?? user.photoURL;
        } else {
          _currentName = user.displayName ?? 'Teacher';
          _currentRole = UserRole.teacher;
          _currentPhotoUrl = user.photoURL;
        }
        _currentEmail = emailDariAuth;
        _isProfileLoading = false;
      });
    }
  }
  // =======================================================================

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error Membuat Kelas'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _navigateToClassDetail(ClassData classItem) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ClassDetailScreen(
          classCode: classItem.code,
          className: classItem.name,
          userRole: _currentRole,
          userName: _currentName,
          userId: FirebaseAuth.instance.currentUser?.uid ?? _currentName,
        ),
      ),
    ).then((_) => setState(() {})); // Muat ulang saat kembali
  }

  void _onCreateClassSubmitted() async {
    final name = _classNameController.text.trim();

    if (name.isEmpty) {
      _showErrorDialog('Nama kelas tidak boleh kosong!');
      return;
    }

    if (_isCreatingClass) return;
    setState(() => _isCreatingClass = true);

    // Buat kode unik berdasarkan timestamp
    final newCode =
        'TCH${(DateTime.now().millisecondsSinceEpoch % 9000 + 1000)}';

    try {
      // Simpan ke Firestore supaya bisa diakses dari HP manapun
      await ClassService.createClass(name: name, code: newCode);

      final newClass = ClassData(
        name: name,
        code: newCode,
        teacherUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      );

      if (mounted) {
        setState(() {
          _createdClasses.add(newClass);
          _isCreateClassVisible = false;
          _classNameController.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kelas "$name" berhasil dibuat! Kode: $newCode'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) _showErrorDialog('Gagal membuat kelas: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isCreatingClass = false);
    }
  }

  // --- FUNGSI HAPUS KELAS ---
  void _deleteClass(ClassData classItem) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Hapus Kelas'),
        content: Text(
          'Apakah Anda yakin ingin menghapus kelas "${classItem.name}" (Kode: ${classItem.code})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                // Hapus dari Firestore supaya konsisten di semua HP
                await ClassService.deleteClass(classItem.code);
                if (mounted) {
                  setState(() {
                    _createdClasses.removeWhere((c) => c.code == classItem.code);
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kelas berhasil dihapus!'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal hapus: $e')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _toggleCreateClassInput() {
    setState(() {
      _isCreateClassVisible = !_isCreateClassVisible;
      if (!_isCreateClassVisible) {
        _classNameController.clear();
      }
    });
  }

  void _navigateToEditProfile() async {
    if (_isProfileLoading) return;

    setState(() => _isProfileLoading = true);
    await _fetchUserData();
    
    if (mounted) {
      setState(() => _isProfileLoading = false);
    }

    if (!mounted) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfileScreen(
          currentName: _currentName,
          currentEmail: _currentEmail,
          currentRole: _currentRole,
          currentPhotoUrl: _currentPhotoUrl,
        ),
      ),
    );

    if (result == true) {
      setState(() => _isProfileLoading = true);
      await _fetchUserData();
      if (mounted) {
        setState(() => _isProfileLoading = false);
      }
    }
  }

  void _navigateToSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          userRole: _currentRole,
          userName: _currentName,
          userEmail: _currentEmail,
        ),
      ),
    );
    
    if (mounted) {
      setState(() => _isProfileLoading = true);
      await _fetchUserData();
      if (mounted) {
        setState(() => _isProfileLoading = false);
      }
    }
  }

  // Widget _buildClassCard yang diperbarui (FINAL FIX BOX SHADOW)
  Widget _buildClassCard(ClassData classItem) {
    final questionCount = ClassManager.getQuestionCountByCode(classItem.code);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              // FIX FINAL: Menggunakan Color.fromRGBO
              color: const Color.fromRGBO(0, 0, 0, 0.05),
              spreadRadius: 1,
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            // Konten Kiri (Ikon dan Detail)
            Expanded(
              child: GestureDetector(
                onTap: () => _navigateToClassDetail(classItem),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kLightPurple,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.group,
                        color: kPrimaryColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          classItem.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Code: ${classItem.code}',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '$questionCount assignments',
                          style: TextStyle(
                            color: kPrimaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Konten Kanan (Tombol Hapus)
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.red,
                size: 28,
              ),
              onPressed: () => _deleteClass(classItem),
              tooltip: 'Delete Class',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Tampilkan loading screen jika data profil belum dimuat
    if (_isProfileLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    Widget mainContent;
    if (_createdClasses.isEmpty) {
      mainContent = SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.class_outlined, size: 100, color: Colors.grey[300]),
              const SizedBox(height: 24),
              Text(
                'No classes created',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40.0),
                child: Text(
                  'Tap the (+) button to create your first class.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[500],
                  ),
                ),
              ),
              const SizedBox(height: 100),
            ],
          ),
        ),
      );
    } else {
      mainContent = SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildClassCard(_createdClasses[index]),
            childCount: _createdClasses.length,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],

      body: CustomScrollView(
        slivers: [
          // 1. App Bar
          SliverAppBar(
            backgroundColor: Colors.white,
            automaticallyImplyLeading: false,
            pinned: true,
            elevation: 0,
            toolbarHeight: 80,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, $_currentName',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Teacher Dashboard ($_currentEmail)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.person_outline,
                  color: Colors.black54,
                  size: 28,
                ),
                onPressed: _navigateToEditProfile,
              ),
              IconButton(
                icon: Icon(
                  Icons.settings_outlined, // IconData yang benar
                  color: Colors.grey[700],
                  size: 28,
                ),
                onPressed: _navigateToSettings,
              ),
              const SizedBox(width: 8),
            ],
          ),

          // 2. Header My Classes & Tombol +
          SliverPadding(
            padding: const EdgeInsets.only(left: 24, right: 24, top: 10),
            sliver: SliverToBoxAdapter(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'My Classes',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  GestureDetector(
                    onTap: _toggleCreateClassInput,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kPrimaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          _isCreateClassVisible ? Icons.close : Icons.add,
                          key: ValueKey<bool>(_isCreateClassVisible),
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Create Class Input (Tampil/Sembunyi)
          SliverToBoxAdapter(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              height: _isCreateClassVisible ? 80 : 0,
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 10.0,
              ),
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    Expanded(
                      child: CustomTextField(
                        controller: _classNameController,
                        hintText: 'Enter class name',
                        keyboardType: TextInputType.text,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _onCreateClassSubmitted,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kPrimaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: const Text(
                        'Create',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Konten Utama
          mainContent,
        ],
      ),
    );
  }
}
