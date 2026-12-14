import 'package:flutter/services.dart';

class VideoEditingService {
  static const channel = MethodChannel('lapareel/video_editor');
  Future<String> export(
    String path,
    int startMs,
    int endMs,
    double volume,
  ) async {
    if (startMs < 0 || endMs <= startMs || volume < 0 || volume > 2) {
      throw ArgumentError('Invalid video edits');
    }
    final output = await channel.invokeMethod<String>('export', {
      'path': path,
      'startMs': startMs,
      'endMs': endMs,
      'volume': volume,
    });
    if (output == null || output.isEmpty) {
      throw StateError('Video export failed');
    }
    return output;
  }

  Future<Uint8List> frame(String path, int timeMs) async {
    final bytes = await channel.invokeMethod<Uint8List>('frame', {
      'path': path,
      'timeMs': timeMs,
    });
    if (bytes == null || bytes.isEmpty) {
      throw StateError('Could not extract this frame');
    }
    return bytes;
  }
}
