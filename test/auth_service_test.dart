import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/auth_service.dart';

class PendingAuth extends Fake implements FirebaseAuth {
  final result = Completer<UserCredential>();
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => result.future;
}

class Credential extends Fake implements UserCredential {}

void main() {
  test(
    'stalled sign-in returns a retryable timeout instead of loading forever',
    () async {
      final auth = PendingAuth();
      final service = AuthService(
        auth: auth,
        firestore: FakeFirebaseFirestore(),
        signInTimeout: const Duration(milliseconds: 10),
      );
      await expectLater(
        service.signIn(email: 'test@example.com', password: 'test-password'),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'request-timeout',
          ),
        ),
      );
      auth.result.complete(Credential());
    },
  );
  test(
    'successful authentication does not wait for profile database reads',
    () async {
      final auth = PendingAuth()..result.complete(Credential());
      await AuthService(
        auth: auth,
        firestore: FakeFirebaseFirestore(),
      ).signIn(email: 'test@example.com', password: 'test-password');
    },
  );
}
