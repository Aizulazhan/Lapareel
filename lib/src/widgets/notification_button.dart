import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/notifications_service.dart';

class NotificationButton extends StatefulWidget {
  const NotificationButton({
    super.key,
    required this.userId,
    required this.onPressed,
    this.firestore,
  });
  final String userId;
  final VoidCallback onPressed;
  final FirebaseFirestore? firestore;
  @override
  State<NotificationButton> createState() => _NotificationButtonState();
}

class _NotificationButtonState extends State<NotificationButton> {
  late final _db = widget.firestore ?? FirebaseFirestore.instance;
  late final _activity = watchNotifications(_db, widget.userId);
  late final _reads = _db
      .collection('Users')
      .doc(widget.userId)
      .collection('NotificationReads')
      .snapshots();
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<ActivityNotification>>(
        stream: _activity,
        builder: (context, activity) =>
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _reads,
              builder: (context, reads) {
                final readAt = {
                  for (final doc
                      in reads.data?.docs ??
                          <QueryDocumentSnapshot<Map<String, dynamic>>>[])
                    doc.id: doc.data()['readAt'] as Timestamp?,
                };
                final count =
                    activity.hasError || reads.hasError || !reads.hasData
                    ? 0
                    : (activity.data ?? [])
                          .where((item) => !item.isRead(readAt[item.id]))
                          .length;
                return IconButton(
                  tooltip: count == 0
                      ? 'Notifications'
                      : 'Notifications, $count unread',
                  onPressed: widget.onPressed,
                  icon: Badge(
                    isLabelVisible: count > 0,
                    backgroundColor: Colors.red,
                    textColor: Colors.white,
                    label: Text(count > 99 ? '99+' : '$count'),
                    child: const Icon(Icons.notifications_none_rounded),
                  ),
                );
              },
            ),
      );
}
