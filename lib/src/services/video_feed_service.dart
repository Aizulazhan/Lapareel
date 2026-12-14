import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/video_post.dart';

class VideoFeedService {
  VideoFeedService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<VideoPost>> watchFollowingVideos(
    String userId, {
    String? foodId,
  }) {
    late StreamController<List<VideoPost>> output;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? follows;
    final watchers =
        <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
    final groups =
        <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    var stopped = false;
    void emit() {
      if (stopped) return;
      final docs = groups.values.expand((docs) => docs).toList()
        ..sort(
          (a, b) =>
              ((b.data()['uploadDate'] as Timestamp?)?.millisecondsSinceEpoch ??
                      0)
                  .compareTo(
                    (a.data()['uploadDate'] as Timestamp?)
                            ?.millisecondsSinceEpoch ??
                        0,
                  ),
        );
      output.add(
        docs
            .map(VideoPost.fromDocument)
            .where((v) => v.videoUrl.isNotEmpty)
            .where((v) => foodId == null || v.foodId == foodId)
            .toList(),
      );
    }

    void error(Object e, StackTrace stack) {
      if (!stopped) output.addError(e, stack);
    }

    output = StreamController(
      onListen: () {
        follows = _firestore
            .collection('Follows')
            .where('followerId', isEqualTo: userId)
            .snapshots()
            .listen((snapshot) {
              final ids = snapshot.docs
                  .map((d) => d.data()['followingId'])
                  .whereType<String>()
                  .where((id) => id != userId)
                  .toSet();
              for (final id in watchers.keys.toList()) {
                if (!ids.contains(id)) {
                  watchers.remove(id)?.cancel();
                  groups.remove(id);
                }
              }
              emit();
              for (final id in ids) {
                if (watchers.containsKey(id)) continue;
                watchers[id] = _firestore
                    .collection('Videos')
                    .where('moderationStatus', isEqualTo: 'approved')
                    .where('uploaderId', isEqualTo: id)
                    .snapshots()
                    .listen((videos) {
                      if (!watchers.containsKey(id) || stopped) return;
                      groups[id] = videos.docs;
                      emit();
                    }, onError: error);
              }
            }, onError: error);
      },
      onCancel: () async {
        stopped = true;
        await follows?.cancel();
        await Future.wait(watchers.values.map((s) => s.cancel()));
      },
    );
    return output.stream;
  }

  Stream<List<VideoPost>> watchVideos({String? foodId}) {
    Query<Map<String, dynamic>> query = _firestore
        .collection('Videos')
        .where('moderationStatus', isEqualTo: 'approved');
    if (foodId != null) query = query.where('foodId', isEqualTo: foodId);
    return _mapVideos(
      query.orderBy('uploadDate', descending: true).limit(30).snapshots(),
    );
  }

  Stream<List<VideoPost>> watchVideosFromUsers(List<String> userIds) {
    if (userIds.isEmpty) return Stream.value(const []);

    return _mapVideos(
      _firestore
          .collection('Videos')
          .where('moderationStatus', isEqualTo: 'approved')
          .where('uploaderId', whereIn: userIds.take(30).toList())
          .orderBy('uploadDate', descending: true)
          .limit(30)
          .snapshots(),
    );
  }

  Stream<List<VideoPost>> _mapVideos(
    Stream<QuerySnapshot<Map<String, dynamic>>> snapshots,
  ) {
    return snapshots.map(
      (snapshot) => snapshot.docs
          .map(VideoPost.fromDocument)
          .where((video) => video.videoUrl.isNotEmpty)
          .toList(growable: false),
    );
  }
}
