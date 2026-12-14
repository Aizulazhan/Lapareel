import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/admin_review_service.dart';
import 'package:lapareel/src/services/video_feed_service.dart';

void main() {
  test(
    'corrected food ID, name, and category are saved with the approval',
    () async {
      final db = FakeFirebaseFirestore();
      await db.doc('Videos/correction').set({
        'moderationStatus': 'pending',
        'foodId': 'nasi-lemak',
        'dishName': 'Nasi lemak',
        'category': 'Nasi',
      });
      await AdminReviewService(firestore: db).decide(
        videoId: 'correction',
        reviewerId: 'admin',
        expectedStatus: 'pending',
        approve: true,
        foodId: 'roti-canai',
      );
      final data = (await db.doc('Videos/correction').get()).data()!;
      expect(data['moderationStatus'], 'approved');
      expect(data['foodId'], 'roti-canai');
      expect(data['dishName'], 'Roti canai');
      expect(data['category'], 'Roti');
      expect(data['moderatedBy'], 'admin');
    },
  );
  test(
    'manual approval publishes video and stores reviewer and feedback',
    () async {
      final db = FakeFirebaseFirestore();
      await db.doc('Videos/food').set({
        'title': 'Rice',
        'moderationStatus': 'pending',
        'videoUrl': 'https://example.com/video.mp4',
        'reviewToken': 'old-worker',
      });
      final service = AdminReviewService(firestore: db);
      expect(
        await VideoFeedService(firestore: db).watchVideos().first,
        isEmpty,
      );
      await service.decide(
        videoId: 'food',
        reviewerId: 'admin',
        expectedStatus: 'pending',
        approve: true,
      );
      final result = (await db.doc('Videos/food').get()).data()!;
      expect(result['moderationStatus'], 'approved');
      expect(result['moderatedBy'], 'admin');
      expect(result['moderationReason'], '');
      expect(result['moderationModel'], 'human-review');
      expect(result['moderatedAt'], isNotNull);
      expect(result.containsKey('reviewToken'), false);
      expect(
        (await VideoFeedService(firestore: db).watchVideos().first).single.id,
        'food',
      );
      await expectLater(
        service.decide(
          videoId: 'food',
          reviewerId: 'other-admin',
          expectedStatus: 'pending',
          approve: false,
          rejectionReason: 'Non-food related',
        ),
        throwsStateError,
      );
      expect(
        (await db.doc('Videos/food').get()).data()!['moderationStatus'],
        'approved',
      );
    },
  );

  test('rejection stays out of feed and requires a preset reason', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('Videos/other').set({'moderationStatus': 'review'});
    final service = AdminReviewService(firestore: db);
    await expectLater(
      service.decide(
        videoId: 'other',
        reviewerId: 'admin',
        expectedStatus: 'review',
        approve: false,
      ),
      throwsArgumentError,
    );
    await service.decide(
      videoId: 'other',
      reviewerId: 'admin',
      expectedStatus: 'review',
      approve: false,
      rejectionReason: 'Non-food related',
    );
    expect(
      (await db.doc('Videos/other').get()).data()!['moderationStatus'],
      'rejected',
    );
    expect(await VideoFeedService(firestore: db).watchVideos().first, isEmpty);
    expect(
      (await db.doc('Videos/other').get()).data()!['moderationReason'],
      'Non-food related',
    );
  });
}
