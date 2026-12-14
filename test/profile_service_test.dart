import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/liked_videos_service.dart';
import 'package:lapareel/src/services/profile_service.dart';

void main() {
  test('profile edits keep username private and allow clearing bio', () async {
    final db = FakeFirebaseFirestore();
    final service = ProfileService(db);
    await service.save(
      userId: 'alice',
      name: 'Alice',
      username: 'private_name',
      bio: 'Food lover',
      photoUrl: 'photo',
    );
    expect(
      (await db.doc('Users/alice').get()).data()!['username'],
      'private_name',
    );
    final public = (await db.doc('Profiles/alice').get()).data()!;
    expect(public.containsKey('username'), false);
    expect(public['bio'], 'Food lover');
    await service.save(
      userId: 'alice',
      name: 'New name',
      username: 'new_name',
      bio: '',
      photoUrl: 'photo',
    );
    expect((await db.doc('Profiles/alice').get()).data()!['bio'], '');
  });
  test(
    'liked history removes unlikes and deleted videos, ignores historical interactions',
    () async {
      final db = FakeFirebaseFirestore();
      await db.doc('Videos/one').set({'title': 'One'});
      await db.doc('Videos/two').set({'title': 'Two'});
      await db.doc('Interactions/old').set({
        'userId': 'alice',
        'videoId': 'two',
        'liked': true,
      });
      final events = <List<String>>[];
      final sub = watchLikedVideos(
        db,
        'alice',
      ).listen((docs) => events.add(docs.map((d) => d.id).toList()));
      Future<void> until(bool Function() condition) async {
        for (var i = 0; i < 100 && !condition(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        expect(condition(), true);
      }

      await until(() => events.isNotEmpty);
      expect(events.last, isEmpty);
      await db.doc('VideoLikes/one_alice').set({
        'userId': 'alice',
        'videoId': 'one',
      });
      await until(() => events.last.contains('one'));
      await db.doc('VideoLikes/one_alice').delete();
      await until(() => events.last.isEmpty);
      await db.doc('VideoLikes/two_alice').set({
        'userId': 'alice',
        'videoId': 'two',
      });
      await until(() => events.last.contains('two'));
      await db.doc('Videos/two').delete();
      await until(() => events.last.isEmpty);
      await sub.cancel();
    },
  );
}
