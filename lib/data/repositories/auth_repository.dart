import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._auth, this._fs);
  final FirebaseAuth _auth;
  final FirebaseFirestore _fs;

  Stream<User?> authChanges() => _auth.authStateChanges();

  Future<void> signIn(String email, String password) async {
    final c = await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
    await _ensureProfile(c.user);
  }

  Future<void> register(String name, String email, String password) async {
    final c = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    await c.user?.updateDisplayName(name.trim());
    await _ensureProfile(c.user, name: name.trim());
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Profil w `users/{uid}` pozwala znaleźć użytkownika po e-mailu przy dodawaniu do spiżarni.
  Future<void> _ensureProfile(User? u, {String? name}) async {
    if (u == null) return;
    try {
      final email = (u.email ?? '').toLowerCase();
      await _fs.collection('users').doc(u.uid).set({
        'email': email,
        'displayName': name ?? u.displayName ?? email,
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 5));
    } catch (_) {
      // brak profilu nie blokuje logowania
    }
  }
}

String authErrorMessage(Object e) {
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'invalid-email':
        return 'Niepoprawny adres e-mail.';
      case 'user-disabled':
        return 'To konto zostało wyłączone.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Nieprawidłowy e-mail lub hasło.';
      case 'email-already-in-use':
        return 'Konto z tym adresem e-mail już istnieje.';
      case 'weak-password':
        return 'Hasło jest za słabe (minimum 6 znaków).';
      case 'network-request-failed':
        return 'Brak połączenia z internetem.';
      case 'too-many-requests':
        return 'Zbyt wiele prób. Spróbuj ponownie za chwilę.';
      case 'operation-not-allowed':
        return 'Logowanie e-mailem nie jest włączone w Firebase (Authentication → Sign-in method).';
    }
    return 'Błąd logowania (${e.code}).';
  }
  return 'Coś poszło nie tak: $e';
}
