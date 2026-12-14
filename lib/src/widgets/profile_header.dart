import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../screens/public_profile_screen.dart';
import 'profile_photo_viewer.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.userId,
    required this.currentUserId,
    this.fallbackName = 'Food Explorer',
    this.fallbackPhoto = '',
    this.onEdit,
    this.onPhoto,
    this.uploadingPhoto = false,
  });
  final String userId, currentUserId, fallbackName, fallbackPhoto;
  final VoidCallback? onPhoto, onEdit;
  final bool uploadingPhoto;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('Profiles')
            .doc(userId)
            .snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data();
          final name = (data?['displayName'] as String? ?? fallbackName).trim();
          final photo = data?['profileImageUrl'] as String? ?? fallbackPhoto;
          final bio = (data?['bio'] as String? ?? '').trim();
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            child: Column(
              children: [
                ProfileAvatar(url: photo, radius: 45),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name.isEmpty ? 'Food Explorer' : name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (onEdit != null) ...[
                      const SizedBox(width: 10),
                      TextButton(
                        onPressed: onEdit,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.black,
                          backgroundColor: const Color(0xFFF3F3F3),
                          minimumSize: const Size(48, 30),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text('Edit'),
                      ),
                    ],
                  ],
                ),
                if (userId == currentUserId)
                  StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: FirebaseFirestore.instance
                        .collection('Users')
                        .doc(userId)
                        .snapshots(),
                    builder: (context, private) {
                      final username =
                          private.data?.data()?['username'] as String? ?? '';
                      return username.isEmpty
                          ? const SizedBox.shrink()
                          : Text(
                              '@$username',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            );
                    },
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _stat(context, 'Following', 'Follows', 'followerId'),
                    _stat(context, 'Followers', 'Follows', 'followingId'),
                    _stat(context, 'Videos', 'Videos', 'uploaderId'),
                  ],
                ),
                if (bio.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    bio,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
                ],
              ],
            ),
          );
        },
      );

  Widget _stat(
    BuildContext context,
    String label,
    String collection,
    String field,
  ) => Expanded(
    child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .where(field, isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) => InkWell(
        onTap: collection == 'Follows'
            ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FollowListScreen(
                    userId: userId,
                    currentUserId: currentUserId,
                    following: label == 'Following',
                  ),
                ),
              )
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Text(
                snapshot.hasError
                    ? '—'
                    : snapshot.hasData
                    ? '${snapshot.data!.docs.length}'
                    : '…',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.url, this.radius = 24});
  final String url;
  final double radius;
  @override
  Widget build(BuildContext context) => Semantics(
    button: url.isNotEmpty,
    label: 'View profile photo',
    child: GestureDetector(
      onTap: url.isEmpty ? null : () => showProfilePhoto(context, url),
      child: ClipOval(
        child: SizedBox(
          width: radius * 2,
          height: radius * 2,
          child: url.isEmpty
              ? _placeholder()
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _placeholder(),
                ),
        ),
      ),
    ),
  );
  Widget _placeholder() => ColoredBox(
    color: const Color(0xFFF1F1F1),
    child: Icon(Icons.person, size: radius, color: Colors.grey),
  );
}

class FollowListScreen extends StatelessWidget {
  const FollowListScreen({
    super.key,
    required this.userId,
    required this.currentUserId,
    required this.following,
  });
  final String userId, currentUserId;
  final bool following;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      title: Text(following ? 'Following' : 'Followers'),
      backgroundColor: Colors.white,
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('Follows')
          .where(following ? 'followerId' : 'followingId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('Could not load people. Please try again.'),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final ids = snapshot.data!.docs
            .map(
              (doc) =>
                  doc.data()[following ? 'followingId' : 'followerId']
                      as String,
            )
            .toSet()
            .toList();
        if (ids.isEmpty) {
          return Center(
            child: Text(
              following ? 'Not following anyone yet.' : 'No followers yet.',
            ),
          );
        }
        return ListView.builder(
          itemCount: ids.length,
          itemBuilder: (context, index) =>
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('Profiles')
                    .doc(ids[index])
                    .snapshots(),
                builder: (context, profile) {
                  final data = profile.data?.data();
                  final name = (data?['displayName'] as String? ?? '').trim();
                  return ListTile(
                    leading: ProfileAvatar(
                      url: data?['profileImageUrl'] as String? ?? '',
                    ),
                    title: Text(
                      name.isNotEmpty
                          ? name
                          : profile.hasError
                          ? 'Could not load profile'
                          : profile.hasData
                          ? 'Food Explorer'
                          : 'Loading…',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PublicProfileScreen(
                          userId: ids[index],
                          currentUserId: currentUserId,
                        ),
                      ),
                    ),
                  );
                },
              ),
        );
      },
    ),
  );
}
