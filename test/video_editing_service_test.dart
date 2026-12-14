import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/video_editing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(VideoEditingService.channel, (call) async {
          calls.add(call);
          return call.method == 'export'
              ? '/cache/edited.mp4'
              : Uint8List.fromList([1, 2, 3]);
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(VideoEditingService.channel, null),
  );
  test(
    'exports trim and volume, extracts cover from the exported clip',
    () async {
      final service = VideoEditingService();
      final edited = await service.export('/input.mp4', 1000, 5000, 1.5);
      expect(calls.single.arguments, {
        'path': '/input.mp4',
        'startMs': 1000,
        'endMs': 5000,
        'volume': 1.5,
      });
      expect(await service.frame(edited, 2300), [1, 2, 3]);
      expect(calls.last.arguments, {
        'path': '/cache/edited.mp4',
        'timeMs': 2300,
      });
    },
  );
  test('invalid trim cannot reach native export', () async {
    await expectLater(
      VideoEditingService().export('/input.mp4', 4000, 1000, 1),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });
  test('native export failure is not treated as a finished edit', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          VideoEditingService.channel,
          (_) async =>
              throw PlatformException(code: 'export', message: 'Failed'),
        );
    await expectLater(
      VideoEditingService().export('/input.mp4', 0, 5000, 1),
      throwsA(isA<PlatformException>()),
    );
  });
}
