// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:lapareel/main.dart';

void main() {
  testWidgets('shows launch splash before authentication screen', (
    tester,
  ) async {
    await tester.pumpWidget(const LapareelApp());

    expect(find.text('Lapareel'), findsOneWidget);
    expect(find.text('Discover Food Through Videos'), findsOneWidget);
    expect(find.text('Log in'), findsNothing);

    await tester.pumpWidget(
      const LapareelApp(firebaseStartupError: 'Test cleanup'),
    );
  });

  testWidgets('shows Firebase setup guidance when configuration is absent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const LapareelApp(firebaseStartupError: 'Firebase options are missing'),
    );

    expect(find.text('Connect your Firebase project'), findsOneWidget);
    expect(find.textContaining('flutterfire configure'), findsOneWidget);
  });
}
