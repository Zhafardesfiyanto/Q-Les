// lib/services/firestore_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import '../data/class_manager.dart';
import '../utils/app_constants.dart';

class FirestoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ═══════════════════════════════════════════════════════════════════════════
  // KELAS (CLASSES)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Buat kelas baru
  static Future<void> createClass(ClassData classData) async {
    await _db.collection('classes').doc(classData.code).set({
      'name': classData.name,
      'code': classData.code,
      'teacherUid': classData.teacherUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Ambil kelas berdasarkan kode
  static Future<ClassData?> getClassByCode(String code) async {
    final doc = await _db.collection('classes').doc(code.toUpperCase()).get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return ClassData(
      name: data['name'] ?? '',
      code: data['code'] ?? '',
      teacherUid: data['teacherUid'] ?? '',
      questionCount: 0, // Akan dihitung dari subcollection
    );
  }

  /// Stream kelas yang dibuat guru
  static Stream<List<ClassData>> streamTeacherClasses(String teacherUid) {
    return _db
        .collection('classes')
        .where('teacherUid', isEqualTo: teacherUid)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ClassData(
                  name: doc['name'] ?? '',
                  code: doc['code'] ?? '',
                  teacherUid: doc['teacherUid'] ?? '',
                ))
            .toList());
  }

  /// Siswa join kelas
  static Future<void> studentJoinClass(String studentUid, String classCode) async {
    final code = classCode.toUpperCase();
    
    // Cek apakah kelas ada
    final classDoc = await _db.collection('classes').doc(code).get();
    if (!classDoc.exists) throw Exception('Kelas tidak ditemukan');

    // Tambahkan ke subcollection members
    await _db
        .collection('classes')
        .doc(code)
        .collection('members')
        .doc(studentUid)
        .set({
      'joinedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stream kelas yang diikuti siswa
  static Stream<List<ClassData>> streamStudentClasses(String studentUid) {
    return _db.collectionGroup('members').where(FieldPath.documentId, isEqualTo: studentUid).snapshots().asyncMap((snapshot) async {
      List<ClassData> classes = [];
      for (var doc in snapshot.docs) {
        final classCode = doc.reference.parent.parent!.id;
        final classData = await getClassByCode(classCode);
        if (classData != null) classes.add(classData);
      }
      return classes;
    });
  }

  /// Hapus kelas
  static Future<void> deleteClass(String classCode) async {
    final code = classCode.toUpperCase();
    final batch = _db.batch();

    // Hapus semua subcollections
    final questions = await _db.collection('classes').doc(code).collection('questions').get();
    for (var doc in questions.docs) {
      batch.delete(doc.reference);
    }

    final comments = await _db.collection('classes').doc(code).collection('comments').get();
    for (var doc in comments.docs) {
      batch.delete(doc.reference);
    }

    final exams = await _db.collection('classes').doc(code).collection('exams').get();
    for (var doc in exams.docs) {
      batch.delete(doc.reference);
    }

    // Hapus kelas
    batch.delete(_db.collection('classes').doc(code));
    await batch.commit();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SOAL (QUESTIONS)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Tambah soal ke kelas
  static Future<void> addQuestion(QuizQuestionData question) async {
    final code = question.classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('questions')
        .doc(question.title)
        .set({
      'title': question.title,
      'questionText': question.questionText,
      if (question.imageUrl != null) 'imageUrl': question.imageUrl,
      'options': question.options
          .map((o) => {'text': o.text, 'isCorrect': o.isCorrect})
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stream soal dari kelas
  static Stream<List<QuizQuestionData>> streamQuestions(String classCode) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('questions')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return QuizQuestionData(
                classCode: code,
                title: data['title'] ?? '',
                questionText: data['questionText'] ?? '',
                imageUrl: data['imageUrl'],
                options: (data['options'] as List?)
                        ?.map((o) => QuestionOption(
                              text: o['text'] ?? '',
                              isCorrect: o['isCorrect'] ?? false,
                            ))
                        .toList() ??
                    [],
              );
            }).toList());
  }

  /// Hapus soal
  static Future<void> deleteQuestion(String classCode, String questionTitle) async {
    final code = classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('questions')
        .doc(questionTitle)
        .delete();

    // Hapus semua skor terkait
    final scores = await _db
        .collection('classes')
        .doc(code)
        .collection('scores')
        .where('questionTitle', isEqualTo: questionTitle)
        .get();
    for (var doc in scores.docs) {
      await doc.reference.delete();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SKOR (SCORES)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Simpan skor siswa
  static Future<void> saveStudentScore(StudentScore score) async {
    final code = score.classCode.toUpperCase();
    final docId = '${score.studentId}_${score.questionTitle}';
    await _db
        .collection('classes')
        .doc(code)
        .collection('scores')
        .doc(docId)
        .set({
      'studentId': score.studentId,
      'questionTitle': score.questionTitle,
      'score': score.score,
      'maxScore': score.maxScore,
      'submittedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Cek apakah siswa sudah mengerjakan soal
  static Future<bool> hasStudentCompletedQuiz(
    String classCode,
    String questionTitle,
    String studentId,
  ) async {
    final code = classCode.toUpperCase();
    final docId = '${studentId}_$questionTitle';
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('scores')
        .doc(docId)
        .get();
    return doc.exists;
  }

  /// Ambil skor siswa
  static Future<StudentScore?> getStudentScore(
    String classCode,
    String questionTitle,
    String studentId,
  ) async {
    final code = classCode.toUpperCase();
    final docId = '${studentId}_$questionTitle';
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('scores')
        .doc(docId)
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return StudentScore(
      studentId: data['studentId'] ?? '',
      classCode: code,
      questionTitle: data['questionTitle'] ?? '',
      score: data['score'] ?? 0,
      maxScore: data['maxScore'] ?? 1,
    );
  }

  /// Stream semua skor siswa di satu kelas
  static Stream<List<StudentScore>> streamStudentScores(String classCode, String studentId) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('scores')
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return StudentScore(
                studentId: data['studentId'] ?? '',
                classCode: code,
                questionTitle: data['questionTitle'] ?? '',
                score: data['score'] ?? 0,
                maxScore: data['maxScore'] ?? 1,
              );
            }).toList());
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // KOMENTAR (COMMENTS)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Tambah komentar
  static Future<void> addComment(ClassComment comment) async {
    final code = comment.classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('comments')
        .doc(comment.id)
        .set({
      'authorId': comment.authorId,
      'authorName': comment.authorName,
      'text': comment.text,
      'createdAt': Timestamp.fromDate(comment.createdAt),
      'authorRole': comment.authorRole.toString().split('.').last,
    });
  }

  /// Stream komentar
  static Stream<List<ClassComment>> streamComments(String classCode) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('comments')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return ClassComment(
                id: doc.id,
                classCode: code,
                authorId: data['authorId'] ?? '',
                authorName: data['authorName'] ?? '',
                text: data['text'] ?? '',
                createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
                authorRole: UserRole.values.firstWhere(
                  (e) => e.toString().split('.').last == data['authorRole'],
                  orElse: () => UserRole.student,
                ),
              );
            }).toList());
  }

  /// Hapus komentar
  static Future<void> deleteComment(String classCode, String commentId) async {
    final code = classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('comments')
        .doc(commentId)
        .delete();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // UJIAN (EXAMS)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Buat ujian
  static Future<void> createExam(ExamData exam) async {
    final code = exam.classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('exams')
        .doc(exam.id)
        .set({
      'title': exam.title,
      'durationMinutes': exam.durationMinutes,
      'isActive': exam.isActive,
      'questions': exam.questions
          .map((q) => {
                'questionText': q.questionText,
                if (q.imageUrl != null) 'imageUrl': q.imageUrl,
                'options': q.options,
                'correctIndex': q.correctIndex,
              })
          .toList(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stream ujian
  static Stream<List<ExamData>> streamExams(String classCode) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('exams')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return ExamData(
                id: doc.id,
                classCode: code,
                title: data['title'] ?? '',
                durationMinutes: data['durationMinutes'] ?? 0,
                isActive: data['isActive'] ?? false,
                questions: (data['questions'] as List?)
                        ?.map((q) => ExamQuestion(
                              questionText: q['questionText'] ?? '',
                              imageUrl: q['imageUrl'],
                              options: List<String>.from(q['options'] ?? []),
                              correctIndex: q['correctIndex'] ?? 0,
                            ))
                        .toList() ??
                    [],
              );
            }).toList());
  }

  /// Ambil ujian by ID
  static Future<ExamData?> getExamById(String classCode, String examId) async {
    final code = classCode.toUpperCase();
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('exams')
        .doc(examId)
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return ExamData(
      id: doc.id,
      classCode: code,
      title: data['title'] ?? '',
      durationMinutes: data['durationMinutes'] ?? 0,
      isActive: data['isActive'] ?? false,
      questions: (data['questions'] as List?)
              ?.map((q) => ExamQuestion(
                    questionText: q['questionText'] ?? '',
                    imageUrl: q['imageUrl'],
                    options: List<String>.from(q['options'] ?? []),
                    correctIndex: q['correctIndex'] ?? 0,
                  ))
              .toList() ??
          [],
    );
  }

  /// Toggle status ujian
  static Future<void> toggleExamActive(String classCode, String examId) async {
    final code = classCode.toUpperCase();
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('exams')
        .doc(examId)
        .get();
    if (doc.exists) {
      await doc.reference.update({'isActive': !(doc['isActive'] ?? false)});
    }
  }

  /// Hapus ujian
  static Future<void> deleteExam(String classCode, String examId) async {
    final code = classCode.toUpperCase();
    await _db
        .collection('classes')
        .doc(code)
        .collection('exams')
        .doc(examId)
        .delete();

    // Hapus semua hasil ujian
    final results = await _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .where('examId', isEqualTo: examId)
        .get();
    for (var doc in results.docs) {
      await doc.reference.delete();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // HASIL UJIAN (EXAM RESULTS)
  // ═══════════════════════════════════════════════════════════════════════════

  /// Simpan hasil ujian
  static Future<void> saveExamResult(String classCode, ExamResult result) async {
    final code = classCode.toUpperCase();
    final docId = '${result.examId}_${result.studentId}';
    await _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .doc(docId)
        .set({
      'examId': result.examId,
      'studentId': result.studentId,
      'studentName': result.studentName,
      'score': result.score,
      'totalQuestions': result.totalQuestions,
      'submittedAt': Timestamp.fromDate(result.submittedAt),
      'cheatingDetected': result.cheatingDetected,
      'appSwitchCount': result.appSwitchCount,
    });
  }

  /// Cek apakah siswa sudah mengerjakan ujian
  static Future<bool> hasStudentTakenExam(
    String classCode,
    String examId,
    String studentId,
  ) async {
    final code = classCode.toUpperCase();
    final docId = '${examId}_$studentId';
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .doc(docId)
        .get();
    return doc.exists;
  }

  /// Ambil hasil ujian siswa
  static Future<ExamResult?> getExamResult(
    String classCode,
    String examId,
    String studentId,
  ) async {
    final code = classCode.toUpperCase();
    final docId = '${examId}_$studentId';
    final doc = await _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .doc(docId)
        .get();
    if (!doc.exists) return null;
    final data = doc.data()!;
    return ExamResult(
      examId: data['examId'] ?? '',
      studentId: data['studentId'] ?? '',
      studentName: data['studentName'] ?? '',
      score: data['score'] ?? 0,
      totalQuestions: data['totalQuestions'] ?? 0,
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      cheatingDetected: data['cheatingDetected'] ?? false,
      appSwitchCount: data['appSwitchCount'] ?? 0,
    );
  }

  /// Stream semua hasil ujian siswa di satu kelas
  static Stream<List<ExamResult>> streamStudentExamResults(String classCode, String studentId) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return ExamResult(
                examId: data['examId'] ?? '',
                studentId: data['studentId'] ?? '',
                studentName: data['studentName'] ?? '',
                score: data['score'] ?? 0,
                totalQuestions: data['totalQuestions'] ?? 0,
                submittedAt: (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
                cheatingDetected: data['cheatingDetected'] ?? false,
                appSwitchCount: data['appSwitchCount'] ?? 0,
              );
            }).toList());
  }

  /// Stream hasil ujian untuk satu ujian
  static Stream<List<ExamResult>> streamExamResults(String classCode, String examId) {
    final code = classCode.toUpperCase();
    return _db
        .collection('classes')
        .doc(code)
        .collection('examResults')
        .where('examId', isEqualTo: examId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              return ExamResult(
                examId: data['examId'] ?? '',
                studentId: data['studentId'] ?? '',
                studentName: data['studentName'] ?? '',
                score: data['score'] ?? 0,
                totalQuestions: data['totalQuestions'] ?? 0,
                submittedAt: (data['submittedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
                cheatingDetected: data['cheatingDetected'] ?? false,
                appSwitchCount: data['appSwitchCount'] ?? 0,
              );
            }).toList()
          ..sort((a, b) => b.score.compareTo(a.score)));
  }
}
