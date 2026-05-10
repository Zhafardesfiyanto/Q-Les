// lib/data/class_data.dart

class ClassData {
  final String code;
  final String name;
  final String teacherUid;
  final int questionCount; // Jumlah soal dalam kelas

  ClassData({
    required this.code,
    required this.name,
    required this.teacherUid,
    this.questionCount = 0,
  });

  // Factory untuk membuat ClassData dari Firestore Map
  factory ClassData.fromMap(Map<String, dynamic> data) {
    return ClassData(
      code: data['code'] ?? '',
      name: data['name'] ?? 'Unknown Class',
      teacherUid: data['teacherUid'] ?? '',
      questionCount: data['questionCount'] ?? 0,
    );
  }
}