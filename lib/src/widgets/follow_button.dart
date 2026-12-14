import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class FollowButton extends StatefulWidget {
  const FollowButton({
    super.key,
    required this.userId,
    required this.currentUserId,
    required this.name,
    this.firestore,
  });
  final String userId, currentUserId, name;
  final FirebaseFirestore? firestore;
  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  late final _db = widget.firestore ?? FirebaseFirestore.instance;
  late final _outgoing = _db
      .collection('Follows')
      .doc('${widget.currentUserId}_${widget.userId}');
  late final _outgoingStream = _outgoing.snapshots();
  late final _incomingStream = _db
      .collection('Follows')
      .doc('${widget.userId}_${widget.currentUserId}')
      .snapshots();
  bool _busy = false;
  Future<void> _change(bool following) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (following) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Unfollow ${widget.name}?'),
            content: const Text(
              'Their videos will no longer appear in your Following feed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Unfollow'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        await _outgoing.delete();
      } else {
        await _db.runTransaction((tx) async {
          if (!(await tx.get(_outgoing)).exists) {
            tx.set(_outgoing, {
              'followerId': widget.currentUserId,
              'followingId': widget.userId,
              'createdAt': FieldValue.serverTimestamp(),
            });
          }
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              following
                  ? 'Unfollowed ${widget.name}.'
                  : 'You are now following ${widget.name}.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update follow. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.userId == widget.currentUserId) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _outgoingStream,
      builder: (context, outgoing) =>
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: _incomingStream,
            builder: (context, incoming) {
              final ready =
                  outgoing.hasData &&
                  incoming.hasData &&
                  !outgoing.hasError &&
                  !incoming.hasError;
              final following = outgoing.data?.exists ?? false;
              final followedBy = incoming.data?.exists ?? false;
              final label = following
                  ? (followedBy ? 'Friends' : 'Following')
                  : (followedBy ? 'Follow back' : 'Follow');
              return SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: !ready || _busy ? null : () => _change(following),
                  style: FilledButton.styleFrom(
                    backgroundColor: following
                        ? const Color(0xFFF0EFF5)
                        : const Color(0xFF6C63FF),
                    foregroundColor: following
                        ? const Color(0xFF292736)
                        : Colors.white,
                  ),
                  child: Text(
                    _busy
                        ? 'Please wait…'
                        : ready
                        ? label
                        : 'Loading…',
                  ),
                ),
              );
            },
          ),
    );
  }
}
