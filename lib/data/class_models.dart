// lib/data/class_models.dart

import 'dart:io';
// Hapus import Firebase jika tidak dibutuhkan di sini

// --- MODEL DATA KELAS ---
class ClassData {
    final String name;
    final String code;
    final int questionCount; 
    final String teacherUid; // Tambahkan ini agar lengkap

    const ClassData({
        required this.name,
        required this.code,
        this.questionCount = 0,
        required this.teacherUid,
    });
}

// --- MODEL BARU: OPSI JAWABAN ---
class QuestionOption {
    final String text;
    final bool isCorrect;
    QuestionOption({required this.text, this.isCorrect = false});
}

// --- MODEL BARU: DATA SOAL LENGKAP ---
class QuizQuestionData {
    final String classCode;
    final String title;
    final String questionText;
    final File? imageFile;
    final List<QuestionOption> options; 

    QuizQuestionData({
        required this.classCode,
        required this.title,
        required this.questionText,
        this.imageFile,
        required this.options,
    });
}

// --- MODEL BARU: DATA SKOR MURID ---
class StudentScore {
    final String studentId; 
    final String classCode;
    final String questionTitle; 
    final int score;
    final int maxScore;

    StudentScore({
        required this.studentId,
        required this.classCode,
        required this.questionTitle,
        required this.score,
        required this.maxScore,
    });
}