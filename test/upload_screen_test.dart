import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lapareel/src/screens/upload_screen.dart';

class TestPicker extends ImagePicker {
  ImageSource? source;
  bool denied = false;
  @override
  Future<XFile?> pickVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async {
    this.source = source;
    if (denied) throw PlatformException(code: 'camera_access_denied');
    return null;
  }
}

void main() {
  testWidgets(
    'camera and gallery launch correct source and cancellation preserves form',
    (tester) async {
      final picker = TestPicker();
      await tester.pumpWidget(
        MaterialApp(
          home: UploadScreen(
            userId: 'user',
            uploaderName: 'Name',
            imagePicker: picker,
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('reel-title')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Nasi Lemak');
      final titleController = tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!;
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.scrollUntilVisible(
        find.text('Record video'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record video'));
      await tester.pumpAndSettle();
      expect(picker.source, ImageSource.camera);
      expect(titleController.text, 'Nasi Lemak');
      await tester.tap(find.text('Choose video'));
      await tester.pumpAndSettle();
      expect(picker.source, ImageSource.gallery);
      expect(titleController.text, 'Nasi Lemak');
    },
  );

  testWidgets('camera permission denial shows guidance without losing form', (
    tester,
  ) async {
    final picker = TestPicker()..denied = true;
    await tester.pumpWidget(
      MaterialApp(
        home: UploadScreen(
          userId: 'user',
          uploaderName: 'Name',
          imagePicker: picker,
        ),
      ),
    );
    await tester.tap(find.text('Record video'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('Check camera'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Check camera'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'upload has no link field and requires a video on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: UploadScreen(userId: 'user', uploaderName: 'Name'),
        ),
      );
      expect(find.text('Or paste a video link'), findsNothing);
      expect(find.byIcon(Icons.link_rounded), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Publish reel'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Record video'), findsOneWidget);
      expect(find.text('Choose video'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('reel-dish')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('reel-dish')));
      await tester.pumpAndSettle();
      final form = tester.state<FormState>(find.byType(Form));
      expect(form.validate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Select the food shown in your video.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reel-dish')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('food-picker-search')),
        'nasilemak',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nasi lemak'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextFormField>(find.byKey(const ValueKey('reel-dish')))
            .controller!
            .text,
        'Nasi lemak',
      );
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const ValueKey('reel-dish')),
                matching: find.byType(TextField),
              ),
            )
            .readOnly,
        isTrue,
      );
      expect(find.widgetWithText(Chip, 'Nasi'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
