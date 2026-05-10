// lib/screens/customer_service_screen.dart

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/app_constants.dart';
import '../services/api_service.dart';

class CustomerServiceScreen extends StatefulWidget {
  const CustomerServiceScreen({super.key});

  @override
  State<CustomerServiceScreen> createState() => _CustomerServiceScreenState();
}

class _CustomerServiceScreenState extends State<CustomerServiceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _messageController = TextEditingController();
  bool _isSending = false;

  final List<_FaqItem> _faqs = [
    _FaqItem(
      question: 'Bagaimana cara bergabung ke kelas?',
      answer:
          'Minta kode kelas dari gurumu, lalu buka Dashboard → tekan tombol (+) → masukkan kode kelas → tekan Join.',
    ),
    _FaqItem(
      question: 'Saya lupa password, bagaimana cara reset?',
      answer:
          'Di halaman Login, belum tersedia fitur reset password. Silakan hubungi admin melalui menu Customer Service ini.',
    ),
    _FaqItem(
      question: 'Kenapa nilai ujian saya tidak muncul?',
      answer:
          'Pastikan kamu sudah menekan tombol "Kumpulkan" di akhir ujian. Jika sudah, coba refresh halaman atau hubungi guru kamu.',
    ),
    _FaqItem(
      question: 'Apakah data saya aman?',
      answer:
          'Ya! Semua data disimpan di Firebase dengan enkripsi. Data kamu tidak akan dibagikan ke pihak ketiga.',
    ),
    _FaqItem(
      question: 'Bagaimana cara guru membuat ujian?',
      answer:
          'Buka detail kelas → tab Ujian → tekan tombol Kelola Ujian → Buat Ujian. Isi judul, durasi, dan soal-soal.',
    ),
    _FaqItem(
      question: 'Sistem deteksi kecurangan itu bagaimana?',
      answer:
          'Aplikasi memantau jika kamu keluar dari layar ujian. Setiap kali kamu berpindah aplikasi saat ujian, itu akan tercatat dan dilaporkan ke guru.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Anda harus login terlebih dahulu.')));
      return;
    }

    setState(() {
      _isSending = true;
    });

    try {
      final ticketRef = FirebaseFirestore.instance.collection('support_tickets').doc(user.uid);
      
      // Update ticket meta
      await ticketRef.set({
        'uid': user.uid,
        'name': user.displayName ?? 'Anonim',
        'email': user.email ?? '',
        'status': 'open',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Add message
      await ticketRef.collection('messages').add({
        'text': text,
        'isFromSupport': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      _messageController.clear();
    } catch (e) {
      debugPrint('[CustomerService] Gagal kirim pesan ke Firestore: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim pesan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    final date = timestamp.toDate();
    return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _launchEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'support@qles.app',
      queryParameters: {'subject': 'Bantuan Q-Les'},
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka aplikasi email')),
      );
    }
  }

  Future<void> _launchWhatsApp() async {
    final uri = Uri.parse('https://wa.me/6281234567890?text=Halo+Q-Les+Support');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka WhatsApp')),
      );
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
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [kPrimaryColor, kPrimaryColor.withOpacity(0.7)],
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.support_agent, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Customer Service',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.black87)),
                Text('Q-Les Support',
                    style: TextStyle(fontSize: 11, color: Colors.grey)),
              ],
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: kPrimaryColor,
          indicatorWeight: 3,
          labelColor: kPrimaryColor,
          unselectedLabelColor: Colors.grey,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(icon: Icon(Icons.quiz_outlined, size: 18), text: 'FAQ'),
            Tab(icon: Icon(Icons.chat_bubble_outline, size: 18), text: 'Live Chat'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFaqTab(),
          _buildChatTab(),
        ],
      ),
    );
  }

  // ===== TAB FAQ =====
  Widget _buildFaqTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header kontak cepat
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [kPrimaryColor, kPrimaryColor.withOpacity(0.75)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: kPrimaryColor.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Butuh bantuan cepat?',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                const SizedBox(height: 4),
                Text('Hubungi kami langsung',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.8), fontSize: 12)),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _contactButton(
                        icon: Icons.email_outlined,
                        label: 'Email',
                        onTap: _launchEmail,
                        bgColor: Colors.white.withOpacity(0.2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _contactButton(
                        icon: Icons.chat,
                        label: 'WhatsApp',
                        onTap: _launchWhatsApp,
                        bgColor: Colors.white.withOpacity(0.2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _contactButton(
                        icon: Icons.chat_bubble_outline,
                        label: 'Live Chat',
                        onTap: () => _tabController.animateTo(1),
                        bgColor: Colors.white.withOpacity(0.2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          const Text('Pertanyaan yang Sering Diajukan',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.black87)),
          const SizedBox(height: 4),
          Text('Temukan jawaban di sini',
              style: TextStyle(color: Colors.grey[500], fontSize: 12)),
          const SizedBox(height: 12),

          ..._faqs.map((faq) => _buildFaqCard(faq)),
        ],
      ),
    );
  }

  Widget _contactButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color bgColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.4)),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }

  Widget _buildFaqCard(_FaqItem faq) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: kLightPurple,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.help_outline, color: kPrimaryColor, size: 18),
          ),
          title: Text(faq.question,
              style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.black87)),
          iconColor: kPrimaryColor,
          collapsedIconColor: Colors.grey,
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kLightPurple.withOpacity(0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(faq.answer,
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[700],
                      height: 1.5)),
            ),
          ],
        ),
      ),
    );
  }

  // ===== TAB LIVE CHAT =====
  Widget _buildChatTab() {
    return Column(
      children: [
        // Status bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: Colors.green[50],
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                    color: Colors.green, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              const Text('Support sedang online',
                  style: TextStyle(
                      color: Colors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.w500)),
              const Spacer(),
              GestureDetector(
                onTap: () async {
                  final result = await ApiService.ping();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(result, style: const TextStyle(fontSize: 13)),
                      duration: const Duration(seconds: 4),
                      backgroundColor:
                          result.startsWith('✅') ? Colors.green[700] : Colors.red[700],
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Text('Test Koneksi',
                      style: TextStyle(
                          color: Colors.blue[700], fontSize: 11, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),

        // Chat messages
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('support_tickets')
                .doc(FirebaseAuth.instance.currentUser?.uid ?? 'unknown')
                .collection('messages')
                .orderBy('createdAt', descending: false)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final docs = snapshot.data?.docs ?? [];
              
              // Jika kosong, tampilkan pesan selamat datang dummy
              if (docs.isEmpty) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _buildChatBubble(
                      text: 'Halo! Selamat datang di Customer Service Q-Les 👋\n\nAda yang bisa kami bantu?',
                      isFromSupport: true,
                      time: _formatTime(Timestamp.now()),
                    ),
                  ],
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index].data() as Map<String, dynamic>;
                  return _buildChatBubble(
                    text: data['text'] ?? '',
                    isFromSupport: data['isFromSupport'] ?? false,
                    time: _formatTime(data['createdAt'] as Timestamp?),
                  );
                },
              );
            },
          ),
        ),

        // Input area
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2))
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Tulis pesanmu...',
                    hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
                    filled: true,
                    fillColor: Colors.grey[100],
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _isSending ? null : _sendMessage,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _isSending ? Colors.grey[300] : kPrimaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: _isSending
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.send_rounded,
                          color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatBubble({required String text, required bool isFromSupport, required String time}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
            isFromSupport ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (isFromSupport) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: kLightPurple,
              child: Icon(Icons.support_agent, size: 16, color: kPrimaryColor),
            ),
            const SizedBox(width: 8),
          ],
          Column(
            crossAxisAlignment:
                isFromSupport ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.68,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isFromSupport ? Colors.white : kPrimaryColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isFromSupport ? 4 : 16),
                    bottomRight: Radius.circular(isFromSupport ? 16 : 4),
                  ),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 4,
                        offset: const Offset(0, 2))
                  ],
                ),
                child: Text(
                  text,
                  style: TextStyle(
                      fontSize: 13,
                      color: isFromSupport ? Colors.black87 : Colors.white,
                      height: 1.5),
                ),
              ),
              const SizedBox(height: 4),
              Text(time,
                  style: TextStyle(fontSize: 10, color: Colors.grey[400])),
            ],
          ),
          if (!isFromSupport) const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _FaqItem {
  final String question;
  final String answer;
  _FaqItem({required this.question, required this.answer});
}
