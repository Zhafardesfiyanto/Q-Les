import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final GoogleSignIn _googleSignIn = GoogleSignIn();

  static Future<void> logout() async {
    try {
      // logout google jika ada
      await _googleSignIn.signOut();

      // logout firebase
      await _auth.signOut();
    } catch (e) {
      rethrow;
    }
  }
}
