// lib/data/class_manager.dart (FINAL FULL CODE - IN-MEMORY SIMULATION)

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../utils/app_constants.dart';

// =======================================================
//                       DATA MODELS
// =======================================================

// --- MODEL OPSI JAWABAN ---
class QuestionOption {
  final String text;
  final bool isCorrect;
  QuestionOption({required this.text, this.isCorrect = false});
}

// --- MODEL DATA SOAL LENGKAP ---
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

// --- MODEL DATA SKOR MURID ---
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

// --- MODEL DATA KELAS ---
class ClassData {
  final String name;
  final String code;
  final int questionCount;
  final String teacherUid;

  const ClassData({
    required this.name,
    required this.code,
    this.questionCount = 0,
    required this.teacherUid,
  });
}

// --- MODEL KOMENTAR ---
class ClassComment {
  final String id;
  final String classCode;
  final String authorId;
  final String authorName;
  final String text;
  final DateTime createdAt;
  final UserRole authorRole;

  ClassComment({
    required this.id,
    required this.classCode,
    required this.authorId,
    required this.authorName,
    required this.text,
    required this.createdAt,
    required this.authorRole,
  });
}

// --- MODEL UJIAN ---
class ExamData {
  final String id;
  final String classCode;
  final String title;
  final int durationMinutes;
  final List<ExamQuestion> questions;
  bool isActive;

  ExamData({
    required this.id,
    required this.classCode,
    required this.title,
    required this.durationMinutes,
    required this.questions,
    this.isActive = false,
  });
}

class ExamQuestion {
  final String questionText;
  final String? imageUrl;
  final List<String> options;
  final int correctIndex;

  ExamQuestion({
    required this.questionText,
    this.imageUrl,
    required this.options,
    required this.correctIndex,
  });
}

// --- MODEL HASIL UJIAN ---
class ExamResult {
  final String examId;
  final String studentId;
  final String studentName;
  final int score;
  final int totalQuestions;
  final DateTime submittedAt;
  final bool cheatingDetected;
  final int appSwitchCount;

  ExamResult({
    required this.examId,
    required this.studentId,
    required this.studentName,
    required this.score,
    required this.totalQuestions,
    required this.submittedAt,
    this.cheatingDetected = false,
    this.appSwitchCount = 0,
  });

  double get percentage => totalQuestions == 0 ? 0 : (score / totalQuestions) * 100;

  String get grade {
    if (percentage >= 90) return 'A';
    if (percentage >= 80) return 'B';
    if (percentage >= 70) return 'C';
    if (percentage >= 60) return 'D';
    return 'E';
  }

  Color get gradeColor {
    if (percentage >= 80) return const Color(0xFF4CAF50);
    if (percentage >= 60) return const Color(0xFFFF9800);
    return const Color(0xFFF44336);
  }
}

// =======================================================
//                     GLOBAL MANAGER
// =======================================================

class ClassManager {
  static bool _initialized = false;

  // 1. Data Kelas yang Dibuat Guru
  static final List<ClassData> allCreatedClasses = [];

  // 2. Data Kelas yang Digabung Murid
  static final List<String> studentJoinedClassCodes = [];

  // 3. Data Soal yang Dibuat
  static final List<QuizQuestionData> allQuestions = [];

  // 4. Data Skor Murid
  static final List<StudentScore> allStudentScores = [];

  // 5. Data Komentar
  static final List<ClassComment> allComments = [];

  // 6. Data Ujian
  static final List<ExamData> allExams = [];

  // 7. Hasil Ujian
  static final List<ExamResult> allExamResults = [];

  // --- FUNGSI UTAMA: INISIALISASI DATA DUMMY ---
  static void initializeData() {
    if (_initialized) return;

    // --- SIMULASI KELAS YANG TERSEDIA ---
    allCreatedClasses.add(
      const ClassData(
        name: 'Matematika Dasar',
        code: 'MATH101',
        questionCount: 0, // Akan dihitung ulang dari allQuestions
        teacherUid: 'TCHR1',
      ),
    );
    allCreatedClasses.add(
      const ClassData(
        name: 'Ilmu Fisika',
        code: 'PHYSX',
        questionCount: 0, // Akan dihitung ulang dari allQuestions
        teacherUid: 'TCHR2',
      ),
    );

    // --- SIMULASI SOAL (agar getQuestionCountByCode berfungsi) ---
    allQuestions.add(
      QuizQuestionData(
        classCode: 'MATH101',
        title: 'Soal 1',
        questionText: 'Pertanyaan 1',
        options: [],
      ),
    );
    allQuestions.add(
      QuizQuestionData(
        classCode: 'MATH101',
        title: 'Soal 2',
        questionText: 'Pertanyaan 2',
        options: [],
      ),
    );

    _initialized = true;
  }

  // --- FUNGSI ASYNC SIMULASI ---

  static Future<void> fetchStudentClasses() async {
    // Simulasi penundaan pengambilan data dari 'backend'
    await Future.delayed(const Duration(milliseconds: 1));
  }

