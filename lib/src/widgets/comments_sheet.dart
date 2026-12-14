import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../screens/public_profile_screen.dart';

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({
    required this.videoId,
    required this.userId,
    required this.userName,
    this.firestore,
    this.highlightedCommentId,
    super.key,
  });
  final FirebaseFirestore? firestore;
  final String? highlightedCommentId;
  final String videoId;
  final String userId;
  final String userName;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _comments = (widget.firestore ?? FirebaseFirestore.instance)
      .collection('Comments')
      .where('videoId', isEqualTo: widget.videoId)
      .snapshots();
  late final _video = (widget.firestore ?? FirebaseFirestore.instance)
      .collection('Videos')
      .doc(widget.videoId)
      .snapshots();
  bool _posting = false;
  String? _parentId;
  String? _replyName;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    final text = _text.text.trim();
    if (_posting || text.isEmpty) return;
    setState(() {
      _posting = true;
      _error = null;
    });
    try {
      await (widget.firestore ?? FirebaseFirestore.instance)
          .collection('Comments')
          .add({
            'videoId': widget.videoId,
            'userId': widget.userId,
            'userName': widget.userName,
            'text': text,
            'createdAt': FieldValue.serverTimestamp(),
            if (_parentId != null) 'parentId': _parentId,
            if (_replyName != null) 'replyToName': _replyName,
          });
      if (!mounted) return;
      _text.clear();
      setState(() {
        _parentId = null;
        _replyName = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not post. Please try again. The original comment may have been deleted.',
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _reply(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    setState(() {
      _parentId = doc.data()['parentId'] as String? ?? doc.id;
      _replyName = doc.data()['userName'] as String? ?? 'Food Explorer';
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const Text(
                  'Comments',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Expanded(
                  child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                    stream: _video,
                    builder: (context, videoSnapshot) =>
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: _comments,
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return const Center(
                                child: Text(
                                  'Could not load comments. Please reopen this panel to retry.',
                                ),
                              );
                            }
                            if (!snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            final authorId =
                                videoSnapshot.data?.data()?['uploaderId']
                                    as String?;
                            final docs = snapshot.data!.docs.toList()
                              ..sort((a, b) {
                                final first =
                                    a.data()['createdAt'] as Timestamp?;
                                final second =
                                    b.data()['createdAt'] as Timestamp?;
                                return (first?.millisecondsSinceEpoch ??
                                        8640000000000000)
                                    .compareTo(
                                      second?.millisecondsSinceEpoch ??
                                          8640000000000000,
                                    );
                              });
                            final roots = docs
                                .where((d) => d.data()['parentId'] == null)
                                .toList();
                            final target = docs
                                .where(
                                  (doc) =>
                                      doc.id == widget.highlightedCommentId,
                                )
                                .firstOrNull;
                            final targetRoot =
                                target?.data()['parentId'] as String? ??
                                target?.id;
                            roots.sort(
                              (a, b) => a.id == b.id
                                  ? 0
                                  : a.id == targetRoot
                                  ? -1
                                  : b.id == targetRoot
                                  ? 1
                                  : 0,
                            );
                            final rows = <Widget>[];
                            for (final root in roots) {
                              final replies = docs
                                  .where((d) => d.data()['parentId'] == root.id)
                                  .toList();
                              replies.sort(
                                (a, b) => a.id == b.id
                                    ? 0
                                    : a.id == widget.highlightedCommentId
                                    ? -1
                                    : b.id == widget.highlightedCommentId
                                    ? 1
                                    : 0,
                              );
                              if (root.data()['deleted'] == true) {
                                continue;
                              }
                              rows.add(
                                _CommentRow(
                                  key: ValueKey(root.id),
                                  doc: root,
                                  highlighted:
                                      root.id == widget.highlightedCommentId,
                                  authorId: authorId,
                                  firestore:
                                      widget.firestore ??
                                      FirebaseFirestore.instance,
                                  userId: widget.userId,
                                  userName: widget.userName,
                                  onReply: _posting ? null : () => _reply(root),
                                ),
                              );
                              for (final reply in replies.where(
                                (d) => d.data()['deleted'] != true,
                              )) {
                                rows.add(
                                  Padding(
                                    padding: const EdgeInsets.only(left: 28),
                                    child: _CommentRow(
                                      key: ValueKey(reply.id),
                                      doc: reply,
                                      highlighted:
                                          reply.id ==
                                          widget.highlightedCommentId,
                                      authorId: authorId,
                                      firestore:
                                          widget.firestore ??
                                          FirebaseFirestore.instance,
                                      userId: widget.userId,
                                      userName: widget.userName,
                                      onReply:
                                          _posting ||
                                              root.data()['deleted'] == true
                                          ? null
                                          : () => _reply(reply),
                                    ),
                                  ),
                                );
                              }
                            }
                            if (rows.isEmpty) {
                              return const Center(
                                child: Text('Be the first to comment.'),
                              );
                            }
                            return ListView(children: rows);
                          },
                        ),
                  ),
                ),
                if (_replyName != null)
                  Row(
                    children: [
                      Expanded(child: Text('Replying to $_replyName')),
                      IconButton(
                        tooltip: 'Cancel reply',
                        onPressed: _posting
                            ? null
                            : () => setState(() {
                                _parentId = null;
                                _replyName = null;
                              }),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _text,
                        focusNode: _focus,
                        enabled: !_posting,
                        maxLength: 300,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _post(),
                        decoration: InputDecoration(
                          hintText: _parentId == null
                              ? 'Add a comment…'
                              : 'Write a reply…',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Post comment',
                      onPressed: _posting ? null : _post,
                      icon: _posting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentRow extends StatefulWidget {
  const _CommentRow({
    required this.doc,
    required this.authorId,
    required this.firestore,
    required this.userId,
    required this.userName,
    this.onReply,
    this.highlighted = false,
    super.key,
  });
  final bool highlighted;
  final String? authorId;
  final FirebaseFirestore firestore;
  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final String userId;
  final String userName;
  final VoidCallback? onReply;
  @override
  State<_CommentRow> createState() => _CommentRowState();
}

class _CommentRowState extends State<_CommentRow> {
  bool _busy = false;
  late final _profile = widget.firestore
      .collection('Profiles')
      .doc(widget.doc.data()['userId'] as String)
      .snapshots();
  late final _likes = widget.firestore
      .collection('CommentLikes')
      .where('commentId', isEqualTo: widget.doc.id)
      .snapshots();

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update comment. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your comment?'),
        content: const Text(
          'This comment and all its replies will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      const deletion = {
        'deleted': true,
        'text': '',
        'userName': '',
        'replyToName': '',
      };
      await widget.doc.reference.update(deletion);
      if (widget.doc.data()['parentId'] == null) {
        final replies = await widget.firestore
            .collection('Comments')
            .where('parentId', isEqualTo: widget.doc.id)
            .get();
        for (var offset = 0; offset < replies.docs.length; offset += 400) {
          final batch = widget.firestore.batch();
          for (final reply in replies.docs.skip(offset).take(400)) {
            batch.update(reply.reference, deletion);
          }
          await batch.commit();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.doc.data();
    if (data['deleted'] == true) {
      return const ListTile(
        title: Text('Comment deleted', style: TextStyle(color: Colors.grey)),
      );
    }
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profile,
      builder: (context, profileSnapshot) {
        final currentName =
            (profileSnapshot.data?.data()?['displayName'] as String?)?.trim();
        final displayName = currentName != null && currentName.isNotEmpty
            ? currentName
            : data['userName'] as String? ?? 'Food Explorer';
        void openProfile() => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PublicProfileScreen(
              userId: data['userId'] as String,
              currentUserId: widget.userId,
            ),
          ),
        );
        return Container(
          color: widget.highlighted ? const Color(0xFFFFF1D6) : null,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: _profile,
                builder: (context, snapshot) {
                  final image =
                      snapshot.data?.data()?['profileImageUrl'] as String? ??
                      '';
                  return Semantics(
                    button: true,
                    label: 'View profile of ${data['userName']}',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PublicProfileScreen(
                            userId: data['userId'] as String,
                            currentUserId: widget.userId,
                          ),
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: const Color(0xFFF0EFF5),
                        child: ClipOval(
                          child: image.isEmpty
                              ? const Icon(
                                  Icons.person,
                                  color: Colors.grey,
                                  size: 24,
                                )
                              : Image.network(
                                  image,
                                  width: 38,
                                  height: 38,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, error, stack) => const Icon(
                                    Icons.person,
                                    color: Colors.grey,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InkWell(
                          onTap: openProfile,
                          child: Text(
                            displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: Color(0xFF777780),
                            ),
                          ),
                        ),
                        if (data['userId'] == widget.authorId)
                          const Text(
                            'Author',
                            style: TextStyle(
                              color: Color(0xFF2196F3),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if ((data['replyToName'] as String? ?? '').isNotEmpty)
                      Text(
                        'Reply to ${data['replyToName']}',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    Text(
                      data['text'] as String? ?? '',
                      style: const TextStyle(fontSize: 14, height: 1.35),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: widget.onReply,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            alignment: Alignment.centerLeft,
                            foregroundColor: Colors.grey,
                          ),
                          child: const Text(
                            'Reply',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        if (data['userId'] == widget.userId)
                          IconButton(
                            tooltip: 'Delete comment',
                            constraints: const BoxConstraints.tightFor(
                              width: 40,
                              height: 32,
                            ),
                            padding: EdgeInsets.zero,
                            onPressed: _busy ? null : _delete,
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 17,
                              color: Colors.grey,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _likes,
                builder: (context, snapshot) {
                  final likes = snapshot.data?.docs ?? [];
                  final liked = likes.any(
                    (d) => d.data()['actorId'] == widget.userId,
                  );
                  return TextButton(
                    onPressed: _busy || !snapshot.hasData || snapshot.hasError
                        ? null
                        : () => _run(() async {
                            final ref = widget.firestore
                                .collection('CommentLikes')
                                .doc('${widget.doc.id}_${widget.userId}');
                            if (liked) {
                              await ref.delete();
                            } else {
                              await ref.set({
                                'commentId': widget.doc.id,
                                'videoId': data['videoId'],
                                'recipientId': data['userId'],
                                'actorId': widget.userId,
                                'actorName': widget.userName,
                                'read': false,
                                'createdAt': FieldValue.serverTimestamp(),
                              });
                            }
                          }),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 48),
                      padding: EdgeInsets.zero,
                      foregroundColor: Colors.grey,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          liked ? Icons.favorite : Icons.favorite_border,
                          size: 21,
                          color: liked ? Colors.red : Colors.grey,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          snapshot.hasError ? '–' : '${likes.length}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
