import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/widgets/notification_button.dart';
import 'package:lapareel/src/screens/notifications_screen.dart';
import 'package:lapareel/src/widgets/comments_sheet.dart';
import 'package:lapareel/src/services/notifications_service.dart';

void main() {
  testWidgets(
    'upload status renders its reason and each status gets a read receipt',
    (tester) async {
      final db = FakeFirebaseFirestore();
      await db.doc('Videos/upload').set({
        'uploaderId': 'me',
        'title': 'My food reel',
        'moderationStatus': 'pending',
        'uploadDate': Timestamp.now(),
      });
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationsScreen(
            userId: 'me',
            userName: 'Me',
            firestore: db,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Video uploaded successfully'), findsOneWidget);
      expect(
        (await db
                .doc('Users/me/NotificationReads/uploadStatus_upload_pending')
                .get())
            .exists,
        true,
      );
      await db.doc('Videos/upload').update({
        'moderationStatus': 'rejected',
        'moderationReason': 'No food was visible.',
        'moderatedAt': Timestamp.now(),
      });
      await tester.pumpAndSettle();
      expect(find.text('Your video was not approved'), findsOneWidget);
      expect(find.textContaining('No food was visible.'), findsOneWidget);
      expect(find.text('Video uploaded successfully'), findsNothing);
      expect(
        (await db
                .doc('Users/me/NotificationReads/uploadStatus_upload_rejected')
                .get())
            .exists,
        true,
      );
    },
  );
  testWidgets(
    'opening notifications marks all loaded events read without tapping rows',
    (tester) async {
      final db = FakeFirebaseFirestore();
      await db.doc('Follows/a_me').set({
        'followerId': 'a',
        'followingId': 'me',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(1),
      });
      await db.doc('Follows/b_me').set({
        'followerId': 'b',
        'followingId': 'me',
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(2),
      });
      await tester.pumpWidget(
        MaterialApp(
          home: NotificationsScreen(
            userId: 'me',
            userName: 'Me',
            firestore: db,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        (await db.collection('Users/me/NotificationReads').get()).docs.length,
        2,
      );
      expect(find.byIcon(Icons.circle), findsNothing);
    },
  );

  testWidgets('red badge counts unread activity and disappears when read', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await db.doc('Follows/a_me').set({
      'followerId': 'a',
      'followingId': 'me',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(1),
    });
    await db.doc('Follows/b_me').set({
      'followerId': 'b',
      'followingId': 'me',
      'createdAt': Timestamp.fromMillisecondsSinceEpoch(2),
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NotificationButton(
            userId: 'me',
            firestore: db,
            onPressed: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(
      tester.widget<Badge>(find.byType(Badge)).backgroundColor,
      Colors.red,
    );
    await db.doc('Users/me/NotificationReads/follow_a_me').set({
      'readAt': Timestamp.now(),
    });
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
    await db.doc('Users/me/NotificationReads/follow_b_me').set({
      'readAt': Timestamp.now(),
    });
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, false);
  });
  testWidgets(
    'notification highlights the target reply ahead of older threads',
    (tester) async {
      final db = FakeFirebaseFirestore();
      for (final id in ['old', 'parent']) {
        await db.doc('Comments/$id').set({
          'videoId': 'v',
          'userId': 'a',
          'userName': 'Alice',
          'text': id,
          'createdAt': Timestamp.fromMillisecondsSinceEpoch(
            id == 'old' ? 1 : 2,
          ),
        });
      }
      await db.doc('Comments/reply').set({
        'videoId': 'v',
        'userId': 'b',
        'userName': 'Bob',
        'text': 'Target reply',
        'parentId': 'parent',
        'createdAt': Timestamp.now(),
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CommentsSheet(
              videoId: 'v',
              userId: 'me',
              userName: 'Me',
              firestore: db,
              highlightedCommentId: 'reply',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Target reply'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('parent')).dy,
        lessThan(tester.getTopLeft(find.text('old')).dy),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Container && w.color == const Color(0xFFFFF1D6),
        ),
        findsOneWidget,
      );
    },
  );
  test(
    'comment targets preserve IDs and repeated activity becomes unread again',
    () {
      final item = ActivityNotification(
        'comment_id_with_underscore',
        'comment',
        {'userId': 'a', 'createdAt': Timestamp.fromMillisecondsSinceEpoch(20)},
      );
      expect(item.commentId, 'id_with_underscore');
      expect(item.isRead(Timestamp.fromMillisecondsSinceEpoch(10)), false);
      expect(item.isRead(Timestamp.fromMillisecondsSinceEpoch(30)), true);
      expect(
        ActivityNotification('follow_a_b', 'follow', {
          'followerId': 'a',
        }).actorId,
        'a',
      );
    },
  );
}
