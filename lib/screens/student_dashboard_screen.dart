// lib/screens/student_dashboard_screen.dart

import 'settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../widgets/custom_text_field.dart';
import 'edit_profile_screen.dart';
import '../utils/app_constants.dart';
import 'class_detail_screen.dart';
import '../data/class_manager.dart';
import '../services/class_service.dart';

// Jika ClassManager.dart berisi definisi ClassData, Anda TIDAK perlu
// import file ClassData.dart secara terpisah.

// Ambil definisi ClassData secara eksplisit jika ClassManager.dart tidak dieksekusi dulu
// atau jika model tersebut terpisah. Karena ClassManager.dart Anda sudah memasukkan model:
// Ini sudah membawa ClassData

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final TextEditingController _classCodeController = TextEditingController();
  bool _isJoinClassVisible = false;

  // Variabel state untuk menampung data user yang diambil secara dinamis
  String _currentName = 'Loading...';
  String _currentEmail = '';
  UserRole _currentRole = UserRole.student;
  String? _currentPhotoUrl;
  bool _isProfileLoading = true;
  bool _isJoining = false;

  // Daftar kelas yang diikuti (diambil dari Firestore)
  List<ClassData> _joinedClasses = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await _fetchUserData();
    await _fetchJoinedClasses();

    if (mounted) {
      setState(() {
        _isProfileLoading = false;
      });
    }
  }

  Future<void> _fetchJoinedClasses() async {
    try {
      final classes = await ClassService.fetchStudentJoinedClasses();
      if (mounted) {
        setState(() {
          _joinedClasses = classes;
        });
      }
    } catch (e) {
      // Gagal fetch — tampilkan list kosong
    }
  }

  @override
  void dispose() {
    _classCodeController.dispose();
    super.dispose();
  }

  // ================= FUNGSI PENGAMBIL DATA FIREBASE =================
  Future<void> _fetchUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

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
            orElse: () => UserRole.student,
          );
          _currentName = data['name'] ?? user.displayName ?? 'Student';
          _currentRole = role;
          _currentPhotoUrl = data['photoUrl'] ?? user.photoURL;
        } else {
          _currentName = user.displayName ?? 'Student';
          _currentRole = UserRole.student;
          _currentPhotoUrl = user.photoURL;
        }
        _currentEmail = emailDariAuth;
      });
    }
  }

  // ================= LOGIKA KELAS DAN NAVIGASI =================
  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error Bergabung Kelas'),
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
    );
  }

  void _onJoinClassSubmitted() async {
    final code = _classCodeController.text.trim().toUpperCase();

    if (code.isEmpty) {
      _showErrorDialog('Kode kelas tidak boleh kosong!');
      return;
    }

    setState(() => _isJoining = true);
    try {
      // Validasi + join via Firestore (otomatis sinkron ke semua HP)
      final joinedClass = await ClassService.joinClass(code);

      if (mounted) {
        setState(() {
          _joinedClasses.add(joinedClass);
          _isJoinClassVisible = false;
          _classCodeController.clear();
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Berhasil bergabung ke ${joinedClass.name}!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) _showErrorDialog(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isJoining = false);
    }
  }

  void _toggleJoinClassInput() {
    setState(() {
      _isJoinClassVisible = !_isJoinClassVisible;
      if (!_isJoinClassVisible) {
        _classCodeController.clear();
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

  // ================= UI & WIDGET KECIL =================

  Widget _buildClassCard(ClassData classItem) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: GestureDetector(
        onTap: () => _navigateToClassDetail(classItem),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                // FIX FINAL: Ganti Colors.grey[400]!.copyWith(opacity: 0.1)
                // dengan warna non-nullable (misalnya hitam dengan opasitas rendah)
                color: const Color.fromRGBO(
                  0,
                  0,
                  0,
                  0.05,
                ), // Hitam dengan opacity 5% (simulasi abu-abu muda)
                spreadRadius: 1,
                blurRadius: 5,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              const Icon(Icons.menu_book, color: Colors.green, size: 30),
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
                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                  ),
                  Text(
                    '${ClassManager.getQuestionCountByCode(classItem.code)} questions',
                    style: TextStyle(
                      color: Colors.red[400],
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_isProfileLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    Widget mainContent;
    if (_joinedClasses.isEmpty) {
      mainContent = SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.book_outlined, size: 100, color: Colors.grey[300]),
              const SizedBox(height: 24),
              Text(
                'No classes yet',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40.0),
                child: Text(
                  'Join a class using the code from your teacher',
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
            (context, index) => _buildClassCard(_joinedClasses[index]),
            childCount: _joinedClasses.length,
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
                  'Student Dashboard',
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
                  Icons.settings_outlined,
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
                    onTap: _toggleJoinClassInput,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.green[600],
                        shape: BoxShape.circle,
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          _isJoinClassVisible ? Icons.close : Icons.add,
                          key: ValueKey<bool>(_isJoinClassVisible),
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

          // 3. Join Class Input
          SliverToBoxAdapter(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              height: _isJoinClassVisible ? 80 : 0,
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
                        controller: _classCodeController,
                        hintText: 'Enter class code (e.g., TCH123)',
                        keyboardType: TextInputType.text,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _isJoining ? null : _onJoinClassSubmitted,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[600],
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
                      child: _isJoining
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Join',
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
