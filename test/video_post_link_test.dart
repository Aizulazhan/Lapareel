import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/models/video_post.dart';

void main() {
  test('recognizes legacy TikTok URLs to reject embedding and new uploads', () {
    for (final url in [
      'https://www.tiktok.com/@creator/video/123456',
      'https://vm.tiktok.com/abc123/',
      'http://m.tiktok.com/@creator/video/1',
      'https://TIKTOK.COM/@creator/video/1',
    ]) {
      expect(VideoPost.isTikTokUrl(url), isTrue);
    }
    for (final url in [
      'https://example.com/video.mp4',
      'https://example.com/live.m3u8',
      'https://not-tiktok.com/video.mp4',
      'https://tiktok.com.example.com/video.mp4',
    ]) {
      expect(VideoPost.isTikTokUrl(url), isFalse);
    }
  });
}
