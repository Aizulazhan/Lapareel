import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/liked_videos_service.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/profile_header.dart';
import '../widgets/notification_button.dart';
import '../widgets/profile_video_grid.dart';
import 'saved_videos_screen.dart';
import 'notifications_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    required this.user,
    required this.onUpload,
    required this.onOrders,
    super.key,
  });

  final User user;
  final VoidCallback onUpload;
  final VoidCallback onOrders;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _categories = [
    'Nasi',
    'Korean',
    'Desserts',
    'Drinks',
    'Western',
  ];
  final _selectedCategories = <String>{'Nasi', 'Korean'};
  bool _showLiked = false;
  bool _signingOut = false;
  Future<void> _editProfile() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EditProfileScreen(user: widget.user)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await AuthService().signOut();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not log out: $error')));
      }
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user.displayName?.trim().isNotEmpty == true
        ? widget.user.displayName!.trim()
        : 'Food Explorer';
    final videoQuery = FirebaseFirestore.instance
        .collection('Videos')
        .where('uploaderId', isEqualTo: widget.user.uid)
        .limit(30)
        .snapshots();
    final likedQuery = watchLikedVideos(
      FirebaseFirestore.instance,
      widget.user.uid,
    );

    void openNotifications() => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            NotificationsScreen(userId: widget.user.uid, userName: name),
      ),
    );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Edit profile',
          onPressed: _editProfile,
          icon: const Icon(Icons.edit_outlined, size: 22),
        ),
        actions: [
          NotificationButton(
            key: ValueKey(widget.user.uid),
            userId: widget.user.uid,
            onPressed: openNotifications,
          ),
          IconButton(
            tooltip: 'Create reel',
            onPressed: widget.onUpload,
            icon: const Icon(Icons.add_box_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Profile menu',
            icon: const Icon(Icons.menu_rounded),
            onSelected: (value) {
              if (value == 'saved') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SavedVideosScreen(),
                  ),
                );
              }
              if (value == 'orders') widget.onOrders();
              if (value == 'logout' && !_signingOut) _signOut();
              if (value == 'tastes') {
                showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => StatefulBuilder(
                    builder: (context, updateSheet) => SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Your tastes',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              children: _categories
                                  .map(
                                    (category) => FilterChip(
                                      label: Text(category),
                                      selected: _selectedCategories.contains(
                                        category,
                                      ),
                                      onSelected: (selected) {
                                        setState(() {
                                          if (selected) {
                                            _selectedCategories.add(category);
                                          } else {
                                            _selectedCategories.remove(
                                              category,
                                            );
                                          }
                                        });
                                        updateSheet(() {});
                                      },
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'saved', child: Text('Saved videos')),
              PopupMenuItem(value: 'orders', child: Text('Order history')),
              PopupMenuItem(value: 'tastes', child: Text('Your tastes')),
              PopupMenuItem(value: 'logout', child: Text('Log out')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ProfileHeader(
            userId: widget.user.uid,
            currentUserId: widget.user.uid,
            fallbackName: name,
            fallbackPhoto: widget.user.photoURL ?? '',
            onEdit: _editProfile,
          ),
          Row(
            children: [
              Expanded(
                child: _ProfileTab(
                  label: 'Videos',
                  selected: !_showLiked,
                  onTap: () => setState(() => _showLiked = false),
                ),
              ),
              Expanded(
                child: _ProfileTab(
                  label: 'Liked',
                  selected: _showLiked,
                  onTap: () => setState(() => _showLiked = true),
                ),
              ),
            ],
          ),
          const Divider(height: 1, thickness: 0.5),
          ProfileVideoGrid(
            stream: videoQuery,
            videoStream: _showLiked ? likedQuery : null,
            liked: _showLiked,
            allowDelete: true,
            ownerId: widget.user.uid,
          ),
        ],
      ),
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? Colors.black : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Tooltip(
          message: label,
          child: Icon(
            label == 'Videos'
                ? Icons.grid_on_rounded
                : Icons.favorite_border_rounded,
            size: 23,
            color: selected ? Colors.black : Colors.grey,
          ),
        ),
      ),
    ),
  );
}
