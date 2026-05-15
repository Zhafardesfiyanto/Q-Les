// lib/screens/quiz_screen.dart

import 'package:flutter/material.dart';
import '../utils/app_constants.dart';
import '../data/class_manager.dart';
import '../services/firestore_service.dart';

class QuizScreen extends StatefulWidget {
  final QuizQuestionData question;
  final int questionNumber;
  final String studentEmail;
  final String classCode;

  const QuizScreen({
    super.key,
    required this.question,
    required this.questionNumber,
    required this.studentEmail,
    required this.classCode,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  String? _selectedOptionLabel;
  bool _isSubmitted = false;
  int _score = 0;
  int _maxScore = 1;

  @override
  void initState() {
    super.initState();
    _checkExistingScore();
  }

  Future<void> _checkExistingScore() async {
    final existingScore = await FirestoreService.getStudentScore(
      widget.classCode,
      widget.question.title,
      widget.studentEmail,
    );

    if (existingScore != null && mounted) {
      setState(() {
        _isSubmitted = true;
        _score = existingScore.score;
        _maxScore = existingScore.maxScore;
      });
    }
  }

  Future<void> _submitAnswer() async {
    if (_selectedOptionLabel == null || _isSubmitted) return;

    setState(() => _isSubmitted = true); // Prevent double submission

    // 1. Penilaian Otomatis
    int score = 0;

    // Cari opsi yang dipilih murid
    final selectedOption = widget.question.options.asMap().entries.firstWhere(
      (entry) {
        final optionLabel = String.fromCharCode('A'.codeUnitAt(0) + entry.key);
        return optionLabel == _selectedOptionLabel;
      },
      orElse: () => MapEntry(-1, QuestionOption(text: '', isCorrect: false)),
    ).value;

    // Cek apakah jawaban benar
    if (selectedOption.isCorrect) {
      score = 1;
    }

    // 2. Simpan Skor ke Firestore
    final newScore = StudentScore(
      studentId: widget.studentEmail,
      classCode: widget.classCode,
      questionTitle: widget.question.title,
      score: score,
      maxScore: _maxScore,
    );

    try {
      await FirestoreService.saveStudentScore(newScore);
      if (mounted) {
        setState(() {
          _score = score;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan skor: $e')));
        setState(() => _isSubmitted = false);
      }
    }
  }

  // --- WIDGET OPSI JAWABAN ---
  Widget _buildOptionCard(QuestionOption option, String optionLabel) {
    final bool isSelected = _selectedOptionLabel == optionLabel;
    final bool isAnswered = _isSubmitted;

    Color cardColor = Colors.white;
    Color borderColor = Colors.grey.shade200;

    // Logika pewarnaan setelah submit
    if (isAnswered) {
      if (option.isCorrect) {
        cardColor = Colors.green.shade50; // Jawaban Kunci (Benar)
        borderColor = Colors.green;
      } else if (isSelected) {
        cardColor = Colors.red.shade50; // Jawaban Murid (Salah)
        borderColor = Colors.red;
      } else {
        borderColor = Colors.grey.shade200; // Opsi yang tidak dipilih
      }
    } else if (isSelected) {
      borderColor = kPrimaryColor; // Dipilih sebelum submit
    }

    return GestureDetector(
      onTap: _isSubmitted
          ? null
          : () {
              // Disabled jika sudah disubmit
              setState(() {
                _selectedOptionLabel = optionLabel;
              });
            },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: isSelected ? 4 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: borderColor,
            width: isSelected || isAnswered ? 2.5 : 1,
          ),
        ),
        color: cardColor,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Label A, B, C
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: borderColor,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  optionLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Teks Jawaban
              Expanded(
                child: Text(
                  option.text,
                  style: const TextStyle(fontSize: 16, color: Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget untuk menampilkan hasil
  Widget _buildResultView() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _score > 0 ? Colors.green.shade100 : Colors.red.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _score > 0 ? Colors.green : Colors.red),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Hasil Anda:',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Skor: $_score / $_maxScore',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: _score > 0 ? Colors.green.shade800 : Colors.red.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _score > 0
                ? 'Kerja bagus! Anda menjawab dengan benar.'
                : 'Jawaban Anda salah. Perhatikan kunci jawaban yang berwarna hijau.',
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentQuestion = widget.question;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          'Soal ${widget.questionNumber}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          if (_isSubmitted)
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Kembali ke Kelas',
                style: TextStyle(color: kPrimaryColor),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- 1. Header Soal ---
            Text(
              currentQuestion.title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),

            // --- 2. Konten Pertanyaan ---
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                currentQuestion.questionText,
                style: const TextStyle(fontSize: 18),
              ),
            ),
            const SizedBox(height: 24),

            // --- 3. Gambar (Jika Ada) ---
            if (currentQuestion.imageFile != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Image:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    // Jika Anda menggunakan FileImage, Anda harus mengimpor dart:io
                    // Karena dart:io dihapus di FIX 1, ganti Image.file menjadi Image.network
                    // atau kembalikan import dart:io jika file diakses secara lokal.
                    // Saya asumsikan Anda perlu mengembalikan dart:io untuk Image.file
                    child: Image.file(
                      currentQuestion.imageFile!,
                      height: 200,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),

            // --- 4. Opsi Jawaban dan Hasil ---
            if (_isSubmitted)
              _buildResultView(), // Tampilkan hasil jika sudah disubmit
            const SizedBox(height: 24),

            const Text(
              'Opsi Jawaban:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 16),

            // Loop untuk membuat card opsi jawaban
            ...currentQuestion.options.asMap().entries.map((entry) {
              final index = entry.key;
              final option = entry.value;
              final optionLabel = String.fromCharCode(
                'A'.codeUnitAt(0) + index,
              );

              return _buildOptionCard(option, optionLabel);
            }), // <--- FIX 3: Menghapus .toList() yang tidak perlu

            const SizedBox(height: 50),
          ],
        ),
      ),

      // Tombol Submit (Hanya Tampilkan jika belum disubmit)
      bottomNavigationBar: !_isSubmitted
          ? Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: ElevatedButton(
                onPressed: _selectedOptionLabel == null
                    ? null // Disabled jika belum memilih
                    : _submitAnswer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kPrimaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Submit Answer',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
