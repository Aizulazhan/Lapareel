import 'package:flutter/material.dart';

import '../models/cart.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({
    required this.orderId,
    required this.restaurantName,
    required this.lines,
    required this.total,
    required this.onHome,
    this.fulfilmentMethod = 'delivery',
    super.key,
  });

  final String orderId;
  final String restaurantName;
  final List<CartLine> lines;
  final double total;
  final VoidCallback onHome;
  final String fulfilmentMethod;

  @override
  Widget build(BuildContext context) {
    final shortId = orderId.length > 8 ? orderId.substring(0, 8) : orderId;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
          children: [
            Center(
              child: Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: const Color(0xFF6C63FF).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Color(0xFF6C63FF),
                  size: 48,
                ),
              ),
            ),
            const SizedBox(height: 19),
            const Text(
              'Demo order placed! 🎉',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 7),
            const Text(
              'Your simulated payment is complete.\nNo money was charged and no food will be delivered.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF898796), height: 1.4),
            ),
            const SizedBox(height: 22),
            Text(
              fulfilmentMethod == 'pickup'
                  ? 'Selected: pickup (demo)'
                  : 'Selected: delivery (demo)',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                children: [
                  const Text(
                    'Order ID',
                    style: TextStyle(color: Color(0xFF898796), fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  SelectableText(
                    '#LPR-${shortId.toUpperCase()}',
                    style: const TextStyle(
                      color: Color(0xFF6C63FF),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Order Summary',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  ...lines.map(
                    (line) => Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${line.quantity}× ${line.food.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text('RM ${line.subtotal.toStringAsFixed(2)}'),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 18),
                  Row(
                    children: [
                      const Text(
                        'Total Paid',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Text(
                        'RM ${total.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFF6C63FF),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.schedule, color: Color(0xFF6C63FF)),
                      SizedBox(width: 9),
                      Text('Payment'),
                      Spacer(),
                      Text(
                        'Simulated',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _OrderStep(
                    title: 'Demo order saved',
                    subtitle: '$restaurantName · fictional restaurant',
                    state: _OrderStepState.done,
                  ),
                  _OrderStep(
                    title: 'Payment simulated',
                    subtitle: 'No money was charged',
                    state: _OrderStepState.done,
                  ),
                  const _OrderStep(
                    title: 'Demo complete',
                    subtitle: 'This order will not be prepared or delivered',
                    state: _OrderStepState.done,
                    isLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                onHome();
              },
              icon: const Icon(Icons.home_rounded),
              label: const Text('Back to Home'),
            ),
            const SizedBox(height: 9),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                onHome();
              },
              child: const Text('Discover More Food 🍜'),
            ),
          ],
        ),
      ),
    );
  }
}

enum _OrderStepState { done, current, upcoming }

class _OrderStep extends StatelessWidget {
  const _OrderStep({
    required this.title,
    required this.subtitle,
    required this.state,
    this.isLast = false,
  });

  final String title;
  final String subtitle;
  final _OrderStepState state;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      _OrderStepState.done => const Color(0xFF27936B),
      _OrderStepState.current => const Color(0xFF6C63FF),
      _OrderStepState.upcoming => const Color(0xFFB9B7C4),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Icon(
                  state == _OrderStepState.done
                      ? Icons.check_circle
                      : Icons.circle,
                  color: color,
                  size: state == _OrderStepState.done ? 19 : 14,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: const Color(0xFFE8E6F0),
                      margin: const EdgeInsets.symmetric(vertical: 3),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: color, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF898796),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
