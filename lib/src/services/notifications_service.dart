import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

class ActivityNotification {
  ActivityNotification(this.id, this.kind, this.data);
  final String id, kind;
  final Map<String, dynamic> data;
  bool get isUploadStatus => kind == 'uploadStatus';
  String get uploadStatus => data['moderationStatus'] as String? ?? 'pending';
  String get uploadTitle => switch (uploadStatus) {
    'processing' => 'Checking your video',
    'approved' => 'Your video is ready for Home',
    'rejected' => 'Your video was not approved',
    'review' => 'Your video needs review',
    _ => 'Video uploaded successfully',
  };
  String get uploadMessage {
    final reason = (data['moderationReason'] as String? ?? '').trim();
    if (reason.isNotEmpty) return reason;
    return switch (uploadStatus) {
      'processing' =>
        'Your video is waiting for an administrator to review it.',
      'approved' => 'Your food video can now appear in Home.',
      'rejected' =>
        'An administrator did not approve this video. It will not appear in Home.',
      'review' =>
        'An administrator needs to review this video before it can appear in Home.',
      _ => 'Waiting for admin approval before appearing in Home.',
    };
  }

  String get actorId =>
      (data['actorId'] ?? data['followerId'] ?? data['userId']) as String;
  String get actorName =>
      (data['actorName'] ?? data['userName'] ?? 'Someone') as String;
  String get videoId => data['videoId'] as String? ?? '';
  String? get commentId => kind == 'comment'
      ? id.substring('comment_'.length)
      : data['commentId'] as String?;
  bool isRead(Timestamp? readAt) =>
      data['read'] == true ||
      (readAt != null &&
          (createdAt == null || readAt.compareTo(createdAt!) >= 0));
  Timestamp? get createdAt => data['createdAt'] as Timestamp?;
  String get action => switch (kind) {
    'like' => 'liked your video',
    'comment' => 'commented on your video',
    'share' => 'shared your video',
    'follow' => 'started following you',
    _ => 'liked your comment',
  };
}

/// Activities themselves are the source of truth; undoing an action removes it.
Stream<List<ActivityNotification>> watchNotifications(
  FirebaseFirestore db,
  String userId,
) {
  late StreamController<List<ActivityNotification>> output;
  final subscriptions =
      <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
  final groups = <String, List<ActivityNotification>>{};
  var stopped = false;
  void emit() {
    if (stopped) return;
    final items =
        groups.values
            .expand((items) => items)
            .where(
              (item) =>
                  (item.isUploadStatus || item.actorId != userId) &&
                  item.data['deleted'] != true,
            )
            .toList()
          ..sort(
            (a, b) => (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
              a.createdAt?.millisecondsSinceEpoch ?? 0,
            ),
          );
    output.add(items);
  }

  void watch(String key, Query<Map<String, dynamic>> query, String kind) {
    subscriptions[key] = query.snapshots().listen(
      (snapshot) {
        if (stopped || !subscriptions.containsKey(key)) return;
        groups[key] = snapshot.docs
            .map(
              (doc) =>
                  ActivityNotification('${kind}_${doc.id}', kind, doc.data()),
            )
            .toList();
        emit();
      },
      onError: (Object error, StackTrace stack) {
        if (!stopped) output.addError(error, stack);
      },
    );
  }

  output = StreamController(
    onListen: () {
      watch(
        'follows',
        db.collection('Follows').where('followingId', isEqualTo: userId),
        'follow',
      );
      watch(
        'commentLikes',
        db.collection('CommentLikes').where('recipientId', isEqualTo: userId),
        'commentLike',
      );
      subscriptions['videos'] = db
          .collection('Videos')
          .where('uploaderId', isEqualTo: userId)
          .snapshots()
          .listen(
            (snapshot) {
              if (stopped) return;
              groups['uploadStatuses'] = snapshot.docs
                  .where(
                    (doc) => [
                      'pending',
                      'processing',
                      'approved',
                      'rejected',
                      'review',
                    ].contains(doc.data()['moderationStatus']),
                  )
                  .map((doc) {
                    final data = doc.data();
                    final status = data['moderationStatus'] as String;
                    final timestamp = status == 'pending'
                        ? data['uploadDate']
                        : status == 'processing'
                        ? data['reviewStartedAt'] ?? data['uploadDate']
                        : data['moderatedAt'] ?? data['uploadDate'];
                    return ActivityNotification(
                      'uploadStatus_${doc.id}_$status',
                      'uploadStatus',
                      {
                        ...data,
                        'videoId': doc.id,
                        'actorId': userId,
                        'createdAt': timestamp,
                      },
                    );
                  })
                  .toList();
              final ids = snapshot.docs.map((doc) => doc.id).toSet();
              for (final key
                  in subscriptions.keys
                      .where((key) => key.startsWith('video:'))
                      .toList()) {
                if (!ids.contains(key.split(':')[1])) {
                  subscriptions.remove(key)?.cancel();
                  groups.remove(key);
                }
              }
              for (final id in ids) {
                for (final entry in {
                  'VideoLikes': 'like',
                  'Comments': 'comment',
                  'VideoShares': 'share',
                }.entries) {
                  final key = 'video:$id:${entry.key}';
                  if (!subscriptions.containsKey(key)) {
                    watch(
                      key,
                      db.collection(entry.key).where('videoId', isEqualTo: id),
                      entry.value,
                    );
                  }
                }
              }
              emit();
            },
            onError: (Object error, StackTrace stack) {
              if (!stopped) output.addError(error, stack);
            },
          );
    },
    onCancel: () async {
      stopped = true;
      await Future.wait(subscriptions.values.map((s) => s.cancel()));
    },
  );
  return output.stream;
}
