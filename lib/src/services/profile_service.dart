import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileService {
  ProfileService(this.firestore);
  final FirebaseFirestore firestore;

  Future<void> save({
    required String userId,
    required String name,
    required String username,
    required String bio,
    required String photoUrl,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 50 ||
        bio.trim().length > 160 ||
        (username.isNotEmpty &&
            !RegExp(r'^[a-z0-9_.]{3,24}$').hasMatch(username))) {
      throw ArgumentError('Check the name, username and bio.');
    }
    final batch = firestore.batch();
    batch.set(firestore.collection('Users').doc(userId), {
      'userId': userId,
      'displayName': name.trim(),
      'username': username,
      'bio': bio.trim(),
      'profileImageUrl': photoUrl,
    }, SetOptions(merge: true));
    // Usernames are deliberately never written to public profiles.
    batch.set(firestore.collection('Profiles').doc(userId), {
      'userId': userId,
      'displayName': name.trim(),
      'bio': bio.trim(),
      'profileImageUrl': photoUrl,
    }, SetOptions(merge: true));
    await batch.commit();
  }
}
