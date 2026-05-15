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

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  final TextEditingController _classNameController = TextEditingController();
  bool _isCreateClassVisible = false;

  // Variables
  String _currentName = 'Loading...';
  String _currentEmail = '';
  UserRole _currentRole = UserRole.teacher;
  String? _currentPhotoUrl;
  bool _isProfileLoading = true;
  bool _isCreatingClass = false;

  List<ClassData> _createdClasses = [];
  int _currentIndex = 0; // For bottom nav
  int _activeExamsCount = 0;
  int _totalStudents = 0;
  double _avgScore = 0.0;
  List<ExamData> _examsToGrade = [];

  @override
  void initState() {
    super.initState();
    _loadTeacherData();
  }

  Future<void> _loadTeacherData() async {
    await _fetchUserData();
    await _fetchTeacherClasses();
  }

  Future<void> _fetchTeacherClasses() async {
    try {
      final classes = await ClassService.fetchTeacherClasses();
      
      int totalActiveExams = 0;
      int totalStudents = 0;
      double totalScore = 0.0;
      int scoreCount = 0;
      List<ExamData> examsToGrade = [];

      for (var c in classes) {
        final membersSnap = await FirebaseFirestore.instance.collection('classes').doc(c.code).collection('members').get();
        totalStudents += membersSnap.docs.length;

        final examsSnap = await FirebaseFirestore.instance.collection('classes').doc(c.code).collection('exams').get();
        for (var doc in examsSnap.docs) {
          if (doc['isActive'] == true) {
            totalActiveExams++;
            examsToGrade.add(ExamData(
              id: doc.id,
              classCode: c.code,
              title: doc['title'] ?? '',
              durationMinutes: doc['durationMinutes'] ?? 0,
              isActive: doc['isActive'] ?? false,
              questions: [],
            ));
          }
        }

        final resultsSnap = await FirebaseFirestore.instance.collection('classes').doc(c.code).collection('examResults').get();
        for (var doc in resultsSnap.docs) {
          totalScore += doc['score'] ?? 0;
          scoreCount++;
        }
      }

      if (mounted) {
        setState(() {
          _createdClasses = classes;
          _activeExamsCount = totalActiveExams;
          _totalStudents = totalStudents;
          _avgScore = scoreCount > 0 ? totalScore / scoreCount : 0.0;
          _examsToGrade = examsToGrade;
        });
      }
    } catch (e) {
      // Ignore
    }
  }

  @override
  void dispose() {
    _classNameController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isProfileLoading = false);
      return;
    }

    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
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

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Error'),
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
    ).then((_) => setState(() {}));
  }

  void _onCreateClassSubmitted() async {
    final name = _classNameController.text.trim();

    if (name.isEmpty) {
      _showErrorDialog('Nama kelas tidak boleh kosong!');
      return;
    }

    if (_isCreatingClass) return;
    setState(() => _isCreatingClass = true);

    final newCode = 'TCH${(DateTime.now().millisecondsSinceEpoch % 9000 + 1000)}';

    try {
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

  void _deleteClass(ClassData classItem) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Hapus'),
        content: Text('Apakah Anda yakin ingin menghapus kelas "${classItem.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await ClassService.deleteClass(classItem.code);
                if (mounted) {
                  setState(() {
                    _createdClasses.removeWhere((c) => c.code == classItem.code);
                  });
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kelas dihapus!'), backgroundColor: Colors.red));
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal hapus: $e')));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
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

  Widget _buildStatCard(IconData icon, String title, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 11, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isProfileLoading) {
      return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator()));
    }

    String firstName = _currentName.split(' ').first;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Halo, $firstName! 👨‍🏫', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text('Semangat mengajar hari ini!', style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Stack(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.notifications_outlined, size: 28),
                              onPressed: () {},
                            ),
                            Positioned(
                              right: 12,
                              top: 12,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(color: Color(0xFF2563EB), shape: BoxShape.circle),
                                constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                                child: const Text('2', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                              ),
                            ),
                          ],
                        ),
                        GestureDetector(
                          onTap: _navigateToEditProfile,
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.grey.shade200,
                            backgroundImage: _currentPhotoUrl != null ? NetworkImage(_currentPhotoUrl!) : null,
                            child: _currentPhotoUrl == null ? const Icon(Icons.person, color: Colors.grey) : null,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                
                // Search Bar
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, color: Colors.grey.shade500),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Cari murid, kelas, atau nilai...',
                            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Stats Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildStatCard(Icons.class_, 'Total Kelas', '${_createdClasses.length}', const Color(0xFF2563EB)),
                    _buildStatCard(Icons.assignment_late, 'Tugas Aktif', '$_activeExamsCount', Colors.orange),
                    _buildStatCard(Icons.people, 'Siswa', '$_totalStudents', Colors.green),
                    _buildStatCard(Icons.analytics, 'Rata-rata', _avgScore.toStringAsFixed(1), Colors.purple),
                  ],
                ),
                const SizedBox(height: 24),

                // Kelas Terbaru Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Ringkasan Kelas', style: TextStyle(color: Color(0xFF1E293B), fontSize: 16, fontWeight: FontWeight.bold)),
                          Icon(Icons.more_horiz, color: Colors.grey.shade400),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(child: Icon(Icons.assessment, color: Color(0xFF2563EB), size: 28)),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_createdClasses.isNotEmpty ? _createdClasses.first.name : 'Belum ada kelas', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 4),
                                  Text('$_totalStudents Siswa • $_activeExamsCount Tugas Aktif', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Create Class Toggle
                if (_isCreateClassVisible)
                  Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Buat Kelas Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: CustomTextField(
                                controller: _classNameController,
                                hintText: 'Masukkan nama kelas',
                                keyboardType: TextInputType.text,
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: _isCreatingClass ? null : _onCreateClassSubmitted,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                              ),
                              child: _isCreatingClass ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Buat', style: TextStyle(color: Colors.white)),
                            )
                          ],
                        )
                      ],
                    ),
                  ),

                // Kelas Saya Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Kelas Saya', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                    Row(
                      children: [
                        IconButton(
                          onPressed: _toggleCreateClassInput,
                          icon: Icon(_isCreateClassVisible ? Icons.close : Icons.add_circle_outline, color: const Color(0xFF2563EB)),
                        ),
                        const Text('Lihat semua', style: TextStyle(color: Color(0xFF2563EB), fontSize: 14, fontWeight: FontWeight.w600)),
                      ],
                    )
                  ],
                ),
                const SizedBox(height: 12),

                // Horizontal Class List
                SizedBox(
                  height: 160,
                  child: _createdClasses.isEmpty
                      ? Center(child: Text('Belum ada kelas yang dibuat.', style: TextStyle(color: Colors.grey.shade500)))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _createdClasses.length,
                          itemBuilder: (context, index) {
                            final c = _createdClasses[index];
                            return GestureDetector(
                              onTap: () => _navigateToClassDetail(c),
                              child: Container(
                                width: 140,
                                margin: const EdgeInsets.only(right: 16),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                                          child: const Icon(Icons.calculate, color: Color(0xFF2563EB), size: 28), // Mock icon
                                        ),
                                        GestureDetector(
                                          onTap: () => _deleteClass(c),
                                          child: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                        )
                                      ],
                                    ),
                                    const Spacer(),
                                    Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const CircleAvatar(radius: 8, backgroundColor: Colors.grey),
                                        const SizedBox(width: 4),
                                        Expanded(child: Text('Kode: ${c.code}', style: TextStyle(color: Colors.grey.shade600, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 24),

                // Perlu Dinilai
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Perlu Dinilai', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                    const Text('Lihat semua', style: TextStyle(color: Color(0xFF2563EB), fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 12),
                
                // Tugas List
                _examsToGrade.isEmpty
                    ? Center(child: Text('Tidak ada ujian aktif yang perlu dinilai', style: TextStyle(color: Colors.grey.shade500)))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _examsToGrade.length > 3 ? 3 : _examsToGrade.length,
                        itemBuilder: (context, index) {
                          final exam = _examsToGrade[index];
                          final classData = _createdClasses.firstWhere((c) => c.code == exam.classCode, orElse: () => ClassData(name: 'Unknown', code: '', teacherUid: ''));
                          
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(color: const Color(0xFF2563EB).withOpacity(0.1), shape: BoxShape.circle),
                                  child: const Icon(Icons.grading, color: Color(0xFF2563EB)),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(exam.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                      const SizedBox(height: 4),
                                      Text(classData.name, style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(color: const Color(0xFFFFF7ED), borderRadius: BorderRadius.circular(12)),
                                  child: const Text('Aktif', style: TextStyle(color: Colors.orange, fontSize: 10, fontWeight: FontWeight.bold)),
                                )
                              ],
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
            if (index == 4) { // Akun
               _navigateToEditProfile();
               _currentIndex = 0; // Revert
            } else if (index == 3) { // Pengaturan
               Navigator.push(
                 context,
                 MaterialPageRoute(
                   builder: (context) => SettingsScreen(
                     userRole: _currentRole,
                     userName: _currentName,
                     userEmail: _currentEmail,
                   ),
                 ),
               ).then((_) => setState(() => _currentIndex = 0));
            }
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF2563EB),
        unselectedItemColor: Colors.grey.shade400,
        showUnselectedLabels: true,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 10),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal, fontSize: 10),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_filled), label: 'Beranda'),
          BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'Kelas'),
          BottomNavigationBarItem(icon: Icon(Icons.add_box_outlined), label: 'Buat'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Akun'),
        ],
      ),
    );
  }
}
