import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/comments_sheet.dart';
import '../services/notifications_service.dart';
import '../models/video_post.dart';
import 'public_profile_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    required this.userId,
    required this.userName,
    this.firestore,
    super.key,
  });
  final FirebaseFirestore? firestore;
  final String userId, userName;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final _db = widget.firestore ?? FirebaseFirestore.instance;
  late final _notifications = watchNotifications(_db, widget.userId);
  late final _reads = _db
      .collection('Users')
      .doc(widget.userId)
      .collection('NotificationReads');
  late final _readStream = _reads.snapshots();
  final _seenOnOpen = <String>{};
  String _eventKey(ActivityNotification item) =>
      '${item.id}:${item.createdAt?.microsecondsSinceEpoch ?? 0}';

  void _markVisibleRead(
    List<ActivityNotification> items,
    Map<String, Timestamp?> readAt,
  ) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final unread = items
        .where(
          (item) =>
              !item.isRead(readAt[item.id]) &&
              !_seenOnOpen.contains(_eventKey(item)),
        )
        .toList();
    if (unread.isEmpty) return;
    _seenOnOpen.addAll(unread.map(_eventKey));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final item in unread) {
        _markRead(item);
      }
    });
  }

  Future<void> _open(ActivityNotification item) async {
    try {
      // Read receipts must not block navigation when the device is offline.
      if (!mounted) return;
      if (item.kind == 'follow') {
        _markRead(item);
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PublicProfileScreen(
              userId: item.actorId,
              currentUserId: widget.userId,
            ),
          ),
        );
      } else {
        final videos = await _db
            .collection('Videos')
            .where(FieldPath.documentId, isEqualTo: item.videoId)
            .get();
        if (!mounted) return;
        if (videos.docs.isEmpty && item.kind == 'commentLike') {
          _markRead(item);
          await showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => CommentsSheet(
              firestore: widget.firestore,
              videoId: item.videoId,
              userId: widget.userId,
              userName: widget.userName,
              highlightedCommentId: item.commentId,
            ),
          );
          return;
        }
        if (videos.docs.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This video is no longer available.')),
          );
          return;
        }
        _markRead(item);
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProfileVideoViewer(
              videos: [VideoPost.fromDocument(videos.docs.first)],
              initialIndex: 0,
              currentUserId: widget.userId,
              initialCommentId: item.kind == 'commentLike'
                  ? item.commentId
                  : null,
              currentUserName: widget.userName,
              firestore: widget.firestore,
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open notification. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _markRead(ActivityNotification item) async {
    try {
      await _reads.doc(item.id).set({'readAt': FieldValue.serverTimestamp()});
      if (item.kind == 'commentLike') {
        await _db
            .collection('CommentLikes')
            .doc(item.id.substring('commentLike_'.length))
            .update({'read': true});
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Opened notification. Read status could not sync yet.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notifications')),
    body: StreamBuilder<List<ActivityNotification>>(
      stream: _notifications,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Could not load notifications. Please try again later.',
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data!;
        if (items.isEmpty) {
          return const Center(child: Text('No notifications yet.'));
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _readStream,
          builder: (context, reads) {
            final readAt = {
              for (final doc
                  in reads.data?.docs ??
                      <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                doc.id: doc.data()['readAt'] as Timestamp?,
            };
            if (reads.hasData) _markVisibleRead(items, readAt);
            return ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final seen =
                    item.isRead(readAt[item.id]) ||
                    _seenOnOpen.contains(_eventKey(item));
                if (item.isUploadStatus) {
                  final icon = switch (item.uploadStatus) {
                    'processing' => Icons.hourglass_top_rounded,
                    'approved' => Icons.check_circle_outline,
                    'rejected' => Icons.cancel_outlined,
                    'review' => Icons.info_outline,
                    _ => Icons.cloud_done_outlined,
                  };
                  final title = (item.data['title'] as String? ?? '').trim();
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFF0EDFF),
                      child: Icon(icon, color: const Color(0xFF6C63FF)),
                    ),
                    title: Text(
                      item.uploadTitle,
                      style: TextStyle(
                        fontWeight: seen ? FontWeight.normal : FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (title.isNotEmpty) title,
                        item.uploadMessage,
                      ].join('\n'),
                    ),
                    trailing: seen
                        ? null
                        : const Icon(
                            Icons.circle,
                            size: 10,
                            color: Color(0xFF6C63FF),
                          ),
                    onTap: () => _open(item),
                  );
                }
                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: _db
                      .collection('Profiles')
                      .doc(item.actorId)
                      .snapshots(),
                  builder: (context, profile) {
                    final name =
                        profile.data?.data()?['displayName'] as String? ??
                        item.actorName;
                    final icon = switch (item.kind) {
                      'comment' => Icons.chat_bubble_outline,
                      'share' => Icons.share_outlined,
                      'follow' => Icons.person_add_alt_1,
                      _ => Icons.favorite,
                    };
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFF0EDFF),
                        child: Icon(icon, color: const Color(0xFF6C63FF)),
                      ),
                      title: Text(
                        '$name ${item.action}',
                        style: TextStyle(
                          fontWeight: seen
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        item.kind == 'comment'
                            ? item.data['text'] as String? ?? ''
                            : item.kind == 'follow'
                            ? 'Tap to view profile'
                            : item.kind == 'commentLike'
                            ? 'Tap to view comments'
                            : 'Tap to view video',
                      ),
                      trailing: seen
                          ? null
                          : const Icon(
                              Icons.circle,
                              size: 10,
                              color: Color(0xFF6C63FF),
                            ),
                      onTap: () => _open(item),
                    );
                  },
                );
              },
            );
          },
        );
      },
    ),
  );
}
