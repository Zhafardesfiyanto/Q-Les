// lib/services/api_service.dart
//
// Service utama untuk komunikasi Flutter → Laravel Backend
// Arsitektur:
//   1. User login via Firebase (Google/Email)
//   2. ID Token Firebase dikirim ke Laravel → dapat Sanctum Token
//   3. Semua request berikutnya pakai Sanctum Token di header Authorization
//

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  // ─── Ganti sesuai kondisi ──────────────────────────────────────────────────
  // Untuk emulator Android: 10.0.2.2:8000
  // Untuk HP fisik         : IP PC kamu (hasil ipconfig)
  static const String _baseUrl =
      'https://backend-production-abcd.up.railway.app/api';
  static String get baseUrl => _baseUrl;
  // ──────────────────────────────────────────────────────────────────────────

  static const String _tokenKey = 'laravel_sanctum_token';

  // ================================================================
  //   TOKEN MANAGEMENT
  // ================================================================

  /// Simpan Sanctum token ke local storage
  static Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  /// Ambil Sanctum token dari local storage
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Hapus token (saat logout)
  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  /// Pastikan sudah punya Sanctum token — jika belum atau expired, ambil sekarang
  static Future<void> ensureAuthenticated() async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      await loginWithFirebase();
    }
    // Token ada — akan di-validasi saat request; jika 401 akan auto-retry di sendSupportMessage
  }

  /// Header default dengan Authorization token
  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // ================================================================
  //   FIREBASE → LARAVEL LOGIN
  //   Alur: login Firebase → ambil ID Token → kirim ke Laravel
  //         → terima Sanctum Token → simpan lokal
  // ================================================================

  /// Login ke Laravel menggunakan Firebase ID Token
  /// Dipanggil setelah user berhasil login via Firebase (Google/Email)
  static Future<Map<String, dynamic>> loginWithFirebase() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Belum login ke Firebase');

    // Ambil ID Token dari Firebase (expired otomatis di-refresh)
    final idToken = await user.getIdToken(true);

    final response = await http
        .post(
          Uri.parse('$_baseUrl/auth/firebase-login'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'id_token': idToken}),
        )
        .timeout(const Duration(seconds: 5)); // singkat — jalan di background

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200 && data['success'] == true) {
      // Simpan Sanctum token untuk request berikutnya
      await _saveToken(data['token']);
      debugPrint('[ApiService] ✅ Sanctum token disimpan');
      return data;
    } else {
      throw Exception(data['message'] ?? 'Login ke Laravel gagal');
    }
  }

  /// Logout dari Laravel (hapus Sanctum token di server + lokal)
  static Future<void> logout() async {
    try {
      final headers = await _authHeaders();
      await http
          .post(Uri.parse('$_baseUrl/auth/logout'), headers: headers)
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('[ApiService] Logout error (diabaikan): $e');
    } finally {
      await clearToken();
    }
  }

  // ================================================================
  //   PROFILE
  // ================================================================

  /// Ambil profil user yang sedang login dari Laravel
  static Future<Map<String, dynamic>> getProfile() async {
    final headers = await _authHeaders();
    final response = await http
        .get(Uri.parse('$_baseUrl/auth/profile'), headers: headers)
        .timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200) return data['user'];
    throw Exception(data['message'] ?? 'Gagal ambil profil');
  }

  // ================================================================
  //   CLASS MANAGEMENT
  // ================================================================

  /// Buat kelas baru (Guru)
  static Future<Map<String, dynamic>> createClass({
    required String name,
    required String code,
  }) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
          Uri.parse('$_baseUrl/classes'),
          headers: headers,
          body: jsonEncode({'name': name, 'code': code}),
        )
        .timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw Exception(data['message'] ?? 'Gagal membuat kelas');
  }

  /// Join kelas (Murid)
  static Future<Map<String, dynamic>> joinClass(String code) async {
    final headers = await _authHeaders();
    final response = await http
        .post(
          Uri.parse('$_baseUrl/classes/join'),
          headers: headers,
          body: jsonEncode({'code': code}),
        )
        .timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 || response.statusCode == 201) return data;
    throw Exception(data['message'] ?? 'Gagal bergabung kelas');
  }

  // ================================================================
  //   UJIAN & ANTI-KECURANGAN
  // ================================================================

  /// Kirim laporan kecurangan ke Laravel (dicatat di DB Laravel)
  static Future<void> reportViolation({
    required String examId,
    required int switchCount,
  }) async {
    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_baseUrl/exams/report-violation'),
            headers: headers,
            body: jsonEncode({'exam_id': examId, 'switch_count': switchCount}),
          )
          .timeout(const Duration(seconds: 10));
      debugPrint('[ApiService] ✅ Laporan kecurangan terkirim');
    } catch (e) {
      debugPrint('[ApiService] ⚠️ Gagal kirim laporan kecurangan: $e');
      // Tidak throw — jangan blok flow submit ujian
    }
  }

  /// Submit hasil ujian ke Laravel
  static Future<void> submitExam({
    required String examId,
    required int score,
    required int totalQuestions,
    required bool cheatingDetected,
    required int appSwitchCount,
  }) async {
    try {
      final headers = await _authHeaders();
      await http
          .post(
            Uri.parse('$_baseUrl/exams/submit'),
            headers: headers,
            body: jsonEncode({
              'exam_id': examId,
              'score': score,
              'total_questions': totalQuestions,
              'cheating_detected': cheatingDetected,
              'app_switch_count': appSwitchCount,
            }),
          )
          .timeout(const Duration(seconds: 10));
      debugPrint('[ApiService] ✅ Hasil ujian terkirim ke Laravel');
    } catch (e) {
      debugPrint('[ApiService] ⚠️ Gagal kirim hasil ujian: $e');
    }
  }

  // ================================================================
  //   CUSTOMER SERVICE — SUPPORT TICKETS
  // ================================================================

  /// Kirim pesan ke CS (simpan ke tabel support_tickets di Laravel)
  static Future<Map<String, dynamic>> sendSupportMessage({
    required String subject,
    required String message,
  }) async {
    // Coba kirim, jika 401 → re-login → coba sekali lagi
    for (int attempt = 0; attempt < 2; attempt++) {
      final headers = await _authHeaders();
      final response = await http
          .post(
            Uri.parse('$_baseUrl/support/send'),
            headers: headers,
            body: jsonEncode({'subject': subject, 'message': message}),
          )
          .timeout(const Duration(seconds: 15));

      debugPrint(
        '[ApiService] POST /support/send → HTTP ${response.statusCode}',
      );
      debugPrint('[ApiService] Response body: ${response.body}');

      // Token expired atau invalid — re-login dan coba lagi
      if (response.statusCode == 401 && attempt == 0) {
        debugPrint('[ApiService] ⚠️ Token 401, re-login Firebase...');
        await clearToken();
        await loginWithFirebase();
        continue; // ulang loop
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode == 201 || response.statusCode == 200) return data;
      throw Exception(
        'HTTP ${response.statusCode}: ${data['message'] ?? response.body}',
      );
    }
    throw Exception('Gagal mengirim pesan setelah 2 percobaan');
  }

  /// Ambil riwayat tiket milik user yang login
  static Future<List<Map<String, dynamic>>> getMyTickets() async {
    final headers = await _authHeaders();
    final response = await http
        .get(Uri.parse('$_baseUrl/support/my-tickets'), headers: headers)
        .timeout(const Duration(seconds: 10));

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(data['tickets'] ?? []);
    }
    throw Exception(data['message'] ?? 'Gagal ambil tiket');
  }

  // ================================================================
  //   HELPER: CEK APAKAH SUDAH TERHUBUNG KE LARAVEL
  // ================================================================
  static Future<bool> isConnected() async {
    try {
      final token = await getToken();
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ================================================================
  //   HELPER: PING SERVER (tanpa auth)
  // ================================================================
  /// Cek apakah server Laravel bisa dicapai dari HP
  static Future<String> ping() async {
    try {
      final response = await http
          .get(Uri.parse('$_baseUrl/ping'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return '✅ Server online: ${data['time']}';
      }
      return '⚠️ Server merespons HTTP ${response.statusCode}';
    } catch (e) {
      return '❌ Server tidak bisa dicapai: $e';
    }
  }
}
