import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/video_post.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../screens/video_editor_screen.dart';
import '../services/media_storage_service.dart';
import '../screens/public_profile_screen.dart';

class ProfileVideoGrid extends StatelessWidget {
  const ProfileVideoGrid({
    super.key,
    required this.stream,
    this.videoStream,
    required this.liked,
    required this.ownerId,
    this.allowDelete = false,
  });

  final Stream<QuerySnapshot<Map<String, dynamic>>> stream;
  final Stream<List<DocumentSnapshot<Map<String, dynamic>>>>? videoStream;
  final bool liked;
  final bool allowDelete;
  final String ownerId;

  Future<void> _deleteVideo(
    BuildContext context,
    DocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete video?'),
        content: const Text(
          'This will remove the video from your profile and the home feed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB3261E),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await document.reference.delete();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Video deleted.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete video: $error')),
        );
      }
    }
  }

  Future<void> _changeCover(
    BuildContext context,
    DocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    Directory? temp;
    try {
      temp = await Directory.systemTemp.createTemp('lapareel_cover_');
      final file = File('${temp.path}/video.mp4');
      final response = await http.get(
        Uri.parse(document.data()!['videoUrl'] as String),
      );
      if (response.statusCode != 200) throw StateError('Could not load video');
      await file.writeAsBytes(response.bodyBytes);
      if (!context.mounted) return;
      final bytes = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => VideoCoverScreen(path: file.path)),
      );
      if (bytes == null) return;
      final url = await MediaStorageService().uploadVideoCover(
        userId: ownerId,
        bytes: bytes,
        fileName: 'cover.jpg',
      );
      await document.reference.update({'thumbnailUrl': url});
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Cover updated.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update cover: $error')),
        );
      }
    } finally {
      if (temp != null) await temp.delete(recursive: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
      stream: videoStream ?? stream.map((snapshot) => snapshot.docs),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Could not load videos: ${snapshot.error}',
              style: const TextStyle(color: Color(0xFFB3261E)),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
            ),
          );
        }
        final documents = snapshot.data ?? [];
        if (documents.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(
              liked
                  ? 'Liked videos will appear here.'
                  : 'No videos posted yet.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF898796)),
            ),
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: documents.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
            childAspectRatio: 0.7,
          ),
          itemBuilder: (context, index) {
            final document = documents[index];
            return _tile(context, document);
          },
        );
      },
    );
  }

  Widget _tile(
    BuildContext context,
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data()!;
    return Stack(
      children: [
        Positioned.fill(
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
              borderRadius: BorderRadius.zero,
              image: (data['thumbnailUrl'] as String? ?? '').isEmpty
                  ? null
                  : DecorationImage(
                      image: NetworkImage(data['thumbnailUrl'] as String),
                      fit: BoxFit.cover,
                    ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Color(0xFF6C63FF),
                  size: 25,
                ),
                const SizedBox(height: 5),
                Text(
                  data['title'] as String? ?? 'Food video',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    backgroundColor: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ProfileVideoViewer(
                    videos: [
                      VideoPost(
                        id: document.id,
                        uploaderId: data['uploaderId'] as String? ?? '',
                        title: data['title'] as String? ?? '',
                        description: data['description'] as String? ?? '',
                        category: data['category'] as String? ?? '',
                        videoUrl: data['videoUrl'] as String? ?? '',
                        likesCount: (data['likesCount'] as num?)?.toInt() ?? 0,
                        uploaderName: data['uploaderName'] as String? ?? '',
                      ),
                    ],
                    initialIndex: 0,
                    currentUserId: ownerId,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (allowDelete && !liked && data['uploaderId'] == ownerId)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Material(
              color: Colors.black87,
              child: InkWell(
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(
                      _reviewLabel(data['moderationStatus'] as String?),
                    ),
                    content: Text(
                      data['moderationReason'] as String? ??
                          'Only videos approved for food, drinks, ingredients, or cooking appear in Home. Your video remains available on your profile.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('OK'),
                      ),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 7,
                  ),
                  child: Text(
                    _reviewLabel(data['moderationStatus'] as String?),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        if (allowDelete && !liked && data['uploaderId'] == ownerId)
          Positioned(
            top: 0,
            right: 0,
            child: PopupMenuButton<String>(
              tooltip: 'Video options',
              color: Colors.white,
              icon: const Icon(Icons.more_horiz, color: Colors.black),
              onSelected: (value) {
                if (value == 'cover') {
                  _changeCover(context, document);
                } else {
                  _deleteVideo(context, document);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'cover', child: Text('Change cover')),
                PopupMenuItem(value: 'delete', child: Text('Delete video')),
              ],
            ),
          ),
      ],
    );
  }

  static String _reviewLabel(String? status) => switch (status) {
    'approved' => 'Approved for Home',
    'rejected' => 'Not approved',
    'review' => 'Needs review',
    'processing' => 'Awaiting admin review',
    _ => 'Awaiting admin review',
  };
}