  static Future<void> studentJoinClass(String code) async {
    final uppercaseCode = code.toUpperCase();
    // Simulasi penundaan penyimpanan ke database
    await Future.delayed(const Duration(milliseconds: 500));

    if (!studentJoinedClassCodes.contains(uppercaseCode)) {
      studentJoinedClassCodes.add(uppercaseCode);
    }
  }

  // --- LOGIC KELAS & DATA ---

  static ClassData? getClassByCode(String code) {
    final uppercaseCode = code.toUpperCase();
    try {
      // Mencari kelas yang dibuat
      return allCreatedClasses.firstWhere((c) => c.code == uppercaseCode);
    } catch (e) {
      return null;
    }
  }

  static void addClass(ClassData newClass) {
    if (!allCreatedClasses.any((c) => c.code == newClass.code)) {
      allCreatedClasses.add(newClass);
    }
  }

  static List<QuizQuestionData> getQuestionsByClassCode(String code) {
    final uppercaseCode = code.toUpperCase();
    return allQuestions.where((q) => q.classCode == uppercaseCode).toList();
  }

  static int getQuestionCountByCode(String code) {
    // Menghitung jumlah soal berdasarkan list soal global
    return allQuestions.where((q) => q.classCode == code.toUpperCase()).length;
  }

  // --- LOGIC SOAL & SKOR ---

  static void addQuestionsToClass(
    String classCode,
    List<QuizQuestionData> questions,
  ) {
    final code = classCode.toUpperCase();

    // Hapus soal lama untuk kelas ini
    allQuestions.removeWhere((q) => q.classCode == code);

    // Tambahkan soal baru
    for (var q in questions) {
      allQuestions.add(q);
    }
  }

  static bool hasStudentCompletedQuiz(
    String classCode,
    String questionTitle,
    String studentId,
  ) {
    return allStudentScores.any(
      (s) =>
          s.classCode == classCode.toUpperCase() &&
          s.questionTitle == questionTitle &&
          s.studentId == studentId,
    );
  }

  static StudentScore? getStudentScore(
    String classCode,
    String questionTitle,
    String studentId,
  ) {
    try {
      return allStudentScores.firstWhere(
        (s) =>
            s.classCode == classCode.toUpperCase() &&
            s.questionTitle == questionTitle &&
            s.studentId == studentId,
      );
    } catch (e) {
      return null;
    }
  }

  static void saveStudentScore(StudentScore score) {
    final uppercaseCode = score.classCode.toUpperCase();

    // Hapus skor lama (untuk memastikan hanya ada satu entri per murid/soal)
    allStudentScores.removeWhere(
      (s) =>
          s.classCode == uppercaseCode &&
          s.questionTitle == score.questionTitle &&
          s.studentId == score.studentId,
    );
    allStudentScores.add(score);
  }

  // --- LOGIC HAPUS ---

  static void deleteQuestion(String classCode, String questionTitle) {
    final code = classCode.toUpperCase();
    allQuestions.removeWhere(
      (q) => q.classCode == code && q.title == questionTitle,
    );
    allStudentScores.removeWhere(
      (s) => s.classCode == code && s.questionTitle == questionTitle,
    );
  }

  static void deleteClass(String classCode) {
    final code = classCode.toUpperCase();

    allCreatedClasses.removeWhere((c) => c.code == code);
    allQuestions.removeWhere((q) => q.classCode == code);
    allStudentScores.removeWhere((s) => s.classCode == code);
    studentJoinedClassCodes.remove(code);
  }

  // --- LOGIC KOMENTAR ---

  static List<ClassComment> getCommentsByClassCode(String classCode) {
    return allComments
        .where((c) => c.classCode == classCode.toUpperCase())
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  static void addComment(ClassComment comment) {
    allComments.add(comment);
  }

  static void deleteComment(String commentId) {
    allComments.removeWhere((c) => c.id == commentId);
  }

  // --- LOGIC UJIAN ---

  static List<ExamData> getExamsByClassCode(String classCode) {
    return allExams
        .where((e) => e.classCode == classCode.toUpperCase())
        .toList();
  }

  static ExamData? getExamById(String examId) {
    try {
      return allExams.firstWhere((e) => e.id == examId);
    } catch (_) {
      return null;
    }
  }

  static void addExam(ExamData exam) {
    allExams.add(exam);
  }

  static void deleteExam(String examId) {
    allExams.removeWhere((e) => e.id == examId);
    allExamResults.removeWhere((r) => r.examId == examId);
  }

  static void toggleExamActive(String examId) {
    final exam = getExamById(examId);
    if (exam != null) exam.isActive = !exam.isActive;
  }

  static void saveExamResult(ExamResult result) {
    allExamResults.removeWhere(
      (r) => r.examId == result.examId && r.studentId == result.studentId,
    );
    allExamResults.add(result);
  }

  static bool hasStudentTakenExam(String examId, String studentId) {
    return allExamResults.any(
      (r) => r.examId == examId && r.studentId == studentId,
    );
  }

  static ExamResult? getExamResult(String examId, String studentId) {
    try {
      return allExamResults.firstWhere(
        (r) => r.examId == examId && r.studentId == studentId,
      );
    } catch (_) {
      return null;
    }
  }

  static List<ExamResult> getExamResults(String examId) {
    return allExamResults.where((r) => r.examId == examId).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
  }
}
