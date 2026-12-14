import 'package:cloud_firestore/cloud_firestore.dart';

class VideoPost {
  const VideoPost({
    required this.id,
    required this.uploaderId,
    required this.title,
    required this.description,
    required this.category,
    required this.videoUrl,
    required this.likesCount,
    this.thumbnailUrl = '',
    this.uploaderName = '',
    this.dishName = '',
    this.foodId = '',
  });

  final String id;
  final String uploaderId;
  final String title;
  final String description;
  final String category;
  final String videoUrl;
  final String thumbnailUrl;
  final String uploaderName;
  final String dishName;
  final String foodId;
  final int likesCount;

  static bool isTikTokUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    return host == 'tiktok.com' || host.endsWith('.tiktok.com');
  }

  factory VideoPost.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return VideoPost(
      id: document.id,
      uploaderId: data['uploaderId'] as String? ?? '',
      title: data['title'] as String? ?? 'Untitled video',
      description: data['description'] as String? ?? '',
      category: data['category'] as String? ?? '',
      videoUrl: data['videoUrl'] as String? ?? '',
      thumbnailUrl: data['thumbnailUrl'] as String? ?? '',
      uploaderName: data['uploaderName'] as String? ?? '',
      dishName: data['dishName'] as String? ?? '',
      foodId: data['foodId'] as String? ?? '',
      likesCount: (data['likesCount'] as num?)?.toInt() ?? 0,
    );
  }
}
