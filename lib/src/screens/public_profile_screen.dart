import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/video_post.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_video_grid.dart';
import '../widgets/video_post_page.dart';
import '../widgets/comments_sheet.dart';
import '../widgets/follow_button.dart';

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
    required this.userId,
    required this.currentUserId,
    super.key,
  });

  final String userId;
  final String currentUserId;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;
    final userStream = firestore
        .collection('Profiles')
        .doc(widget.userId)
        .snapshots();
    final videos = firestore
        .collection('Videos')
        .where('uploaderId', isEqualTo: widget.userId)
        .limit(60)
        .snapshots();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: userStream,
        builder: (context, userSnapshot) {
          if (userSnapshot.hasError) {
            return Center(
              child: Text('Could not load profile: ${userSnapshot.error}'),
            );
          }
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
            );
          }
          final userData = userSnapshot.data?.data();
          if (userData == null) {
            return const Center(child: Text('This profile is unavailable.'));
          }
          final name = (userData['displayName'] as String? ?? '').trim();
          final displayName = name.isNotEmpty ? name : 'Food Explorer';
          final photoUrl = userData['profileImageUrl'] as String? ?? '';
          final isSelf = widget.currentUserId == widget.userId;

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              ProfileHeader(
                userId: widget.userId,
                currentUserId: widget.currentUserId,
                fallbackName: displayName,
                fallbackPhoto: photoUrl,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    if (!isSelf) ...[
                      const SizedBox(height: 16),
                      FollowButton(
                        userId: widget.userId,
                        currentUserId: widget.currentUserId,
                        name: displayName,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(Icons.grid_on_rounded, size: 23),
                ),
              ),
              const Divider(height: 1, thickness: 0.5),
              const SizedBox(height: 10),
              ProfileVideoGrid(
                stream: videos,
                liked: false,
                ownerId: widget.currentUserId,
                allowDelete: isSelf,
              ),
            ],
          );
        },
      ),
    );
  }
}

class ProfileVideoViewer extends StatefulWidget {
  const ProfileVideoViewer({
    super.key,
    required this.videos,
    required this.initialIndex,
    required this.currentUserId,
    this.initialCommentId,
    this.currentUserName = 'Food Explorer',
    this.firestore,
  });

  final List<VideoPost> videos;
  final int initialIndex;
  final String currentUserId;
  final String? initialCommentId;
  final String currentUserName;
  final FirebaseFirestore? firestore;

  @override
  State<ProfileVideoViewer> createState() => ProfileVideoViewerState();
}

class ProfileVideoViewerState extends State<ProfileVideoViewer> {
  late bool _commentsOpen = widget.initialCommentId != null;
  late int _currentIndex = widget.initialIndex;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    if (widget.initialCommentId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => CommentsSheet(
            firestore: widget.firestore,
            videoId: widget.videos[widget.initialIndex].id,
            userId: widget.currentUserId,
            userName: widget.currentUserName,
            highlightedCommentId: widget.initialCommentId,
          ),
        );
        if (mounted) setState(() => _commentsOpen = false);
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: widget.videos.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) => VideoPostPage(
                key: ValueKey(widget.videos[index].id),
                video: widget.videos[index],
                userId: widget.currentUserId,
                active: index == _currentIndex && !_commentsOpen,
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
