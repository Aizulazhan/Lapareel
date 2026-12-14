import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/screens/profile_photo_editor.dart';
import 'package:lapareel/src/widgets/profile_header.dart';
import 'package:lapareel/src/widgets/profile_photo_viewer.dart';

void main() {
  test('crop stays square and inside wide and tall photos at every edge', () {
    for (final size in [const Size(1200, 600), const Size(600, 1200)]) {
      for (final center in [
        Offset.zero,
        const Offset(.5, .5),
        const Offset(1, 1),
        const Offset(-3, 4),
      ]) {
        for (final zoom in [1.0, 2.0, 4.0]) {
          final crop = profileCropRect(size, zoom, center);
          expect(crop.width, crop.height);
          expect(crop.left, greaterThanOrEqualTo(0));
          expect(crop.top, greaterThanOrEqualTo(0));
          expect(crop.right, lessThanOrEqualTo(size.width));
          expect(crop.bottom, lessThanOrEqualTo(size.height));
          expect(crop.width, 600 / zoom);
        }
      }
    }
  });
  testWidgets('profile photo opens zoomable viewer and can be closed', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProfileAvatar(url: 'https://example.com/avatar.png'),
        ),
      ),
    );
    await tester.tap(find.byType(ProfileAvatar));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhotoViewer), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Close photo'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhotoViewer), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('empty avatar does not open a broken photo viewer', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProfileAvatar(url: '')),
      ),
    );
    await tester.tap(find.byType(ProfileAvatar));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePhotoViewer), findsNothing);
  });
  testWidgets('closing photo editor cancels without returning a photo', (
    tester,
  ) async {
    ProfilePhotoSelection? selection;
    var returned = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selection = await Navigator.push<ProfilePhotoSelection>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfilePhotoEditor(
                      bytes: Uint8List(0),
                      fileName: 'test.png',
                    ),
                  ),
                );
                returned = true;
              },
              child: const Text('Edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(returned, isTrue);
    expect(selection, isNull);
  });
}
