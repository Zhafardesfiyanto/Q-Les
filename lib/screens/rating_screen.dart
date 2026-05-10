// lib/screens/rating_screen.dart

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/app_constants.dart';

class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key});

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen>
    with TickerProviderStateMixin {
  int _selectedRating = 0;
  int _hoveredRating = 0;
  final TextEditingController _reviewController = TextEditingController();
  bool _isSubmitting = false;
  bool _alreadyRated = false;
  bool _submitted = false;

  // Aspek tambahan
  final Map<String, bool> _selectedTags = {
    'Mudah digunakan': false,
    'Desain menarik': false,
    'Fitur lengkap': false,
    'Ujian online bagus': false,
    'Perlu perbaikan': false,
    'Lambat': false,
    'Berguna untuk belajar': false,
    'Sistem deteksi kecurangan efektif': false,
  };

  late AnimationController _starAnimController;
  late AnimationController _successAnimController;

  @override
  void initState() {
    super.initState();
    _starAnimController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _successAnimController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _checkIfAlreadyRated();
  }

  @override
  void dispose() {
    _starAnimController.dispose();
    _successAnimController.dispose();
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _checkIfAlreadyRated() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('app_ratings')
        .doc(user.uid)
        .get();

    if (doc.exists && mounted) {
      final data = doc.data()!;
      setState(() {
        _alreadyRated = true;
        _selectedRating = (data['rating'] as num?)?.toInt() ?? 0;
        _reviewController.text = data['review'] ?? '';
        final savedTags = List<String>.from(data['tags'] ?? []);
        for (final tag in savedTags) {
          if (_selectedTags.containsKey(tag)) {
            _selectedTags[tag] = true;
          }
        }
      });
    }
  }

  Future<void> _submitRating() async {
    if (_selectedRating == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pilih bintang terlebih dahulu!'),
          backgroundColor: Colors.orange[700],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => _isSubmitting = true);

    final selectedTagsList =
        _selectedTags.entries.where((e) => e.value).map((e) => e.key).toList();

    try {
      await FirebaseFirestore.instance
          .collection('app_ratings')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'name': user.displayName ?? 'Pengguna',
        'rating': _selectedRating,
        'review': _reviewController.text.trim(),
        'tags': selectedTagsList,
        'submittedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        setState(() {
          _submitted = true;
          _alreadyRated = true;
        });
        _successAnimController.forward();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengirim rating: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _ratingLabel() {
    final r = _hoveredRating > 0 ? _hoveredRating : _selectedRating;
    switch (r) {
      case 1:
        return 'Sangat Buruk 😞';
      case 2:
        return 'Buruk 😕';
      case 3:
        return 'Cukup 😐';
      case 4:
        return 'Bagus 😊';
      case 5:
        return 'Sangat Bagus! 🤩';
      default:
        return 'Tap bintang untuk memberi nilai';
    }
  }

  Color _ratingColor() {
    final r = _hoveredRating > 0 ? _hoveredRating : _selectedRating;
    switch (r) {
      case 1:
      case 2:
        return Colors.red;
      case 3:
        return Colors.orange;
      case 4:
        return Colors.amber[700]!;
      case 5:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black54),
        title: const Text(
          'Beri Rating',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Colors.black87),
        ),
      ),
      body: _submitted ? _buildSuccessView() : _buildRatingForm(),
    );
  }

  Widget _buildSuccessView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (context, value, child) => Transform.scale(
                scale: value,
                child: child,
              ),
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.amber[400]!, Colors.amber[600]!],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: Colors.amber.withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 4),
                  ],
                ),
                child: const Icon(Icons.star_rounded,
                    color: Colors.white, size: 56),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Terima Kasih! 🎉',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 24,
                  color: Colors.black87),
            ),
            const SizedBox(height: 10),
            Text(
              'Rating kamu sangat membantu kami\nuntuk terus berkembang.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[600], fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 30),
            // Tampilkan bintang yang dipilih
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                5,
                (i) => Icon(
                  i < _selectedRating ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: i < _selectedRating ? Colors.amber : Colors.grey[300],
                  size: 32,
                ),
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: kPrimaryColor),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text('Kembali',
                    style: TextStyle(
                        color: kPrimaryColor, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [kPrimaryColor, kPrimaryColor.withOpacity(0.75)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                    color: kPrimaryColor.withOpacity(0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6))
              ],
            ),
            child: Column(
              children: [
                const Icon(Icons.star_rate_rounded,
                    color: Colors.amber, size: 48),
                const SizedBox(height: 10),
                const Text(
                  'Bagaimana pengalaman kamu\nmenggunakan Q-Les?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      height: 1.4),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pendapatmu sangat berarti bagi kami!',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.8), fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Bintang Rating
          Container(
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
              children: [
                const Text('Nilai Aplikasi',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black87)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final starIndex = i + 1;
                    final isActive = starIndex <=
                        (_hoveredRating > 0 ? _hoveredRating : _selectedRating);
                    return GestureDetector(
                      onTap: () {
                        setState(() => _selectedRating = starIndex);
                        _starAnimController.forward(from: 0);
                      },
                      onPanUpdate: (_) {},
                      child: MouseRegion(
                        onEnter: (_) =>
                            setState(() => _hoveredRating = starIndex),
                        onExit: (_) =>
                            setState(() => _hoveredRating = 0),
                        child: AnimatedScale(
                          scale: isActive ? 1.15 : 1.0,
                          duration: const Duration(milliseconds: 150),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              isActive
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color:
                                  isActive ? Colors.amber : Colors.grey[300],
                              size: 44,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    _ratingLabel(),
                    key: ValueKey(_hoveredRating > 0
                        ? _hoveredRating
                        : _selectedRating),
                    style: TextStyle(
                        color: _ratingColor(),
                        fontWeight: FontWeight.w600,
                        fontSize: 14),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Tag pilihan
          Container(
            padding: const EdgeInsets.all(16),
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
                const Text('Apa yang kamu rasakan?',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black87)),
                const SizedBox(height: 4),
                Text('Pilih semua yang sesuai',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _selectedTags.entries.map((entry) {
                    final isSelected = entry.value;
                    return GestureDetector(
                      onTap: () => setState(() =>
                          _selectedTags[entry.key] = !_selectedTags[entry.key]!),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: isSelected ? kPrimaryColor : Colors.grey[100],
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? kPrimaryColor
                                : Colors.grey[300]!,
                          ),
                        ),
                        child: Text(
                          entry.key,
                          style: TextStyle(
                              fontSize: 12,
                              color: isSelected ? Colors.white : Colors.grey[700],
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Kolom ulasan
          Container(
            padding: const EdgeInsets.all(16),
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
                const Text('Tulis Ulasanmu (Opsional)',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.black87)),
                const SizedBox(height: 12),
                TextField(
                  controller: _reviewController,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: InputDecoration(
                    hintText:
                        'Ceritakan pengalamanmu menggunakan Q-Les...',
                    hintStyle:
                        TextStyle(color: Colors.grey[400], fontSize: 13),
                    filled: true,
                    fillColor: Colors.grey[50],
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[200]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[200]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: kPrimaryColor, width: 2),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Tombol kirim
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitRating,
              style: ElevatedButton.styleFrom(
                backgroundColor: kPrimaryColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 3),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.star_rounded,
                            color: Colors.amber, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          _alreadyRated ? 'Perbarui Rating' : 'Kirim Rating',
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                      ],
                    ),
            ),
          ),

          if (_alreadyRated) ...[
            const SizedBox(height: 12),
            Center(
              child: Text(
                '✅ Kamu sudah pernah memberikan rating sebelumnya',
                style: TextStyle(color: Colors.grey[500], fontSize: 12),
              ),
            ),
          ],

          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
