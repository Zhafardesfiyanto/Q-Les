// lib/screens/class_detail_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_constants.dart';
import 'create_question_screen.dart';
import '../data/class_manager.dart';
import '../services/firestore_service.dart';
import 'quiz_screen.dart';
import 'exam_management_screen.dart';
import 'take_exam_screen.dart';

class ClassDetailScreen extends StatefulWidget {
  final String classCode;
  final String className;
  final UserRole userRole;
  final String userName;
  final String userId;

  const ClassDetailScreen({
    super.key,
    required this.classCode,
    required this.className,
    required this.userRole,
    required this.userName,
    this.userId = '',
  });

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _loadData() {
    setState(() {});
  }

  bool get _isTeacher => widget.userRole == UserRole.teacher;

  // ─── NAVIGASI ────────────────────────────────────────────────────────────────

  void _navigateToAddQuestion() async {
    if (!mounted) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateQuestionScreen(classCode: widget.classCode),
      ),
    );
    if (!mounted) return;
    if (result == 'success') {
      _loadData();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Soal berhasil ditambahkan!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _navigateToQuiz(QuizQuestionData question, int index, bool hasCompleted, StudentScore? score) {
    if (_isTeacher) return;

    if (hasCompleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Sudah dikerjakan. Skor: ${score?.score ?? 0}/${score?.maxScore ?? 1}'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizScreen(
          question: question,
          questionNumber: index + 1,
          classCode: widget.classCode,
          studentEmail: widget.userName,
        ),
      ),
    ).then((_) => _loadData());
  }

  void _navigateToExam(ExamData exam, bool alreadyTaken, String studentId) async {
    if (_isTeacher) return;

    if (alreadyTaken) {
      final result = await FirestoreService.getExamResult(
          widget.classCode, exam.id, studentId);
      if (result != null) {
        _showExamResultDialog(result);
      }
      return;
    }

    if (!exam.isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ujian belum dibuka oleh guru'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: kLightPurple, borderRadius: BorderRadius.circular(8)),
              child: Icon(Icons.quiz_outlined, color: kPrimaryColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(exam.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _infoRow(Icons.timer_outlined, '${exam.durationMinutes} menit'),
            const SizedBox(height: 8),
            _infoRow(Icons.help_outline, '${exam.questions.length} soal'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange[200]!),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: Colors.orange, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jangan keluar dari aplikasi saat ujian berlangsung. Setiap pelanggaran akan dicatat.',
                      style: TextStyle(fontSize: 12, color: Colors.orange),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TakeExamScreen(
                    exam: exam,
                    studentId: widget.userId.isNotEmpty
                        ? widget.userId
                        : widget.userName,
                    studentName: widget.userName,
                  ),
                ),
              ).then((_) => _loadData());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Mulai Ujian'),
          ),
        ],
      ),
    );
  }

  void _showExamResultDialog(ExamResult result) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hasil Ujian',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [kPrimaryColor, kPrimaryColor.withAlpha(180)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(result.grade,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 48,
                          fontWeight: FontWeight.bold)),
                  Text(
                    '${result.score}/${result.totalQuestions} soal benar',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  Text(
                    '${result.percentage.toStringAsFixed(0)}%',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            if (result.cheatingDetected) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Terdeteksi ${result.appSwitchCount}x pelanggaran',
                        style: const TextStyle(
                            color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _deleteQuestion(QuizQuestionData question) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Soal',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text('Hapus soal "${question.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await FirestoreService.deleteQuestion(widget.classCode, question.title);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Soal dihapus'),
                        backgroundColor: Colors.red),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Gagal menghapus: $e'),
                        backgroundColor: Colors.red),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  // ─── HELPERS ─────────────────────────────────────────────────────────────────

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[500]),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
      ],
    );
  }

  // ─── BUILD ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          _buildSliverHeader(innerBoxIsScrolled),
        ],
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildMaterialTab(),
            _buildDiscussionTab(),
            _buildExamTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverHeader(bool innerBoxIsScrolled) {
    return SliverAppBar(
      expandedHeight: 160,
      floating: false,
      pinned: true,
      elevation: 0,
      backgroundColor: kPrimaryColor,
      iconTheme: const IconThemeData(color: Colors.white),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [kPrimaryColor, kPrimaryColor.withAlpha(200)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 50, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.className,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(
                          ClipboardData(text: widget.classCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Kode kelas disalin!'),
                            duration: Duration(seconds: 1)),
                      );
                    },
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(50),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.tag,
                                  color: Colors.white70, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                widget.classCode,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.copy,
                                  color: Colors.white54, size: 12),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withAlpha(40),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _isTeacher ? 'Guru' : 'Siswa',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: kPrimaryColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: kPrimaryColor,
            indicatorWeight: 3,
            labelStyle: const TextStyle(
                fontWeight: FontWeight.w600, fontSize: 13),
            unselectedLabelStyle: const TextStyle(fontSize: 13),
            tabs: [
              Tab(
                child: StreamBuilder<List<QuizQuestionData>>(
                  stream: FirestoreService.streamQuestions(widget.classCode),
                  builder: (_, snap) {
                    final count = snap.data?.length ?? 0;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.assignment_outlined, size: 16),
                        const SizedBox(width: 6),
                        Text('Materi ($count)'),
                      ],
                    );
                  },
                ),
              ),
              Tab(
                child: StreamBuilder<List<ClassComment>>(
                  stream: FirestoreService.streamComments(widget.classCode),
                  builder: (_, snap) {
                    final count = snap.data?.length ?? 0;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.chat_bubble_outline, size: 16),
                        const SizedBox(width: 6),
                        Text('Diskusi${count > 0 ? ' ($count)' : ''}'),
                      ],
                    );
                  },
                ),
              ),
              Tab(
                child: StreamBuilder<List<ExamData>>(
                  stream: FirestoreService.streamExams(widget.classCode),
                  builder: (_, snap) {
                    final count = snap.data?.length ?? 0;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.quiz_outlined, size: 16),
                        const SizedBox(width: 6),
                        Text('Ujian ($count)'),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── TAB 1: MATERI / SOAL ────────────────────────────────────────────────────

  Widget _buildMaterialTab() {
    final studentId = widget.userId.isNotEmpty ? widget.userId : widget.userName;
    return StreamBuilder<List<QuizQuestionData>>(
      stream: FirestoreService.streamQuestions(widget.classCode),
      builder: (context, qSnapshot) {
        if (qSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final questions = qSnapshot.data ?? [];
        
        if (_isTeacher) {
          return _buildMaterialList(questions, []);
        }

        return StreamBuilder<List<StudentScore>>(
          stream: FirestoreService.streamStudentScores(widget.classCode, studentId),
          builder: (context, sSnapshot) {
            final scores = sSnapshot.data ?? [];
            return _buildMaterialList(questions, scores);
          },
        );
      },
    );
  }

  Widget _buildMaterialList(List<QuizQuestionData> questions, List<StudentScore> scores) {
    return questions.isEmpty
        ? _buildEmptyState(
            icon: Icons.assignment_outlined,
            title: 'Belum ada soal',
            subtitle: _isTeacher
                ? 'Tambahkan soal pertama untuk kelas ini'
                : 'Guru belum menambahkan soal',
            action: _isTeacher
                ? ElevatedButton.icon(
                    onPressed: _navigateToAddQuestion,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Soal'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimaryColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                    ),
                  )
                : null,
          )
        : Stack(
            children: [
              ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                itemCount: questions.length,
                itemBuilder: (_, i) {
                  final question = questions[i];
                  final score = scores.cast<StudentScore?>().firstWhere(
                    (s) => s?.questionTitle == question.title,
                    orElse: () => null,
                  );
                  final completed = score != null;
                  return _buildQuestionCardWidget(question, i, completed, score);
                },
              ),
              if (_isTeacher)
                Positioned(
                  bottom: 16,
                  right: 16,
                  child: FloatingActionButton.extended(
                    onPressed: _navigateToAddQuestion,
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah Soal'),
                    elevation: 4,
                  ),
                ),
            ],
          );
  }

  Widget _buildQuestionCardWidget(QuizQuestionData question, int index, bool completed, StudentScore? score) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: completed
            ? Border.all(color: Colors.green.withAlpha(80), width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: completed ? Colors.green.withAlpha(25) : kLightPurple,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: completed
                ? const Icon(Icons.check_circle,
                    color: Colors.green, size: 22)
                : Text(
                    '${index + 1}',
                    style: TextStyle(
                        color: kPrimaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
          ),
        ),
        title: Text(
          question.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Colors.black87,
            decoration: completed ? TextDecoration.lineThrough : null,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              question.questionText.length > 60
                  ? '${question.questionText.substring(0, 60)}...'
                  : question.questionText,
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
            if (completed && score != null) ...[
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.withAlpha(25),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Skor: ${score.score}/${score.maxScore}',
                  style: const TextStyle(
                      color: Colors.green,
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
        trailing: _isTeacher
            ? IconButton(
                icon: const Icon(Icons.delete_outline,
                    color: Colors.red, size: 22),
                onPressed: () => _deleteQuestion(question),
              )
            : Icon(
                completed ? Icons.check_circle : Icons.arrow_forward_ios,
                size: completed ? 20 : 14,
                color: completed ? Colors.green : Colors.grey[400],
              ),
        onTap: () => _navigateToQuiz(question, index, completed, score),
      ),
    );
  }

  // ─── TAB 2: DISKUSI ──────────────────────────────────────────────────────────

  Widget _buildDiscussionTab() {
    return _CommentTabView(
      classCode: widget.classCode,
      className: widget.className,
      userRole: widget.userRole,
      userId: widget.userId.isNotEmpty ? widget.userId : widget.userName,
      userName: widget.userName,
      onCommentAdded: _loadData,
    );
  }

  // ─── TAB 3: UJIAN ────────────────────────────────────────────────────────────

  Widget _buildExamTab() {
    final studentId = widget.userId.isNotEmpty ? widget.userId : widget.userName;
    return StreamBuilder<List<ExamData>>(
      stream: FirestoreService.streamExams(widget.classCode),
      builder: (context, eSnapshot) {
        if (eSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final exams = eSnapshot.data ?? [];
        
        if (_isTeacher) {
          return _buildTeacherExamTab(exams);
        }

        return StreamBuilder<List<ExamResult>>(
          stream: FirestoreService.streamStudentExamResults(widget.classCode, studentId),
          builder: (context, rSnapshot) {
            final results = rSnapshot.data ?? [];
            return _buildStudentExamTab(exams, results, studentId);
          },
        );
      },
    );
  }

  Widget _buildTeacherExamTab(List<ExamData> exams) {
    return Stack(
      children: [
        exams.isEmpty
            ? _buildEmptyState(
                icon: Icons.quiz_outlined,
                title: 'Belum ada ujian',
                subtitle: 'Buat ujian untuk kelas ini',
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                itemCount: exams.length,
                itemBuilder: (_, i) => _buildTeacherExamCard(exams[i]),
              ),
        Positioned(
          bottom: 16,
          right: 16,
          child: FloatingActionButton.extended(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExamManagementScreen(
                    classCode: widget.classCode,
                    className: widget.className,
                  ),
                ),
              );
            },
            backgroundColor: kPrimaryColor,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.settings),
            label: const Text('Kelola Ujian'),
            elevation: 4,
          ),
        ),
      ],
    );
  }

  Widget _buildTeacherExamCard(ExamData exam) {
    return StreamBuilder<List<ExamResult>>(
      stream: FirestoreService.streamExamResults(widget.classCode, exam.id),
      builder: (context, snapshot) {
        final results = snapshot.data ?? [];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 6,
                  offset: const Offset(0, 2))
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: exam.isActive ? kLightPurple : Colors.grey[100],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.quiz_outlined,
                          color: exam.isActive ? kPrimaryColor : Colors.grey,
                          size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(exam.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.black87)),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(Icons.timer_outlined,
                                  size: 12, color: Colors.grey[400]),
                              const SizedBox(width: 4),
                              Text('${exam.durationMinutes} menit',
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.grey[500])),
                              const SizedBox(width: 10),
                              Icon(Icons.help_outline,
                                  size: 12, color: Colors.grey[400]),
                              const SizedBox(width: 4),
                              Text('${exam.questions.length} soal',
                                  style: TextStyle(
                                      fontSize: 11, color: Colors.grey[500])),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _statusBadge(exam.isActive),
                  ],
                ),
                if (results.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: kLightPurple,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _miniStat('${results.length}', 'Peserta'),
                        _miniStat(
                          '${(results.map((r) => r.percentage).reduce((a, b) => a + b) / results.length).toStringAsFixed(0)}%',
                          'Rata-rata',
                        ),
                        _miniStat(
                          '${results.where((r) => r.cheatingDetected).length}',
                          'Kecurangan',
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStudentExamTab(List<ExamData> exams, List<ExamResult> results, String studentId) {
    final activeExams = exams.where((e) => e.isActive).toList();
    final inactiveExams = exams.where((e) => !e.isActive).toList();

    if (exams.isEmpty) {
      return _buildEmptyState(
        icon: Icons.quiz_outlined,
        title: 'Belum ada ujian',
        subtitle: 'Guru belum membuat ujian untuk kelas ini',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (activeExams.isNotEmpty) ...[
          _sectionLabel('Ujian Tersedia', Colors.green),
          const SizedBox(height: 8),
          ...activeExams.map((e) {
            final result = results.cast<ExamResult?>().firstWhere(
              (r) => r?.examId == e.id,
              orElse: () => null,
            );
            return _buildStudentExamCardWidget(e, result != null, studentId, result);
          }),
          const SizedBox(height: 16),
        ],
        if (inactiveExams.isNotEmpty) ...[
          _sectionLabel('Belum Dibuka', Colors.grey),
          const SizedBox(height: 8),
          ...inactiveExams.map((e) {
            final result = results.cast<ExamResult?>().firstWhere(
              (r) => r?.examId == e.id,
              orElse: () => null,
            );
            return _buildStudentExamCardWidget(e, result != null, studentId, result);
          }),
        ],
      ],
    );
  }

  Widget _buildStudentExamCardWidget(ExamData exam, bool taken, String studentId, ExamResult? result) {
    Color cardBorderColor = Colors.transparent;
    if (taken) cardBorderColor = Colors.green.withAlpha(80);
    if (!exam.isActive && !taken) {
      cardBorderColor = Colors.grey.withAlpha(60);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorderColor, width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(10),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: InkWell(
        onTap: () => _navigateToExam(exam, taken, studentId),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: taken
                      ? Colors.green.withAlpha(25)
                      : exam.isActive
                          ? kLightPurple
                          : Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  taken
                      ? Icons.check_circle
                      : exam.isActive
                          ? Icons.play_circle_outline
                          : Icons.lock_outline,
                  color: taken
                      ? Colors.green
                      : exam.isActive
                          ? kPrimaryColor
                          : Colors.grey,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(exam.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.black87)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.timer_outlined,
                            size: 12, color: Colors.grey[400]),
                        const SizedBox(width: 4),
                        Text('${exam.durationMinutes} menit',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[500])),
                        const SizedBox(width: 10),
                        Icon(Icons.help_outline,
                            size: 12, color: Colors.grey[400]),
                        const SizedBox(width: 4),
                        Text('${exam.questions.length} soal',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[500])),
                      ],
                    ),
                    if (taken && result != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _getGradeColor(result.grade).withAlpha(25),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Grade ${result.grade}  •  ${result.percentage.toStringAsFixed(0)}%',
                              style: TextStyle(
                                  color: _getGradeColor(result.grade),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          if (result.cheatingDetected) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(4),
                                border:
                                    Border.all(color: Colors.red[200]!),
                              ),
                              child: const Text('⚠ Pelanggaran',
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                taken
                    ? Icons.visibility_outlined
                    : exam.isActive
                        ? Icons.arrow_forward_ios
                        : Icons.lock_outline,
                size: 16,
                color: Colors.grey[400],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── SHARED WIDGETS ──────────────────────────────────────────────────────────

  Color _getGradeColor(String grade) {
    switch (grade) {
      case 'A':
      case 'B':
        return Colors.green;
      case 'C':
        return Colors.orange;
      default:
        return Colors.red;
    }
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: kLightPurple,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: kPrimaryColor),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[500])),
            if (action != null) ...[
              const SizedBox(height: 24),
              action,
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? Colors.green[50] : Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: isActive ? Colors.green[300]! : Colors.grey[300]!),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Nonaktif',
        style: TextStyle(
            color: isActive ? Colors.green : Colors.grey,
            fontSize: 11,
            fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _miniStat(String value, String label) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                color: kPrimaryColor,
                fontSize: 15)),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey[500])),
      ],
    );
  }

  Widget _sectionLabel(String text, Color color) {
    return Row(
      children: [
        Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Text(text,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Colors.grey[700])),
      ],
    );
  }
}

