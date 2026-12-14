import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Follow canonical likes and live video documents, excluding deleted videos.
Stream<List<DocumentSnapshot<Map<String, dynamic>>>> watchLikedVideos(
  FirebaseFirestore firestore,
  String userId,
) {
  late StreamController<List<DocumentSnapshot<Map<String, dynamic>>>> output;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? likes;
  final watchers =
      <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  final videos = <String, DocumentSnapshot<Map<String, dynamic>>>{};
  var ids = <String>[];
  void emit() {
    if (output.isClosed || ids.any((id) => !videos.containsKey(id))) return;
    output.add(
      ids.map((id) => videos[id]!).where((doc) => doc.exists).toList(),
    );
  }

  output = StreamController(
    onListen: () {
      likes = firestore
          .collection('VideoLikes')
          .where('userId', isEqualTo: userId)
          .snapshots()
          .listen((snapshot) {
            ids = snapshot.docs
                .map((doc) => doc.data()['videoId'])
                .whereType<String>()
                .where((id) => id.isNotEmpty)
                .toSet()
                .toList();
            for (final id in watchers.keys.toList()) {
              if (!ids.contains(id)) {
                watchers.remove(id)?.cancel();
                videos.remove(id);
              }
            }
            for (final id in ids) {
              watchers.putIfAbsent(
                id,
                () => firestore.collection('Videos').doc(id).snapshots().listen(
                  (doc) {
                    if (!ids.contains(id)) return;
                    videos[id] = doc;
                    emit();
                  },
                  onError: output.addError,
                ),
              );
            }
            emit();
          }, onError: output.addError);
    },
    onCancel: () async {
      await likes?.cancel();
      await Future.wait(watchers.values.map((sub) => sub.cancel()));
    },
  );
  return output.stream;
}
