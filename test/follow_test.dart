import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/widgets/follow_button.dart';
import 'package:lapareel/src/services/video_feed_service.dart';

void main() {
  testWidgets(
    'follow back becomes friends and unfollow requires confirmation',
    (tester) async {
      final db = FakeFirebaseFirestore();
      await db.doc('Follows/them_me').set({
        'followerId': 'them',
        'followingId': 'me',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FollowButton(
              userId: 'them',
              currentUserId: 'me',
              name: 'Alice',
              firestore: db,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Follow back'), findsOneWidget);
      await tester.tap(find.text('Follow back'));
      await tester.pumpAndSettle();
      expect(find.text('Friends'), findsOneWidget);
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      expect(find.text('Unfollow Alice?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect((await db.doc('Follows/me_them').get()).exists, true);
      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unfollow'));
      await tester.pumpAndSettle();
      expect((await db.doc('Follows/me_them').get()).exists, false);
      expect(find.text('Follow back'), findsOneWidget);
    },
  );
  test(
    'Following excludes other creators and reacts to follow and unfollow beyond 30 accounts',
    () async {
      final db = FakeFirebaseFirestore();
      for (var i = 0; i < 32; i++) {
        await db.doc('Follows/me_u$i').set({
          'followerId': 'me',
          'followingId': 'u$i',
        });
        await db.doc('Videos/v$i').set({
          'moderationStatus': 'approved',
          'uploaderId': 'u$i',
          'videoUrl': 'https://example.com/v.mp4',
          'uploadDate': Timestamp.now(),
        });
      }
      await db.doc('Videos/stranger').set({
        'moderationStatus': 'approved',
        'uploaderId': 'stranger',
        'videoUrl': 'https://example.com/v.mp4',
        'uploadDate': Timestamp.now(),
      });
      var ids = <String>[];
      final sub = VideoFeedService(firestore: db)
          .watchFollowingVideos('me')
          .listen((v) => ids = v.map((v) => v.id).toList());
      Future<void> until(bool Function() check) async {
        for (var i = 0; i < 100 && !check(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(check(), true);
      }

      await until(() => ids.length == 32);
      expect(ids.contains('stranger'), false);
      await db.doc('Follows/me_u31').delete();
      await until(() => ids.length == 31);
      expect(ids.contains('v31'), false);
      for (var i = 0; i < 31; i++) {
        await db.doc('Follows/me_u$i').delete();
      }
      await until(() => ids.isEmpty);
      await sub.cancel();
    },
  );
}
