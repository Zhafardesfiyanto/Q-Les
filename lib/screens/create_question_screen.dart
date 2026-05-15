// lib/screens/create_question_screen.dart

import 'package:flutter/material.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

import '../utils/app_constants.dart'; 
import '../data/class_manager.dart';
import '../services/firestore_service.dart';

// --- MODEL DATA UNTUK SATU SOAL (tetap lokal untuk state form) ---
// Model ini adalah local state, BUKAN model data untuk disave ke DB/Manager
class QuestionModel {
  TextEditingController titleController;
  TextEditingController questionController;
  List<TextEditingController> optionControllers;
  List<bool> isCorrect;
  File? imageFile;

  QuestionModel()
      : titleController = TextEditingController(text: 'Question Title'), 
        questionController = TextEditingController(),
        optionControllers = [
            TextEditingController(text: 'Option A'), 
            TextEditingController(text: 'Option B'),
            TextEditingController(text: 'Option C'),
            TextEditingController(text: 'Option D'),
          ],
        isCorrect = [false, false, false, false],
        imageFile = null;

  void dispose() {
    titleController.dispose();
    questionController.dispose();
    for (var c in optionControllers) {
      c.dispose();
    }
  }
}
// --- AKHIR MODEL DATA LOKAL ---

class CreateQuestionScreen extends StatefulWidget {
  final String classCode; 
  const CreateQuestionScreen({super.key, required this.classCode});

  @override
  State<CreateQuestionScreen> createState() => _CreateQuestionScreenState();
}

