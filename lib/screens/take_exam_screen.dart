// lib/screens/take_exam_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/app_constants.dart';
import '../data/class_manager.dart';
import '../services/firestore_service.dart';
import 'exam_result_screen.dart';

class TakeExamScreen extends StatefulWidget {
  final ExamData exam;
  final String studentId;
  final String studentName;

  const TakeExamScreen({
    super.key,
    required this.exam,
    required this.studentId,
    required this.studentName,
  });

  @override
  State<TakeExamScreen> createState() => _TakeExamScreenState();
}

class _TakeExamScreenState extends State<TakeExamScreen>
    with WidgetsBindingObserver {
  late Timer _timer;
  late int _remainingSeconds;
  final List<int?> _answers = [];
  int _currentQuestion = 0;
  int _appSwitchCount = 0;
  bool _cheatingWarningShown = false;
  bool _submitted = false;
  AppLifecycleState? _lastState;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.exam.durationMinutes * 60;
    _answers.addAll(List.filled(widget.exam.questions.length, null));
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    // Lock orientation
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  // --- DETEKSI KECURANGAN: App Switch ---
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_submitted) return;
    
    // Deteksi ketika aplikasi masuk ke background (paused) atau inactive
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // Mencegah double counting jika trigger inactive lalu paused dengan cepat
      if (_lastState != AppLifecycleState.paused && _lastState != AppLifecycleState.inactive) {
        _appSwitchCount++;
        if (!_cheatingWarningShown) {
          _cheatingWarningShown = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showCheatingWarning();
          });
        }
      }
    }
    _lastState = state;
  }

  void _showCheatingWarning() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red[50],
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: Colors.red, size: 24),
            ),
            const SizedBox(width: 12),
            const Text('Peringatan!',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Kamu terdeteksi keluar dari aplikasi ujian.\n\n'
          'Tindakan ini telah dicatat. Jika terus dilakukan, '
          'ujianmu akan ditandai sebagai kecurangan.\n\n'
          'Jumlah pelanggaran: $_appSwitchCount',
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _cheatingWarningShown = false;
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Kembali ke Ujian'),
          ),
        ],
      ),
    );
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds <= 0) {
        timer.cancel();
        _submitExam(autoSubmit: true);
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  String get _timerText {
    final m = _remainingSeconds ~/ 60;
    final s = _remainingSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Color get _timerColor {
    if (_remainingSeconds <= 60) return Colors.red;
    if (_remainingSeconds <= 300) return Colors.orange;
    return kPrimaryColor;
  }

  int get _answeredCount => _answers.where((a) => a != null).length;

  void _selectAnswer(int optionIndex) {
    setState(() => _answers[_currentQuestion] = optionIndex);
  }

  void _goToQuestion(int index) {
    setState(() => _currentQuestion = index);
  }

  void _confirmSubmit() {
    final unanswered = widget.exam.questions.length - _answeredCount;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kumpulkan Ujian?',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (unanswered > 0)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: Colors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$unanswered soal belum dijawab',
                        style: const TextStyle(color: Colors.orange),
                      ),
                    ),
                  ],
                ),
              ),
            if (unanswered > 0) const SizedBox(height: 12),
            const Text('Yakin ingin mengumpulkan jawaban sekarang?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _submitExam();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: kPrimaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Kumpulkan'),
          ),
        ],
      ),
    );
  }

  void _submitExam({bool autoSubmit = false}) async {
    if (_submitted) return;
    _submitted = true;
    _timer.cancel();

    int score = 0;
    for (int i = 0; i < widget.exam.questions.length; i++) {
      if (_answers[i] == widget.exam.questions[i].correctIndex) {
        score++;
      }
    }

    final result = ExamResult(
      examId: widget.exam.id,
      studentId: widget.studentId,
      studentName: widget.studentName,
      score: score,
      totalQuestions: widget.exam.questions.length,
      submittedAt: DateTime.now(),
      cheatingDetected: _appSwitchCount > 0,
      appSwitchCount: _appSwitchCount,
    );

    // ✅ Simpan hasil ke Firestore
    try {
      await FirestoreService.saveExamResult(widget.exam.classCode, result);
    } catch (e) {
      // Tetap lanjut ke halaman hasil meski gagal simpan
      debugPrint('[TakeExam] Gagal simpan hasil: $e');
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ExamResultScreen(
          result: result,
          exam: widget.exam,
          answers: List<int?>.from(_answers),
          autoSubmitted: autoSubmit,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final question = widget.exam.questions[_currentQuestion];
    final totalQ = widget.exam.questions.length;

    return WillPopScope(
      onWillPop: () async {
        _confirmSubmit();
        return false;
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F5),
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.exam.title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.black87),
              ),
              Text(
                '${_currentQuestion + 1} / $totalQ soal',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            // Timer
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _timerColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _timerColor.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer_outlined, color: _timerColor, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    _timerText,
                    style: TextStyle(
                        color: _timerColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            // Progress bar
            LinearProgressIndicator(
              value: (_currentQuestion + 1) / totalQ,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(kPrimaryColor),
              minHeight: 3,
            ),

            // Cheating indicator
            if (_appSwitchCount > 0)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                color: Colors.red[50],
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.red, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'Pelanggaran terdeteksi: $_appSwitchCount kali',
                      style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Question card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2))
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: kLightPurple,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Soal ${_currentQuestion + 1}',
                              style: TextStyle(
                                  color: kPrimaryColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (question.imageUrl != null)
                            Container(
                              width: double.infinity,
                              height: 180,
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                image: DecorationImage(
                                  image: NetworkImage(question.imageUrl!),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          Text(
                            question.questionText,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                                height: 1.5),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Options
                    ...List.generate(
                      question.options.length,
                      (i) => _buildOptionTile(i, question.options[i]),
                    ),

                    const SizedBox(height: 24),

                    // Navigation buttons
                    Row(
                      children: [
                        if (_currentQuestion > 0)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _goToQuestion(_currentQuestion - 1),
                              icon: const Icon(Icons.arrow_back_ios, size: 14),
                              label: const Text('Sebelumnya'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: kPrimaryColor,
                                side: BorderSide(color: kPrimaryColor),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        if (_currentQuestion > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _currentQuestion < totalQ - 1
                              ? ElevatedButton.icon(
                                  onPressed: () =>
                                      _goToQuestion(_currentQuestion + 1),
                                  icon: const Icon(Icons.arrow_forward_ios,
                                      size: 14),
                                  label: const Text('Selanjutnya'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kPrimaryColor,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                )
                              : ElevatedButton.icon(
                                  onPressed: _confirmSubmit,
                                  icon: const Icon(Icons.check_circle_outline,
                                      size: 18),
                                  label: const Text('Kumpulkan'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Question navigator grid
                    _buildQuestionGrid(totalQ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Terjawab: $_answeredCount / $totalQ',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${totalQ - _answeredCount} soal belum dijawab',
                      style: TextStyle(
                          color: Colors.grey[500], fontSize: 12),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: _confirmSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                child: const Text('Kumpulkan',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionTile(int index, String text) {
    final label = String.fromCharCode(65 + index);
    final isSelected = _answers[_currentQuestion] == index;

    return GestureDetector(
      onTap: () => _selectAnswer(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? kLightPurple : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? kPrimaryColor : Colors.grey[200]!,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 4,
                offset: const Offset(0, 1))
          ],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? kPrimaryColor : Colors.grey[100],
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  color: isSelected ? Colors.black87 : Colors.black54,
                  fontWeight:
                      isSelected ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle, color: kPrimaryColor, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionGrid(int total) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Navigasi Soal',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.black54)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(total, (i) {
              final answered = _answers[i] != null;
              final isCurrent = i == _currentQuestion;
              return GestureDetector(
                onTap: () => _goToQuestion(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCurrent
                        ? kPrimaryColor
                        : answered
                            ? kPrimaryColor.withOpacity(0.15)
                            : Colors.grey[100],
                    border: Border.all(
                      color: isCurrent
                          ? kPrimaryColor
                          : answered
                              ? kPrimaryColor.withOpacity(0.4)
                              : Colors.grey[300]!,
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isCurrent
                            ? Colors.white
                            : answered
                                ? kPrimaryColor
                                : Colors.grey[500],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _legendDot(kPrimaryColor, 'Sedang dikerjakan'),
              const SizedBox(width: 16),
              _legendDot(kPrimaryColor.withOpacity(0.4), 'Sudah dijawab'),
              const SizedBox(width: 16),
              _legendDot(Colors.grey[300]!, 'Belum dijawab'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey[500])),
      ],
    );
  }
}
