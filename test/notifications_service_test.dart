import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/notifications_service.dart';

void main() {
  test(
    'upload notifications follow owner status and become unread on a new decision',
    () async {
      final db = FakeFirebaseFirestore();
      final uploadedAt = Timestamp.fromMillisecondsSinceEpoch(100);
      await db.doc('Videos/upload').set({
        'uploaderId': 'owner',
        'title': 'Nasi',
        'moderationStatus': 'pending',
        'uploadDate': uploadedAt,
      });
      await db.doc('Videos/other').set({
        'uploaderId': 'other',
        'moderationStatus': 'pending',
        'uploadDate': uploadedAt,
      });
      List<ActivityNotification> latest = [];
      final sub = watchNotifications(
        db,
        'owner',
      ).listen((items) => latest = items);
      Future<void> until(bool Function() condition) async {
        for (var i = 0; i < 100 && !condition(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(condition(), true);
      }

      await until(() => latest.length == 1);
      final pendingId = latest.single.id;
      expect(latest.single.uploadTitle, 'Video uploaded successfully');
      expect(latest.single.isRead(uploadedAt), true);
      for (final status in ['processing', 'approved', 'rejected', 'review']) {
        await db.doc('Videos/upload').update({
          'moderationStatus': status,
          'moderatedAt': Timestamp.fromMillisecondsSinceEpoch(200),
          'moderationReason': 'Explanation for $status',
        });
        await until(() => latest.single.uploadStatus == status);
        expect(latest.single.id, isNot(pendingId));
        expect(latest.single.isRead(null), false);
        expect(latest.single.uploadMessage, 'Explanation for $status');
      }
      await db.doc('Videos/upload').delete();
      await until(() => latest.isEmpty);
      await sub.cancel();
    },
  );
  test(
    'all activities arrive, self actions excluded, undo removes notifications',
    () async {
      final db = FakeFirebaseFirestore();
      await db.doc('Videos/v').set({'uploaderId': 'owner'});
      await db.doc('Videos/other').set({'uploaderId': 'other'});
      List<ActivityNotification> latest = [];
      final sub = watchNotifications(
        db,
        'owner',
      ).listen((items) => latest = items);
      Future<void> until(bool Function() condition) async {
        for (var i = 0; i < 100 && !condition(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(condition(), true);
      }

      final event = {
        'videoId': 'v',
        'userId': 'actor',
        'createdAt': Timestamp.now(),
      };
      await db.doc('VideoLikes/v_actor').set(event);
      await db.doc('Comments/c').set({
        ...event,
        'text': 'Looks delicious!',
        'userName': 'Actor',
      });
      await db.doc('VideoShares/s').set(event);
      await db.doc('Follows/actor_owner').set({
        'followerId': 'actor',
        'followingId': 'owner',
        'createdAt': Timestamp.now(),
      });
      await until(() => latest.length == 4);
      expect(latest.map((item) => item.kind).toSet(), {
        'like',
        'comment',
        'share',
        'follow',
      });
      expect(
        latest.singleWhere((item) => item.kind == 'comment').data['text'],
        'Looks delicious!',
      );
      await db.doc('VideoLikes/v_owner').set({...event, 'userId': 'owner'});
      await db.doc('VideoLikes/other_actor').set({
        ...event,
        'videoId': 'other',
      });
      await db.doc('VideoLikes/v_actor').delete();
      await until(() => latest.length == 3);
      await db.doc('Follows/actor_owner').delete();
      await until(() => latest.length == 2);
      await db.doc('Comments/c').update({'deleted': true, 'text': ''});
      await until(() => latest.length == 1);
      await db.doc('Videos/v').delete();
      await until(() => latest.isEmpty);
      await sub.cancel();
    },
  );
}
