// lib/services/class_service.dart
// Menangani semua operasi kelas berbasis Firestore agar bisa diakses lintas HP

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../data/class_manager.dart';

class ClassService {
  static final _db = FirebaseFirestore.instance;

  // ================================================================
  //   GURU — Buat kelas baru (simpan ke Firestore)
  // ================================================================
  static Future<void> createClass({
    required String name,
    required String code,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Tidak login');

    await _db.collection('classes').doc(code).set({
      'name': name,
      'code': code,
      'teacherUid': user.uid,
      'teacherName': user.displayName ?? 'Teacher',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // Sinkronisasi ke in-memory agar langsung tampil di UI
    final newClass = ClassData(
      name: name,
      code: code,
      teacherUid: user.uid,
    );
    ClassManager.addClass(newClass);
  }

  // ================================================================
  //   GURU — Ambil semua kelas milik guru yang login
  // ================================================================
  static Future<List<ClassData>> fetchTeacherClasses() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    final snap = await _db
        .collection('classes')
        .where('teacherUid', isEqualTo: user.uid)
        .get();

    final classes = snap.docs.map((doc) {
      final d = doc.data();
      return ClassData(
        name: d['name'] ?? '',
        code: d['code'] ?? '',
        teacherUid: d['teacherUid'] ?? '',
      );
    }).toList();

    // Sinkronisasi ke in-memory
    for (final cls in classes) {
      if (!ClassManager.allCreatedClasses.any((c) => c.code == cls.code)) {
        ClassManager.allCreatedClasses.add(cls);
      }
    }

    return classes;
  }

  // ================================================================
  //   GURU — Hapus kelas dari Firestore
  // ================================================================
  static Future<void> deleteClass(String code) async {
    await _db.collection('classes').doc(code).delete();
    // Hapus juga dari in-memory
    ClassManager.deleteClass(code);
  }

  // ================================================================
  //   MURID — Join kelas via kode (validasi + simpan ke Firestore)
  // ================================================================
  static Future<ClassData> joinClass(String code) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Tidak login');

    final upperCode = code.trim().toUpperCase();

    // 1. Cek apakah kelas ada di Firestore
    final classDoc = await _db.collection('classes').doc(upperCode).get();
    if (!classDoc.exists) {
      throw Exception('Kode kelas "$upperCode" tidak ditemukan.');
    }

    final data = classDoc.data()!;

    // 2. Cek apakah sudah bergabung
    final memberDoc = await _db
        .collection('classes')
        .doc(upperCode)
        .collection('members')
        .doc(user.uid)
        .get();

    if (memberDoc.exists) {
      throw Exception('Kamu sudah bergabung di kelas ini!');
    }

    // 3. Tambahkan murid ke sub-koleksi members
    await _db
        .collection('classes')
        .doc(upperCode)
        .collection('members')
        .doc(user.uid)
        .set({
      'uid': user.uid,
      'name': user.displayName ?? 'Student',
      'joinedAt': FieldValue.serverTimestamp(),
    });

    // 4. Catat kode kelas di dokumen user (agar mudah di-query)
    await _db.collection('users').doc(user.uid).set({
      'joinedClasses': FieldValue.arrayUnion([upperCode]),
    }, SetOptions(merge: true));

    final classData = ClassData(
      name: data['name'] ?? '',
      code: data['code'] ?? upperCode,
      teacherUid: data['teacherUid'] ?? '',
    );

    // Sinkronisasi ke in-memory
    if (!ClassManager.allCreatedClasses.any((c) => c.code == upperCode)) {
      ClassManager.allCreatedClasses.add(classData);
    }
    if (!ClassManager.studentJoinedClassCodes.contains(upperCode)) {
      ClassManager.studentJoinedClassCodes.add(upperCode);
    }

    return classData;
  }

  // ================================================================
  //   MURID — Ambil semua kelas yang sudah diikuti dari Firestore
  // ================================================================
  static Future<List<ClassData>> fetchStudentJoinedClasses() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return [];

    // Ambil daftar kode kelas dari dokumen user
    final userDoc = await _db.collection('users').doc(user.uid).get();
    if (!userDoc.exists) return [];

    final joinedCodes = List<String>.from(userDoc.data()?['joinedClasses'] ?? []);
    if (joinedCodes.isEmpty) return [];

    // Ambil detail tiap kelas
    final classes = <ClassData>[];
    for (final code in joinedCodes) {
      final classDoc = await _db.collection('classes').doc(code).get();
      if (classDoc.exists) {
        final d = classDoc.data()!;
        final classData = ClassData(
          name: d['name'] ?? '',
          code: d['code'] ?? code,
          teacherUid: d['teacherUid'] ?? '',
        );
        classes.add(classData);

        // Sinkronisasi ke in-memory
        if (!ClassManager.allCreatedClasses.any((c) => c.code == code)) {
          ClassManager.allCreatedClasses.add(classData);
        }
      }
    }

    // Update in-memory joined codes
    ClassManager.studentJoinedClassCodes.clear();
    ClassManager.studentJoinedClassCodes.addAll(joinedCodes);

    return classes;
  }
}
