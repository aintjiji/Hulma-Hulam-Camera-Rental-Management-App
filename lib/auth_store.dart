import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';

class AppUser {
  final String uid;
  final String name;
  final String email; // lowercase @gmail.com
  AppUser(this.uid, this.name, this.email);
}

final _gmailRe = RegExp(r'^[a-z0-9._%+\-]+@gmail\.com$');

String? validateGmail(String? v) {
  final e = (v ?? '').trim().toLowerCase();
  if (e.isEmpty) return 'Gmail is required';
  if (!_gmailRe.hasMatch(e)) return 'Enter a valid @gmail.com address';
  return null;
}

/// Registration: saves name + Gmail (no Google popup).
/// Login: native Google account picker; the Gmail must be registered.
///
/// Firestore layout:
///   registrations/{gmail}  name, email      (written at registration)
///   users/{uid}            name, email      (created on first login)
class AuthStore extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _gsi = GoogleSignIn(scopes: ['email']);
  AppUser? _current;

  AuthStore._();

  /// Restores the previous session (Firebase keeps the sign-in on the device).
  static Future<AuthStore> load() async {
    final s = AuthStore._();
    final u = s._auth.currentUser;
    if (u != null) {
      try {
        s._current = await s._profileFor(u).timeout(
          const Duration(seconds: 8),
          onTimeout: () =>
              AppUser(u.uid, u.displayName ?? '', (u.email ?? '').toLowerCase()),
        );
      } catch (_) {
        s._current = null;
      }
      if (s._current == null) await s._auth.signOut();
    }
    return s;
  }

  AppUser? get user => _current;
  bool get isSignedIn => _current != null;

  Future<AppUser?> _profileFor(User u) async {
    try {
      final snap = await _db.collection('users').doc(u.uid).get();
      if (!snap.exists) return null;
      final d = snap.data()!;
      return AppUser(u.uid, (d['name'] ?? '') as String,
          ((d['email'] ?? u.email ?? '') as String).toLowerCase());
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable') {
        // Offline with nothing cached: trust the existing Firebase session.
        return AppUser(u.uid, u.displayName ?? '', (u.email ?? '').toLowerCase());
      }
      rethrow;
    }
  }

  /// Native Google account picker -> Firebase credential (no browser).
  Future<User?> _google() async {
    await _gsi.signOut(); // always show the account picker
    final account = await _gsi.signIn();
    if (account == null) throw FirebaseAuthException(code: 'canceled');
    final tokens = await account.authentication;
    final cred = GoogleAuthProvider.credential(
        accessToken: tokens.accessToken, idToken: tokens.idToken);
    return (await _auth.signInWithCredential(cred)).user;
  }

  String _platformMsg(PlatformException e) {
    if (e.code == 'network_error') return 'No internet connection.';
    if (e.code == 'sign_in_failed' || (e.message ?? '').contains('10')) {
      return 'Google sign-in failed. Check that this build\'s SHA-1 is added '
          'in Firebase and google-services.json is up to date. (${e.message})';
    }
    return 'Google sign-in failed: ${e.message ?? e.code}';
  }

  String _authMsg(FirebaseAuthException e) {
    switch (e.code) {
      case 'canceled':
        return 'Sign-in was cancelled.';
      case 'network-request-failed':
        return 'No internet connection.';
      default:
        return 'Sign-in failed (${e.code}). ${e.message ?? ''}'.trim();
    }
  }

  /// Saves the registration (name + Gmail). Does not sign in.
  /// Returns an error message, or null on success.
  Future<String?> register(String name, String email) async {
    final n = name.trim();
    final e = email.trim().toLowerCase();
    try {
      await _db.collection('registrations').doc(e).set({
        'name': n,
        'email': e,
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 15));
      return null;
    } on FirebaseException catch (ex) {
      if (ex.code == 'permission-denied') {
        return 'This Gmail is already registered. Please log in.';
      }
      return 'Could not register: ${ex.message ?? ex.code}';
    } on Exception catch (ex) {
      return ex.toString().contains('TimeoutException')
          ? 'No internet connection. Please try again.'
          : 'Could not register: $ex';
    }
  }

  /// Google account picker, then checks the Gmail is registered.
  /// Returns an error message, or null on success.
  Future<String?> login() async {
    try {
      final u = await _google();
      if (u == null) return 'Sign-in failed.';
      final email = (u.email ?? '').toLowerCase();

      var profile = await _profileFor(u);
      if (profile == null) {
        // First login: turn the registration into the user's profile.
        final reg = await _db.collection('registrations').doc(email).get();
        if (!reg.exists) {
          await logout();
          return 'No account found for $email. Please register first.';
        }
        final name = (reg.data()?['name'] ?? '') as String;
        await _db.collection('users').doc(u.uid).set({
          'name': name,
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
        });
        profile = AppUser(u.uid, name, email);
      }
      _current = profile;
      notifyListeners();
      return null;
    } on PlatformException catch (ex) {
      return _platformMsg(ex);
    } on FirebaseAuthException catch (ex) {
      return _authMsg(ex);
    } on FirebaseException catch (ex) {
      await logout();
      return 'Could not load your account: ${ex.message ?? ex.code}';
    }
  }

  Future<void> logout() async {
    await _gsi.signOut();
    await _auth.signOut();
    _current = null;
    notifyListeners();
  }
}
