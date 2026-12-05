import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Konto istnieje, ale adres e-mail nie został jeszcze potwierdzony.
class EmailNotVerifiedException implements Exception {
  EmailNotVerifiedException(this.email);
  final String email;
}

class AuthRepository {
  AuthRepository(this._auth, this._fs);
  final FirebaseAuth _auth;
  final FirebaseFirestore _fs;

  Stream<User?> authChanges() => _auth.authStateChanges();

  /// Logowanie możliwe tylko po potwierdzeniu adresu e-mail.
  /// Niepotwierdzony użytkownik jest od razu wylogowywany.
  Future<void> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
    final user = await _freshUser(cred.user);
    if (user == null) return;
    if (!user.emailVerified) {
      await _auth.signOut();
      throw EmailNotVerifiedException(email.trim());
    }
    await _ensureProfile(user);
  }

  /// Zakłada konto, wysyła link potwierdzający i wylogowuje.
  /// Zalogować się można dopiero po kliknięciu linku w e-mailu.
  Future<void> register(String name, String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password);
    try {
      await cred.user?.updateDisplayName(name.trim());
      await _auth.setLanguageCode('pl');
      await cred.user?.sendEmailVerification();
    } finally {
      await _auth.signOut();
    }
  }

  /// Ponowne wysłanie linku (użytkownik podaje e-mail i hasło na ekranie logowania).
  /// true = wysłano nowy link i wylogowano; false = adres był już potwierdzony
  /// (użytkownik jest wtedy zalogowany).
  Future<bool> resendVerification(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(), password: password);
    final user = await _freshUser(cred.user);
    if (user == null) return false;
    if (user.emailVerified) {
      await _ensureProfile(user);
      return false;
    }
    try {
      await _auth.setLanguageCode('pl');
      await user.sendEmailVerification();
    } finally {
      await _auth.signOut();
    }
    return true;
  }

  /// Dla zalogowanego, ale niepotwierdzonego użytkownika (np. stare konto).
  Future<void> sendVerificationToCurrent() async {
    final u = _auth.currentUser;
    if (u == null) return;
    await _auth.setLanguageCode('pl');
    await u.sendEmailVerification();
  }

  /// Odświeża dane użytkownika. true = adres potwierdzony.
  Future<bool> refreshCurrentUser() async {
    final fresh = await _freshUser(_auth.currentUser);
    if (fresh != null && fresh.emailVerified) {
      await _ensureProfile(fresh);
      return true;
    }
    return false;
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Pobiera aktualny stan konta i, jeśli adres jest potwierdzony,
  /// odświeża token (reguły Firestore sprawdzają w nim email_verified).
  Future<User?> _freshUser(User? u) async {
    if (u == null) return null;
    await u.reload();
    final user = _auth.currentUser;
    if (user != null && user.emailVerified) await user.getIdToken(true);
    return user;
  }

  /// Profil w `users/{uid}` pozwala znaleźć użytkownika po e-mailu przy dodawaniu
  /// do spiżarni. Tworzony dopiero po potwierdzeniu adresu.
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
