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
import '../services/firestore_service.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final TextEditingController _classCodeController = TextEditingController();
  bool _isJoinClassVisible = false;

  // Variables
  String _currentName = 'Loading...';
  String _currentEmail = '';
  UserRole _currentRole = UserRole.student;
  String? _currentPhotoUrl;
  bool _isProfileLoading = true;
  bool _isJoining = false;

  List<ClassData> _joinedClasses = [];
  int _currentIndex = 0; // For bottom nav
  List<ExamData> _upcomingExams = [];
  int _completedExamsCount = 0;
  int _studyHours = 0;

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
      
      List<ExamData> allUpcoming = [];
      int completed = 0;
      
      if (FirebaseAuth.instance.currentUser != null) {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        for (var c in classes) {
          final examsSnap = await FirebaseFirestore.instance.collection('classes').doc(c.code).collection('exams').where('isActive', isEqualTo: true).get();
          for (var doc in examsSnap.docs) {
            allUpcoming.add(ExamData(
              id: doc.id,
              classCode: c.code,
              title: doc['title'] ?? '',
              durationMinutes: doc['durationMinutes'] ?? 0,
              isActive: doc['isActive'] ?? false,
              questions: [],
            ));
          }
          final resultsSnap = await FirebaseFirestore.instance.collection('classes').doc(c.code).collection('examResults').where('studentId', isEqualTo: uid).get();
          completed += resultsSnap.docs.length;
        }
      }

      if (mounted) {
        setState(() {
          _joinedClasses = classes;
          _upcomingExams = allUpcoming;
          _completedExamsCount = completed;
          _studyHours = completed * 2; // Rough estimate
        });
      }
    } catch (e) {
      // Ignore
    }
  }

  @override
  void dispose() {
    _classCodeController.dispose();
    super.dispose();
  }

  Future<void> _fetchUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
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
      _loadInitialData();
    }
  }

  Widget _buildStatCard(IconData icon, String title, String value, String? subtitle) {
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
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 11, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.black87)),
                if (subtitle != null) ...[
                  const SizedBox(width: 2),
                  Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
                ]
              ],
            ),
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
                          Text('Halo, $firstName! 👋', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 4),
                          Text('Semangat belajar hari ini!', style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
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
                                child: const Text('3', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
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
                            hintText: 'Cari materi, kelas, atau topik...',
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
                    _buildStatCard(Icons.menu_book, 'Kelas Aktif', '${_joinedClasses.length}', null),
                    _buildStatCard(Icons.assignment, 'Tugas\nMendatang', '${_upcomingExams.length}', null),
                    _buildStatCard(Icons.emoji_events, 'Pencapaian', '$_completedExamsCount', null),
                    _buildStatCard(Icons.schedule, 'Waktu\nBelajar', '$_studyHours', 'jam'),
                  ],
                ),
                const SizedBox(height: 24),

                // Lanjutkan Belajar Banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Lanjutkan Belajar', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(child: Icon(Icons.play_circle_fill, color: Color(0xFF2563EB), size: 36)),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
                                    child: Text(_joinedClasses.isNotEmpty ? _joinedClasses.first.name.toUpperCase() : 'BELUM ADA KELAS', style: const TextStyle(color: Color(0xFF2563EB), fontSize: 10, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(_joinedClasses.isNotEmpty ? 'Lanjutkan materi terakhir' : 'Belum ada aktivitas', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1E293B)), maxLines: 1, overflow: TextOverflow.ellipsis),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Text('$_completedExamsCount Tugas Selesai', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(4),
                                          child: LinearProgressIndicator(
                                            value: _joinedClasses.isEmpty ? 0 : 0.75,
                                            backgroundColor: Colors.grey.shade200,
                                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2563EB)),
                                            minHeight: 6,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Join Class Toggle
                if (_isJoinClassVisible)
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
                        const Text('Gabung Kelas Baru', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: CustomTextField(
                                controller: _classCodeController,
                                hintText: 'Masukkan kode kelas',
                                keyboardType: TextInputType.text,
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: _isJoining ? null : _onJoinClassSubmitted,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2563EB),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                              ),
                              child: _isJoining ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Gabung', style: TextStyle(color: Colors.white)),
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
                          onPressed: _toggleJoinClassInput,
                          icon: Icon(_isJoinClassVisible ? Icons.close : Icons.add_circle_outline, color: const Color(0xFF2563EB)),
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
                  child: _joinedClasses.isEmpty
                      ? Center(child: Text('Belum ada kelas.', style: TextStyle(color: Colors.grey.shade500)))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _joinedClasses.length,
                          itemBuilder: (context, index) {
                            final c = _joinedClasses[index];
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
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                                      child: const Icon(Icons.calculate, color: Color(0xFF2563EB), size: 28), // Mock icon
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
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: 1.0, 
                                        backgroundColor: Colors.grey.shade300,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.green.shade400),
                                        minHeight: 4,
                                      ),
                                    )
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 24),

                // Tugas Mendatang
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Tugas Mendatang', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                    const Text('Lihat semua', style: TextStyle(color: Color(0xFF2563EB), fontSize: 14, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 12),
                
                // Tugas List
                _upcomingExams.isEmpty
                    ? Center(child: Text('Tidak ada tugas mendatang', style: TextStyle(color: Colors.grey.shade500)))
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _upcomingExams.length > 3 ? 3 : _upcomingExams.length,
                        itemBuilder: (context, index) {
                          final exam = _upcomingExams[index];
                          final classData = _joinedClasses.firstWhere((c) => c.code == exam.classCode, orElse: () => ClassData(name: 'Unknown', code: '', teacherUid: ''));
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
                                  child: const Icon(Icons.assignment, color: Color(0xFF2563EB)),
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
                                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(12)),
                                  child: const Text('Aktif', style: TextStyle(color: Color(0xFF2563EB), fontSize: 10, fontWeight: FontWeight.bold)),
                                )
                              ],
                            ),
                          );
                        },
                      ),
                const SizedBox(height: 24),

                // Calendar
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Kalender', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          Row(
                            children: [
                              Text('${DateTime.now().month}/${DateTime.now().year}', style: const TextStyle(color: Colors.white, fontSize: 14)),
                              const Icon(Icons.keyboard_arrow_down, color: Colors.white),
                            ],
                          )
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(5, (index) {
                          final today = DateTime.now();
                          final dayDate = today.add(Duration(days: index - 2));
                          final days = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];
                          bool isToday = index == 2;
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                            decoration: BoxDecoration(
                              color: isToday ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              children: [
                                Text(days[dayDate.weekday % 7], style: TextStyle(color: isToday ? Colors.grey.shade600 : Colors.white70, fontSize: 12)),
                                const SizedBox(height: 8),
                                Text('${dayDate.day}', style: TextStyle(color: isToday ? Colors.black87 : Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          );
                        }),
                      )
                    ],
                  ),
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
               _currentIndex = 0; // Revert to home to avoid stuck state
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
          BottomNavigationBarItem(icon: Icon(Icons.assignment_outlined), label: 'Tugas'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), label: 'Akun'),
        ],
      ),
    );
  }
}
