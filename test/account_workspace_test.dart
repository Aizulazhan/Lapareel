import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/main.dart';

class StalledUser extends Fake implements User {
  final requests = <Completer<IdTokenResult>>[];
  final refreshes = <bool>[];

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) {
    refreshes.add(forceRefresh);
    final request = Completer<IdTokenResult>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  testWidgets(
    'stalled role check stops loading and Retry starts a fresh request',
    (tester) async {
      final user = StalledUser();
      await tester.pumpWidget(
        MaterialApp(
          home: AccountWorkspace(
            user: user,
            accessTimeout: const Duration(seconds: 1),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Unable to check account access.'), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(user.refreshes, [false, true]);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // An old request completing must not replace the retried request.
      user.requests.first.completeError(
        StateError('Old network request failed'),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      user.requests.last.completeError(StateError('Network unavailable'));
      await tester.pump();
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