// ─── COMMENT TAB (INLINE) ────────────────────────────────────────────────────

class _CommentTabView extends StatefulWidget {
  final String classCode;
  final String className;
  final UserRole userRole;
  final String userId;
  final String userName;
  final VoidCallback onCommentAdded;

  const _CommentTabView({
    required this.classCode,
    required this.className,
    required this.userRole,
    required this.userId,
    required this.userName,
    required this.onCommentAdded,
  });

  @override
  State<_CommentTabView> createState() => _CommentTabViewState();
}

class _CommentTabViewState extends State<_CommentTabView> {
  final TextEditingController controller = TextEditingController();
  final ScrollController scrollController = ScrollController();
  bool isSending = false;

  @override
  void dispose() {
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (text.isEmpty || isSending) return;

    setState(() => isSending = true);
    try {
      await FirestoreService.addComment(ClassComment(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        classCode: widget.classCode,
        authorId: widget.userId,
        authorName: widget.userName,
        text: text,
        createdAt: DateTime.now(),
        authorRole: widget.userRole,
      ));
      controller.clear();
      widget.onCommentAdded();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scrollController.hasClients) {
          scrollController.animateTo(
            scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => isSending = false);
    }
  }

  void delete(ClassComment comment) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Komentar'),
        content: const Text('Yakin ingin menghapus komentar ini?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await FirestoreService.deleteComment(widget.classCode, comment.id);
                widget.onCommentAdded();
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
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  String formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<List<ClassComment>>(
            stream: FirestoreService.streamComments(widget.classCode),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text('Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red)),
                );
              }
              final comments = snapshot.data ?? [];
              if (comments.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                            color: kLightPurple, shape: BoxShape.circle),
                        child: Icon(Icons.chat_bubble_outline,
                            size: 48, color: kPrimaryColor),
                      ),
                      const SizedBox(height: 16),
                      const Text('Belum ada diskusi',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87)),
                      const SizedBox(height: 8),
                      Text('Mulai diskusi dengan kelas!',
                          style: TextStyle(color: Colors.grey[500])),
                    ],
                  ),
                );
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (scrollController.hasClients) {
                  scrollController.animateTo(
                    scrollController.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  );
                }
              });
              return ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: comments.length,
                itemBuilder: (_, i) => buildBubble(comments[i]),
              );
            },
          ),
        ),
        buildInputBar(),
      ],
    );
  }

  Widget buildBubble(ClassComment comment) {
    final isMe = comment.authorId == widget.userId;
    final isTeacher = comment.authorRole == UserRole.teacher;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 18,
              backgroundColor: isTeacher ? kPrimaryColor : kLightBlue,
              child: Text(
                comment.authorName.isNotEmpty
                    ? comment.authorName[0].toUpperCase()
                    : '?',
                style: TextStyle(
                    color: isTeacher ? Colors.white : kPrimaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Row(
                      children: [
                        Text(comment.authorName,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87)),
                        if (isTeacher) ...[
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: kPrimaryColor,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text('Guru',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 10)),
                          ),
                        ],
                      ],
                    ),
                  ),
                GestureDetector(
                  onLongPress: () {
                    if (isMe || widget.userRole == UserRole.teacher) {
                      delete(comment);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isMe ? kPrimaryColor : Colors.white,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(16),
                        topRight: const Radius.circular(16),
                        bottomLeft: Radius.circular(isMe ? 16 : 4),
                        bottomRight: Radius.circular(isMe ? 4 : 16),
                      ),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withAlpha(12),
                            blurRadius: 4,
                            offset: const Offset(0, 2))
                      ],
                    ),
                    child: Text(
                      comment.text,
                      style: TextStyle(
                          color: isMe ? Colors.white : Colors.black87,
                          fontSize: 14),
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.only(top: 4, left: 4, right: 4),
                  child: Text(
                    formatTime(comment.createdAt),
                    style:
                        TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                ),
              ],
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 18,
              backgroundColor: kPrimaryColor,
              child: Text(
                widget.userName.isNotEmpty
                    ? widget.userName[0].toUpperCase()
                    : '?',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(15),
              blurRadius: 8,
              offset: const Offset(0, -2))
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Tulis komentar...',
                hintStyle: TextStyle(color: Colors.grey[400]),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: isSending ? null : send,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: isSending ? Colors.grey[300] : kPrimaryColor,
                  shape: BoxShape.circle),
              child: isSending
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded,
                      color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
