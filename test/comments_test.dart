import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/widgets/comments_sheet.dart';
import 'package:lapareel/src/screens/notifications_screen.dart';

void main() {
  late FakeFirebaseFirestore db;
  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('Comments').doc('root').set({
      'videoId': 'video',
      'userId': 'alice',
      'userName': 'Alice',
      'text': 'Looks delicious',
      'createdAt': Timestamp.now(),
    });
  });

  Future<void> showSheet(WidgetTester tester, String user) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CommentsSheet(
            videoId: 'video',
            userId: user,
            userName: user,
            firestore: db,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'replies attach to original comment and other users cannot delete it',
    (tester) async {
      await showSheet(tester, 'bob');
      expect(find.byTooltip('Delete comment'), findsNothing);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Agreed!');
      await tester.tap(find.byTooltip('Post comment'));
      await tester.pumpAndSettle();
      final reply =
          (await db
                  .collection('Comments')
                  .where('parentId', isEqualTo: 'root')
                  .get())
              .docs
              .single;
      expect(reply.data()['text'], 'Agreed!');
      expect(reply.data()['userId'], 'bob');
      expect(find.text('Agreed!'), findsOneWidget);
      expect(find.byTooltip('Delete comment'), findsOneWidget);
    },
  );

  testWidgets('like is unique, reaches author inbox and can be removed', (
    tester,
  ) async {
    await showSheet(tester, 'bob');
    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pumpAndSettle();
    final like = await db.collection('CommentLikes').doc('root_bob').get();
    expect(like.data()!['recipientId'], 'alice');
    expect(like.data()!['read'], false);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          userId: 'alice',
          userName: 'Alice',
          firestore: db,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('bob liked your comment'));
    await tester.pumpAndSettle();
    expect((await like.reference.get()).data()!['read'], true);
    expect(find.text('Looks delicious'), findsOneWidget);
    // Complete the modal route before replacing the screen.
    Navigator.of(tester.element(find.byType(CommentsSheet))).pop();
    await tester.pumpAndSettle();
    await showSheet(tester, 'bob');
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pumpAndSettle();
    expect((await like.reference.get()).exists, false);
  });

  testWidgets('deleting own parent removes the whole reply thread', (
    tester,
  ) async {
    await db.collection('Comments').doc('reply').set({
      'videoId': 'video',
      'userId': 'bob',
      'userName': 'Bob',
      'text': 'My reply',
      'parentId': 'root',
      'createdAt': Timestamp.now(),
    });
    await showSheet(tester, 'alice');
    await tester.tap(find.byTooltip('Delete comment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Looks delicious'), findsNothing);
    expect(find.text('Comment deleted'), findsNothing);
    expect(find.text('My reply'), findsNothing);
    expect(
      (await db.collection('Comments').doc('root').get()).data()!['text'],
      '',
    );
    expect((await db.collection('Comments').doc('reply').get()).exists, true);
  });

  testWidgets('closing panel while focused does not dispose controller early', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => CommentsSheet(
                  videoId: 'video',
                  userId: 'bob',
                  userName: 'Bob',
                  firestore: db,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Draft');
    Navigator.of(tester.element(find.byType(CommentsSheet))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('shows avatar, right edge likes and blue video author badge', (
    tester,
  ) async {
    await db.collection('Videos').doc('video').set({'uploaderId': 'alice'});
    await db.collection('Profiles').doc('alice').set({
      'displayName': 'Alice',
      'profileImageUrl': '',
    });
    await showSheet(tester, 'bob');
    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.text('Author'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Author')).style!.color,
      const Color(0xFF2196F3),
    );
    expect(
      tester.getCenter(find.byIcon(Icons.favorite_border)).dx,
      greaterThan(tester.getCenter(find.text('Looks delicious')).dx),
    );
    final avatar = find.ancestor(
      of: find.byType(CircleAvatar),
      matching: find.byType(InkWell),
    );
    expect(tester.widget<InkWell>(avatar).onTap, isNotNull);
  });
  testWidgets(
    'older comments follow live profile name changes and names are tappable',
    (tester) async {
      await db.collection('Profiles').doc('alice').set({
        'displayName': 'New Alice',
      });
      await showSheet(tester, 'bob');
      expect(find.text('New Alice'), findsOneWidget);
      expect(find.text('Alice'), findsNothing);
      await db.collection('Profiles').doc('alice').update({
        'displayName': 'Latest Alice',
      });
      await tester.pumpAndSettle();
      expect(find.text('Latest Alice'), findsOneWidget);
      final target = find.ancestor(
        of: find.text('Latest Alice'),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(target).onTap, isNotNull);
    },
  );
}
