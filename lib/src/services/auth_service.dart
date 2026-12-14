import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'push_notifications_service.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    this.signInTimeout = const Duration(seconds: 25),
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final Duration signInTimeout;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth
          .signInWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(signInTimeout);
      // AppShell synchronizes profiles after authStateChanges opens the app.
    } on TimeoutException {
      throw FirebaseAuthException(
        code: 'request-timeout',
        message:
            'Sign-in is taking too long. Check your connection and try again.',
      );
    }
  }

  Future<void> signInWithGoogle() async {
    try {
      await _auth
          .signInWithProvider(GoogleAuthProvider())
          .timeout(const Duration(minutes: 2));
    } on TimeoutException {
      throw FirebaseAuthException(
        code: 'request-timeout',
        message: 'Google sign-in timed out. Please try again.',
      );
    }
  }

  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user!;
    await user.updateDisplayName(displayName.trim());

    try {
      await _userDocument(user.uid).set({
        'userId': user.uid,
        'email': user.email,
        'displayName': displayName.trim(),
        'profileImageUrl': user.photoURL ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await _publicProfile(user.uid).set({
        'userId': user.uid,
        'displayName': displayName.trim(),
        'profileImageUrl': user.photoURL ?? '',
      });
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  Future<void> _ensureUserDocument(User user) async {
    final document = _userDocument(user.uid);
    final snapshot = await document.get();
    if (!snapshot.exists) {
      await document.set({
        'userId': user.uid,
        'email': user.email,
        'displayName': user.displayName ?? '',
        'profileImageUrl': user.photoURL ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    final publicProfile = _publicProfile(user.uid);
    final publicProfileSnapshot = await publicProfile.get();
    if (!publicProfileSnapshot.exists) {
      await publicProfile.set({
        'userId': user.uid,
        'displayName':
            snapshot.data()?['displayName'] ?? user.displayName ?? '',
        'profileImageUrl':
            snapshot.data()?['profileImageUrl'] ?? user.photoURL ?? '',
      });
    }
  }

  DocumentReference<Map<String, dynamic>> _userDocument(String uid) =>
      _firestore.collection('Users').doc(uid);

  DocumentReference<Map<String, dynamic>> _publicProfile(String uid) =>
      _firestore.collection('Profiles').doc(uid);

  Future<void> ensureCurrentProfile(User user) => _ensureUserDocument(user);

  Future<void> signOut() async {
    try { await PushNotificationsService.instance.signOut(); } catch (_) {}
    await _auth.signOut();
  }
}
