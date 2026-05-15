// lib/screens/exam_result_screen.dart

import 'package:flutter/material.dart';
import '../utils/app_constants.dart';
import '../data/class_manager.dart';

class ExamResultScreen extends StatefulWidget {
  final ExamResult result;
  final ExamData exam;
  final List<int?> answers;
  final bool autoSubmitted;

  const ExamResultScreen({
    super.key,
    required this.result,
    required this.exam,
    required this.answers,
    this.autoSubmitted = false,
  });

  @override
  State<ExamResultScreen> createState() => _ExamResultScreenState();
}

class _ExamResultScreenState extends State<ExamResultScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.result.cheatingDetected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showCheatingDialog();
      });
    }
  }

  void _showCheatingDialog() {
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
            const Expanded(
              child: Text('Pelanggaran Terdeteksi!',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: Text(
          'Sistem mendeteksi bahwa kamu telah keluar dari aplikasi atau berpindah layar sebanyak ${widget.result.appSwitchCount} kali selama ujian berlangsung.\n\n'
          'Sesuai dengan peraturan, ini dianggap sebagai tindakan kecurangan.',
          style: const TextStyle(fontSize: 14),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Hasil Ujian',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(context).popUntil((r) => r.isFirst),
            child: Text('Selesai', style: TextStyle(color: kPrimaryColor)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (widget.autoSubmitted) _buildAutoSubmitBanner(),
            if (widget.result.cheatingDetected) _buildCheatingBanner(),
            _buildScoreCard(),
            const SizedBox(height: 16),
            _buildReviewSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoSubmitBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_off, color: Colors.orange),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Waktu habis! Ujian dikumpulkan otomatis.',
              style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheatingBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red[200]!),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.red),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Terdeteksi ${widget.result.appSwitchCount}x keluar dari aplikasi. '
              'Hasil ini ditandai sebagai mencurigakan.',
              style: const TextStyle(
                  color: Colors.red, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [kPrimaryColor, kPrimaryColor.withOpacity(0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: kPrimaryColor.withOpacity(0.3),
              blurRadius: 16,
              offset: const Offset(0, 6))
        ],
      ),
      child: Column(
        children: [
          const Text('Nilai Kamu',
              style: TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${widget.result.score}',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 64,
                    fontWeight: FontWeight.bold,
                    height: 1),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '/${widget.result.totalQuestions}',
                  style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 24,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Grade ${widget.result.grade}  •  ${widget.result.percentage.toStringAsFixed(0)}%',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _statItem(Icons.check_circle_outline, '${widget.result.score}', 'Benar'),
              _divider(),
              _statItem(Icons.cancel_outlined,
                  '${widget.result.totalQuestions - widget.result.score}', 'Salah'),
              _divider(),
              _statItem(Icons.warning_amber_outlined,
                  '${widget.result.appSwitchCount}', 'Pelanggaran'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statItem(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 20),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18)),
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  Widget _divider() {
    return Container(
        height: 40, width: 1, color: Colors.white.withOpacity(0.3));
  }

  Widget _buildReviewSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Review Jawaban',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: Colors.black87)),
        const SizedBox(height: 12),
        ...List.generate(
          widget.exam.questions.length,
          (i) => _buildReviewItem(i),
        ),
      ],
    );
  }

  Widget _buildReviewItem(int index) {
    final q = widget.exam.questions[index];
    final userAnswer = widget.answers[index];
    final isCorrect = userAnswer == q.correctIndex;
    final isUnanswered = userAnswer == null;

    Color statusColor = isUnanswered
        ? Colors.grey
        : isCorrect
            ? Colors.green
            : Colors.red;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.3)),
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
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.08),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Icon(
                  isUnanswered
                      ? Icons.remove_circle_outline
                      : isCorrect
                          ? Icons.check_circle
                          : Icons.cancel,
                  color: statusColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Soal ${index + 1}',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                      fontSize: 13),
                ),
                const Spacer(),
                Text(
                  isUnanswered
                      ? 'Tidak dijawab'
                      : isCorrect
                          ? 'Benar'
                          : 'Salah',
                  style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (q.imageUrl != null)
                  Container(
                    width: double.infinity,
                    height: 150,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      image: DecorationImage(
                        image: NetworkImage(q.imageUrl!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                Text(q.questionText,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87)),
                const SizedBox(height: 12),
                ...List.generate(q.options.length, (j) {
                  final isUserChoice = userAnswer == j;
                  final isCorrectChoice = q.correctIndex == j;
                  Color? bg;
                  Color? border;
                  if (isCorrectChoice) {
                    bg = Colors.green[50];
                    border = Colors.green[300];
                  } else if (isUserChoice && !isCorrect) {
                    bg = Colors.red[50];
                    border = Colors.red[300];
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: bg ?? Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: border ?? Colors.grey[200]!, width: 1),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${String.fromCharCode(65 + j)}.',
                          style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isCorrectChoice
                                  ? Colors.green
                                  : isUserChoice && !isCorrect
                                      ? Colors.red
                                      : Colors.grey[500],
                              fontSize: 13),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(q.options[j],
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.black87,
                                  fontWeight: isCorrectChoice
                                      ? FontWeight.w500
                                      : FontWeight.normal)),
                        ),
                        if (isCorrectChoice)
                          const Icon(Icons.check_circle,
                              color: Colors.green, size: 16),
                        if (isUserChoice && !isCorrect)
                          const Icon(Icons.cancel,
                              color: Colors.red, size: 16),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
