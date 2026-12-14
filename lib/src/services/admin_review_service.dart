import 'package:cloud_firestore/cloud_firestore.dart';
import 'food_catalog.dart';

class AdminReviewService {
  static const rejectionReasons = [
    'Non-food related',
    'Community guidelines violation',
    'Inappropriate content',
    'Spam or misleading content',
    'Duplicate upload',
  ];
  AdminReviewService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSubmissions() =>
      _db.collection('Videos').snapshots();

  Future<void> decide({
    required String videoId,
    required String reviewerId,
    required String expectedStatus,
    required bool approve,
    String? rejectionReason,
    String? foodId,
  }) async {
    if (!approve && !rejectionReasons.contains(rejectionReason)) {
      throw ArgumentError('Choose a rejection reason from the list.');
    }
    final reason = approve ? '' : rejectionReason!;
    final ref = _db.collection('Videos').doc(videoId);
    final food = foodId == null ? null : FoodCatalog.byId(foodId);
    if (foodId != null && food == null) {
      throw ArgumentError('Choose a food from the catalog.');
    }
    await _db.runTransaction((tx) async {
      final snapshot = await tx.get(ref);
      if (!snapshot.exists) throw StateError('This video was deleted.');
      final current =
          snapshot.data()!['moderationStatus'] as String? ?? 'pending';
      if (current != expectedStatus ||
          ['approved', 'rejected'].contains(current)) {
        throw StateError(
          'This submission has changed. Reopen it before reviewing.',
        );
      }
      tx.update(ref, {
        if (food != null) ...{
          'foodId': food.id,
          'dishName': food.name,
          'category': food.category,
        },
        'moderationStatus': approve ? 'approved' : 'rejected',
        'moderationReason': reason,
        'moderationModel': 'human-review',
        'moderatedBy': reviewerId,
        'moderatedAt': FieldValue.serverTimestamp(),
        'reviewToken': FieldValue.delete(),
        'reviewLeaseUntil': FieldValue.delete(),
      });
    });
  }
}
