// lib/screens/create_exam_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../utils/app_constants.dart';
import '../data/class_manager.dart';
import '../services/firestore_service.dart';

class CreateExamScreen extends StatefulWidget {
  final String classCode;
  const CreateExamScreen({super.key, required this.classCode});

  @override
  State<CreateExamScreen> createState() => _CreateExamScreenState();
}

class _CreateExamScreenState extends State<CreateExamScreen> {
  final _titleController = TextEditingController();
  final _durationController = TextEditingController(text: '60');
  final List<_ExamQuestionForm> _questions = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _addQuestion();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    for (var q in _questions) {
      q.dispose();
    }
    super.dispose();
  }

  void _addQuestion() {
    setState(() => _questions.add(_ExamQuestionForm()));
  }

  void _removeQuestion(int index) {
    if (_questions.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal 1 soal diperlukan')),
      );
      return;
    }
    setState(() {
      _questions[index].dispose();
      _questions.removeAt(index);
    });
  }

  Future<void> _saveExam() async {
    if (_titleController.text.trim().isEmpty) {
      _showError('Judul ujian tidak boleh kosong');
      return;
    }
    final duration = int.tryParse(_durationController.text);
    if (duration == null || duration <= 0) {
      _showError('Durasi harus berupa angka positif');
      return;
    }

    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      if (q.questionController.text.trim().isEmpty) {
        _showError('Soal ${i + 1}: pertanyaan tidak boleh kosong');
        return;
      }
      if (q.correctIndex == -1) {
        _showError('Soal ${i + 1}: pilih jawaban yang benar');
        return;
      }
      for (int j = 0; j < q.optionControllers.length; j++) {
        if (q.optionControllers[j].text.trim().isEmpty) {
          _showError('Soal ${i + 1}: opsi ${String.fromCharCode(65 + j)} tidak boleh kosong');
          return;
        }
      }
    }

    setState(() => _isSaving = true);

    try {
      final questionsData = <ExamQuestion>[];
      for (int i = 0; i < _questions.length; i++) {
        final q = _questions[i];
        String? imageUrl;
        if (q.imageFile != null) {
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('exam_images')
              .child('${DateTime.now().millisecondsSinceEpoch}_$i.jpg');
          await storageRef.putFile(q.imageFile!);
          imageUrl = await storageRef.getDownloadURL();
        }
        
        questionsData.add(ExamQuestion(
          questionText: q.questionController.text.trim(),
          imageUrl: imageUrl,
          options: q.optionControllers.map((c) => c.text.trim()).toList(),
          correctIndex: q.correctIndex,
        ));
      }

      final exam = ExamData(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        classCode: widget.classCode,
        title: _titleController.text.trim(),
        durationMinutes: duration,
        questions: questionsData,
      );

      // ✅ Simpan ke Firestore
      await FirestoreService.createExam(exam);
      if (mounted) Navigator.pop(context, 'success');
    } catch (e) {
      if (mounted) _showError('Gagal menyimpan ujian: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('Buat Ujian',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black54),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
            child: ElevatedButton(
              onPressed: _isSaving ? null : _saveExam,
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                elevation: 0,
              ),
              child: _isSaving
                  ? const SizedBox(
                      height: 20, width: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Simpan'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Info Card
          _buildInfoCard(),
          const SizedBox(height: 16),

          // Soal-soal
          ...List.generate(
            _questions.length,
            (i) => _buildQuestionCard(i),
          ),

          // Tombol tambah soal
          GestureDetector(
            onTap: _addQuestion,
            child: Container(
              margin: const EdgeInsets.only(top: 4, bottom: 24),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                border: Border.all(color: kPrimaryColor, width: 1.5),
                borderRadius: BorderRadius.circular(12),
                color: kLightPurple,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline, color: kPrimaryColor),
                  const SizedBox(width: 8),
                  Text('Tambah Soal',
                      style: TextStyle(
                          color: kPrimaryColor, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
          const Text('Info Ujian',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            decoration: _inputDecoration('Judul Ujian (contoh: UTS Matematika)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _durationController,
            keyboardType: TextInputType.number,
            decoration: _inputDecoration('Durasi (menit)').copyWith(
              prefixIcon: const Icon(Icons.timer_outlined, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(int index) {
    final q = _questions[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
          // Header soal
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: kLightPurple,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                      color: kPrimaryColor, shape: BoxShape.circle),
                  child: Center(
                    child: Text('${index + 1}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('Soal',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: Colors.black87)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.red, size: 20),
                  onPressed: () => _removeQuestion(index),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (q.imageFile != null)
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
                      Container(
                        height: 150,
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          image: DecorationImage(
                            image: FileImage(q.imageFile!),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          onPressed: () => setState(() => q.imageFile = null),
                        ),
                      ),
                    ],
                  ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: q.questionController,
                        maxLines: 3,
                        decoration: _inputDecoration('Tulis pertanyaan di sini...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: kLightPurple,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: IconButton(
                        icon: Icon(Icons.image_outlined, color: kPrimaryColor),
                        onPressed: () async {
                          final picker = ImagePicker();
                          final picked = await picker.pickImage(source: ImageSource.gallery);
                          if (picked != null) {
                            setState(() => q.imageFile = File(picked.path));
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Pilihan Jawaban',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Colors.black54)),
                const SizedBox(height: 8),
                ...List.generate(
                  q.optionControllers.length,
                  (j) => _buildOptionRow(q, j, index),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionRow(_ExamQuestionForm q, int optionIndex, int questionIndex) {
    final label = String.fromCharCode(65 + optionIndex);
    final isCorrect = q.correctIndex == optionIndex;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              setState(() => _questions[questionIndex].correctIndex = optionIndex);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isCorrect ? kPrimaryColor : Colors.grey[200],
                border: Border.all(
                  color: isCorrect ? kPrimaryColor : Colors.grey[400]!,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isCorrect ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: q.optionControllers[optionIndex],
              decoration: InputDecoration(
                hintText: 'Opsi $label',
                hintStyle: TextStyle(color: Colors.grey[400]),
                filled: true,
                fillColor: isCorrect
                    ? kLightPurple
                    : Colors.grey[100],
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isCorrect ? kPrimaryColor : Colors.transparent,
                    width: isCorrect ? 1.5 : 0,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: isCorrect ? kPrimaryColor : Colors.transparent,
                    width: isCorrect ? 1.5 : 0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: kPrimaryColor, width: 1.5),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey[400]),
      filled: true,
      fillColor: Colors.grey[100],
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: kPrimaryColor, width: 2),
      ),
    );
  }
}

class _ExamQuestionForm {
  final TextEditingController questionController = TextEditingController();
  final List<TextEditingController> optionControllers = List.generate(
    4,
    (_) => TextEditingController(),
  );
  int correctIndex = -1;
  File? imageFile;

  void dispose() {
    questionController.dispose();
    for (var c in optionControllers) {
      c.dispose();
    }
  }
}
