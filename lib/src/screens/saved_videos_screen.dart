import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SavedVideosScreen extends StatelessWidget {
  const SavedVideosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final savedVideos = FirebaseFirestore.instance
        .collection('Interactions')
        .where('userId', isEqualTo: userId)
        .where('saved', isEqualTo: true)
        .limit(50)
        .snapshots();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('Saved Videos'),
        backgroundColor: const Color(0xFFF8F7FC),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: savedVideos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load saved videos: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
            );
          }
          final videos = snapshot.data?.docs ?? [];
          if (videos.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bookmark_border_rounded,
                      color: Color(0xFF6C63FF),
                      size: 54,
                    ),
                    SizedBox(height: 14),
                    Text(
                      'No saved reels yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 7),
                    Text(
                      'Tap Save on a reel to keep it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF898796)),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: videos.length,
            separatorBuilder: (_, _) => const SizedBox(height: 9),
            itemBuilder: (context, index) {
              final data = videos[index].data();
              final videoId = data['videoId'] as String? ?? '';
              return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance
                    .collection('Videos')
                    .doc(videoId)
                    .get(),
                builder: (context, videoSnapshot) {
                  final video = videoSnapshot.data?.data();
                  return ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.play_circle_fill_rounded,
                        color: Color(0xFF6C63FF),
                      ),
                    ),
                    title: Text(
                      video?['title'] as String? ?? 'Saved food reel',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      video?['category'] as String? ?? 'Food video',
                      style: const TextStyle(color: Color(0xFF898796)),
                    ),
                    trailing: const Icon(
                      Icons.bookmark,
                      color: Color(0xFF6C63FF),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
