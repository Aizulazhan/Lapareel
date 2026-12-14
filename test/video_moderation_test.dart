import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/video_feed_service.dart';
import 'package:lapareel/src/services/video_publish_service.dart';

void main() {
  test('upload retries preserve an existing server decision', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.doc('Videos/retry');
    await createPendingVideo(ref, {'title': 'Cooking'});
    expect((await ref.get()).data()?['moderationStatus'], 'pending');
    await ref.update({'moderationStatus': 'approved'});
    await createPendingVideo(ref, {'title': 'Cooking'});
    expect((await ref.get()).data()?['moderationStatus'], 'approved');
  });
  test(
    'all feed queries exclude pending, rejected, uncertain and legacy videos',
    () async {
      final db = FakeFirebaseFirestore();
      for (final status in [
        'approved',
        'pending',
        'processing',
        'review',
        'rejected',
        'legacy',
      ]) {
        await db.doc('Videos/$status').set({
          'uploaderId': 'alice',
          'videoUrl': 'https://example.com/video.mp4',
          'uploadDate': Timestamp.now(),
          if (status != 'legacy') 'moderationStatus': status,
        });
      }
      await db.doc('Follows/me_alice').set({
        'followerId': 'me',
        'followingId': 'alice',
      });
      final service = VideoFeedService(firestore: db);
      expect((await service.watchVideos().first).map((v) => v.id), [
        'approved',
      ]);
      expect(
        (await service.watchVideosFromUsers(['alice']).first).map((v) => v.id),
        ['approved'],
      );
      final followed = await service
          .watchFollowingVideos('me')
          .firstWhere((v) => v.isNotEmpty);
      expect(followed.map((v) => v.id), ['approved']);
      await db.doc('Videos/pending').update({'moderationStatus': 'approved'});
      expect((await service.watchVideos().first).map((v) => v.id).toSet(), {
        'approved',
        'pending',
      });
      await db.doc('Videos/approved').update({'moderationStatus': 'rejected'});
      expect((await service.watchVideos().first).map((v) => v.id), ['pending']);
    },
  );
}