class _CreateQuestionScreenState extends State<CreateQuestionScreen> {
  final List<QuestionModel> _questions = [];
  final ImagePicker _picker = ImagePicker(); 
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _addQuestion();
  }

  @override
  void dispose() {
    for (var q in _questions) {
      q.dispose();
    }
    super.dispose();
  }
  
  void _addQuestion() {
    setState(() {
      _questions.add(QuestionModel());
    });
  }

  void _removeQuestion(int index) {
    setState(() {
      if (_questions.length > 1) { 
        _questions[index].dispose();
        _questions.removeAt(index);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Minimal harus ada satu soal!'), backgroundColor: Colors.orange),
        );
      }
    });
  }
  
  void _addOption(QuestionModel qModel) {
    setState(() {
      final newController = TextEditingController(text: 'New Option');
      qModel.optionControllers.add(newController);
      qModel.isCorrect.add(false);
    });
  }

  void _removeOption(QuestionModel qModel, int index) {
    setState(() {
      if (qModel.optionControllers.length > 2) { 
        qModel.optionControllers[index].dispose();
        qModel.optionControllers.removeAt(index);
        qModel.isCorrect.removeAt(index);
      }
    });
  }
  
  Future<void> _pickImage(QuestionModel qModel) async {
    final source = await showDialog<ImageSource>(
        context: context,
        builder: (context) => AlertDialog(
            title: const Text("Pilih Sumber Gambar"),
            actions: [
                TextButton(onPressed: () => Navigator.pop(context, ImageSource.camera), child: const Text("Kamera")),
                TextButton(onPressed: () => Navigator.pop(context, ImageSource.gallery), child: const Text("Galeri")),
            ],
        ),
    );

    if (source != null) {
      final pickedFile = await _picker.pickImage(source: source, imageQuality: 50);

      if (pickedFile != null) {
        // Safe context check after async operation
        if (!mounted) return; 
        
        setState(() {
          qModel.imageFile = File(pickedFile.path); 
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gambar berhasil dimuat!')),
        );
      }
    }
  }

  // --- LOGIC SIMPAN KE FIRESTORE ---
  Future<void> _saveAllQuestions() async {
    // Validasi dasar
    if (_questions.any((q) => q.titleController.text.isEmpty || q.questionController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Judul dan Pertanyaan wajib diisi untuk semua soal!'), backgroundColor: Colors.red),
      );
      return;
    }
    
    setState(() => _isSaving = true);
    
    try {
      for (int i = 0; i < _questions.length; i++) {
        final q = _questions[i];
        
        String? imageUrl;
        if (q.imageFile != null) {
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('quiz_images')
              .child('${DateTime.now().millisecondsSinceEpoch}_$i.jpg');
          await storageRef.putFile(q.imageFile!);
          imageUrl = await storageRef.getDownloadURL();
        }

        final List<QuestionOption> options = q.optionControllers.asMap().entries.map((optEntry) {
            return QuestionOption(
                text: optEntry.value.text,
                isCorrect: q.isCorrect[optEntry.key],
            );
        }).toList();

        final questionData = QuizQuestionData(
            classCode: widget.classCode,
            title: q.titleController.text,
            questionText: q.questionController.text,
            imageUrl: imageUrl,
            options: options,
        );
        
        await FirestoreService.addQuestion(questionData);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_questions.length} soal berhasil disimpan ke kelas ${widget.classCode}!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, 'success');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan soal: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // --- WIDGET DINAMIS UNTUK SATU SOAL ---
  Widget _buildQuestionForm(QuestionModel qModel, int index) {
    
    Widget formContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Answer Options', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 12),
        
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: qModel.optionControllers.length,
          itemBuilder: (context, optIndex) {
            final optionChar = String.fromCharCode('A'.codeUnitAt(0) + optIndex);
            
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Row(
                children: [
                  Container(width: 25, alignment: Alignment.center, child: Text('$optionChar.', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700]))),
                  const SizedBox(width: 8),
                  
                  // Menggunakan TextFormField sebagai pengganti CustomTextField
                  Expanded(
                    child: TextFormField(
                      controller: qModel.optionControllers[optIndex],
                      decoration: InputDecoration(
                        hintText: 'Option $optionChar',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                      keyboardType: TextInputType.text,
                    ),
                  ),
                  
                  IconButton(
                    icon: Icon(qModel.isCorrect[optIndex] ? Icons.check_box : Icons.check_box_outline_blank, color: qModel.isCorrect[optIndex] ? Colors.green : Colors.grey[400]),
                    onPressed: () { setState(() => qModel.isCorrect[optIndex] = !qModel.isCorrect[optIndex]); },
                    tooltip: 'Mark as correct answer',
                  ),
                  
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: Colors.red[400], size: 20),
                    onPressed: () => _removeOption(qModel, optIndex),
                    tooltip: 'Remove option',
                  ),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _addOption(qModel),
            icon: const Icon(Icons.add, color: kPrimaryColor),
            label: const Text('+ Add Option', style: TextStyle(color: kPrimaryColor, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Tap the icon to mark correct answer(s)', style: TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
    
    // --- KARTU SOAL UTAMA ---
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.grey.shade300)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Soal (Question 1, Question 2, dst) dan Tombol Hapus
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Question ${index + 1}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kPrimaryColor)),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: Colors.red[400]),
                    onPressed: () => _removeQuestion(index),
                    tooltip: 'Remove Question',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // TITLE QUESTION
              const Text('Title', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              // Menggunakan TextFormField sebagai pengganti CustomTextField
              TextFormField(
                controller: qModel.titleController,
                decoration: InputDecoration(
                  hintText: 'e.g., Question for Quiz ${index + 1}',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
              ),
              const SizedBox(height: 24),

              // Pertanyaan (Text Area)
              const Text('Question', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Container(
                height: 120,
                decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(10), color: Colors.white),
                child: TextFormField(
                  controller: qModel.questionController,
                  decoration: const InputDecoration(
                    hintText: 'Enter your question here',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  ),
                  keyboardType: TextInputType.multiline,
                  maxLines: null,
                ),
              ),
              const SizedBox(height: 16),

              // Upload Gambar (Menampilkan File jika sudah dipilih)
              qModel.imageFile != null
                  ? Container(
                      height: 150,
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        image: DecorationImage(
                          image: FileImage(qModel.imageFile!), 
                          fit: BoxFit.cover,
                        ),
                      ),
                      child: Align(
                        alignment: Alignment.topRight,
                        child: IconButton(
                          icon: const Icon(Icons.cancel, color: Colors.red, size: 30),
                          onPressed: () {
                            setState(() {
                              qModel.imageFile = null; // Hapus gambar
                            });
                          },
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 24.0),
                      child: DottedBorder(
                          borderType: BorderType.RRect,
                          radius: const Radius.circular(10),
                          padding: EdgeInsets.zero,
                          color: Colors.grey.shade400,
                          strokeWidth: 1.5,
                          dashPattern: const [8, 4], 
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.white),
                            child: TextButton.icon(
                              onPressed: () => _pickImage(qModel), 
                              icon: const Icon(Icons.cloud_upload_outlined, color: Colors.grey, size: 24),
                              label: const Text('Upload Image (Optional)', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600)),
                            ),
                          ),
                      ),
                    ),

              // Konten Form Khusus (Pilihan Ganda)
              formContent,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('Create Question', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black54),
      ),
      body: Stack(
        children: [
          // Scrollable Content (Daftar Soal)
          SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Render semua soal yang ada
                ..._questions.asMap().entries.map((entry) {
                  return _buildQuestionForm(entry.value, entry.key);
                }),
                
                // Tombol + Add Another Question
                Align(
                  alignment: Alignment.centerLeft,
                  child: DottedBorder(
                    borderType: BorderType.RRect,
                    radius: const Radius.circular(10),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    color: kPrimaryColor,
                    strokeWidth: 1,
                    dashPattern: const [6, 4], 
                    child: SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: _addQuestion, 
                        icon: const Icon(Icons.add, color: kPrimaryColor),
                        label: const Text('+ Add Another Question', style: TextStyle(color: kPrimaryColor, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ),
                
                const SizedBox(height: 120),
              ],
            ),
          ),
          
          // Floating Save Button (Tombol Simpan)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveAllQuestions,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPrimaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white))
                      : Text(
                          'Save ${_questions.length} Questions',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}