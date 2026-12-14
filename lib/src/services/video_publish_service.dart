import 'package:cloud_firestore/cloud_firestore.dart';

/// A lost upload acknowledgement must not reset an administrator decision.
Future<void> createPendingVideo(
  DocumentReference<Map<String, dynamic>> ref,
  Map<String, dynamic> data,
) => ref.firestore.runTransaction((transaction) async {
  if ((await transaction.get(ref)).exists) return;
  transaction.set(ref, {...data, 'moderationStatus': 'pending'});
});
