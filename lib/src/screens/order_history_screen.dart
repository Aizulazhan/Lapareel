import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser!.uid;
    final orders = FirebaseFirestore.instance
        .collection('Orders')
        .where('userId', isEqualTo: userId)
        .limit(30)
        .snapshots();

    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        title: const Text('Order History'),
        backgroundColor: const Color(0xFFF8F7FC),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: orders,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _OrderHistoryMessage(
              icon: Icons.cloud_off_outlined,
              title: 'Could not load orders',
              subtitle:
                  'Check your connection and Firestore access.\n${snapshot.error}',
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF6C63FF)),
            );
          }
          final documents = snapshot.data?.docs.toList() ?? [];
          documents.sort((a, b) {
            final aDate = a.data()['orderDate'];
            final bDate = b.data()['orderDate'];
            if (aDate is! Timestamp || bDate is! Timestamp) return 0;
            return bDate.compareTo(aDate);
          });
          if (documents.isEmpty) {
            return const _OrderHistoryMessage(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              subtitle: 'Your food orders will show up here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: documents.length,
            separatorBuilder: (_, _) => const SizedBox(height: 11),
            itemBuilder: (context, index) {
              final data = documents[index].data();
              final items = data['items'];
              final itemSummary = items is List
                  ? items
                        .whereType<Map>()
                        .map(
                          (item) =>
                              '${item['quantity'] ?? 1}× ${item['name'] ?? 'Item'}',
                        )
                        .join(', ')
                  : 'Food order';
              final date = data['orderDate'];
              final dateText = date is Timestamp
                  ? MaterialLocalizations.of(
                      context,
                    ).formatShortDate(date.toDate())
                  : 'Recently placed';

              return Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.restaurant,
                        color: Color(0xFF6C63FF),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data['restaurantName'] as String? ?? 'Restaurant',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            itemSummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF777586),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$dateText · ${data['isDemo'] == true ? 'Demo · payment simulated' : data['status'] ?? 'Confirmed'}',
                            style: const TextStyle(
                              color: Color(0xFF898796),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'RM ${((data['totalAmount'] as num?) ?? 0).toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Color(0xFF6C63FF),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _OrderHistoryMessage extends StatelessWidget {
  const _OrderHistoryMessage({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF6C63FF), size: 52),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF898796), height: 1.4),
          ),
        ],
      ),
    ),
  );
}
