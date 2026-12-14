import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/cart.dart';
import '../services/order_service.dart';
import 'order_confirmation_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({
    required this.userId,
    required this.cart,
    required this.onHome,
    required this.onCartChanged,
    this.orderService,
    super.key,
  });

  final String userId;
  final Cart cart;
  final VoidCallback onHome;
  final VoidCallback onCartChanged;
  final OrderService? orderService;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  String _fulfilment = 'delivery';
  double get _deliveryFee => _fulfilment == 'pickup' ? 0 : 2;
  final _promoController = TextEditingController();
  bool _promoApplied = false;
  bool _checkingOut = false;
  String? _error;
  String _paymentMethod = 'demo-card';

  double get _discount => _promoApplied ? 1.50 : 0;
  double get _total => (widget.cart.subtotal + _deliveryFee - _discount).clamp(
    0,
    double.infinity,
  );

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  Future<void> _checkout() async {
    if (widget.cart.isEmpty || _checkingOut) return;
    final lines = widget.cart.lines;
    final restaurant = widget.cart.restaurantName ?? 'Restaurant';
    final total = _total;
    setState(() {
      _checkingOut = true;
      _error = null;
    });
    try {
      final orderId = await (widget.orderService ?? OrderService()).placeOrder(
        userId: widget.userId,
        cart: widget.cart,
        totalAmount: total,
        promoDiscount: _discount,
        paymentMethod: _paymentMethod,
        fulfilmentMethod: _fulfilment,
      );
      widget.cart.clear();
      widget.onCartChanged();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => OrderConfirmationScreen(
            orderId: orderId,
            restaurantName: restaurant,
            lines: lines,
            total: total,
            onHome: widget.onHome,
            fulfilmentMethod: _fulfilment,
          ),
        ),
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () =>
              _error = 'Could not place order: ${error.message ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not place order: $error');
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  void _applyPromo() {
    final code = _promoController.text.trim().toUpperCase();
    setState(() {
      if (code == 'STUDENT10') {
        _promoApplied = true;
        _error = null;
      } else {
        _promoApplied = false;
        _error = 'Enter a valid promo code. Try STUDENT10.';
      }
    });
  }

  void _updateCart(VoidCallback change) {
    setState(change);
    widget.onCartChanged();
  }

  @override
  Widget build(BuildContext context) {
    final restaurant = widget.cart.restaurantName ?? 'Restaurant';
    return PopScope(
      canPop: !_checkingOut,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F7FC),
        appBar: AppBar(
          title: const Text('My Cart'),
          backgroundColor: const Color(0xFFF8F7FC),
          centerTitle: true,
        ),
        body: AbsorbPointer(
          absorbing: _checkingOut,
          child: widget.cart.isEmpty
              ? _EmptyCart(onDiscover: () => Navigator.pop(context))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Text(
                      '$restaurant · ${widget.cart.itemCount} items',
                      style: const TextStyle(
                        color: Color(0xFF777586),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...widget.cart.lines.map(
                      (line) => _CartItemCard(
                        line: line,
                        onAdd: () =>
                            _updateCart(() => widget.cart.add(line.food)),
                        onRemove: () =>
                            _updateCart(() => widget.cart.decrement(line.food)),
                        onDelete: () =>
                            _updateCart(() => widget.cart.remove(line.food)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _promoController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              hintText: 'Promo code',
                              prefixIcon: Icon(Icons.local_offer_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _applyPromo,
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                    if (_promoApplied)
                      const Padding(
                        padding: EdgeInsets.only(top: 7),
                        child: Text(
                          'STUDENT10 applied — RM1.50 off',
                          style: TextStyle(
                            color: Color(0xFF27936B),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('fulfilment-method'),
                      initialValue: _fulfilment,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pickup or delivery (demo)',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'delivery',
                          child: Text('Delivery · RM 2.00'),
                        ),
                        DropdownMenuItem(
                          value: 'pickup',
                          child: Text('Pickup · no delivery fee'),
                        ),
                      ],
                      onChanged: _checkingOut
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _fulfilment = value);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    _OrderSummary(
                      subtotal: widget.cart.subtotal,
                      deliveryFee: _deliveryFee,
                      discount: _discount,
                      total: _total,
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Demo payment',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Try checkout with simulated payment. No money is charged and no food will be delivered.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF777586)),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      key: const ValueKey('payment-method'),
                      isExpanded: true,
                      initialValue: _paymentMethod,
                      decoration: const InputDecoration(
                        labelText: 'Payment method',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'demo-card',
                          child: Text('Card (demo)'),
                        ),
                        DropdownMenuItem(
                          value: 'demo-online-banking',
                          child: Text('Online banking (demo)'),
                        ),
                      ],
                      onChanged: _checkingOut
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _paymentMethod = value);
                              }
                            },
                    ),
                    if (_promoApplied) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF6C63FF,
                          ).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          '🎓  Student discount applied! Show your matric card at pickup.',
                          style: TextStyle(fontSize: 12, height: 1.35),
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: const TextStyle(color: Color(0xFFB3261E)),
                      ),
                    ],
                  ],
                ),
        ),
        bottomNavigationBar: widget.cart.isEmpty
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: _checkingOut ? null : _checkout,
                      child: _checkingOut
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text('Pay RM ${_total.toStringAsFixed(2)} (demo)'),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    required this.line,
    required this.onAdd,
    required this.onRemove,
    required this.onDelete,
  });

  final CartLine line;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFECEAF3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 68,
              decoration: BoxDecoration(
                color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  line.food.emoji,
                  style: const TextStyle(fontSize: 32),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.food.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'RM ${line.food.price.toStringAsFixed(2)} each',
                    style: const TextStyle(
                      color: Color(0xFF898796),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Subtotal: RM ${line.subtotal.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  onPressed: onDelete,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove item',
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFF9997A5),
                    size: 19,
                  ),
                ),
                Row(
                  children: [
                    _QuantityButton(icon: Icons.remove, onPressed: onRemove),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${line.quantity}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    _QuantityButton(icon: Icons.add, onPressed: onAdd),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 25,
    height: 25,
    child: IconButton.filledTonal(
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      iconSize: 14,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF6C63FF).withValues(alpha: 0.12),
        foregroundColor: const Color(0xFF6C63FF),
      ),
    ),
  );
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
  });

  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double total;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          _SummaryRow(label: 'Subtotal', amount: subtotal),
          const SizedBox(height: 8),
          _SummaryRow(label: 'Delivery Fee', amount: deliveryFee),
          if (discount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(label: 'Promo Discount', amount: -discount),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          _SummaryRow(label: 'Total', amount: total, bold: true),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.amount,
    this.bold = false,
  });

  final String label;
  final double amount;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null)),
      const Spacer(),
      Text(
        '${amount < 0 ? '- ' : ''}RM ${amount.abs().toStringAsFixed(2)}',
        style: TextStyle(
          fontWeight: bold ? FontWeight.w900 : FontWeight.w500,
          color: bold ? const Color(0xFF6C63FF) : null,
          fontSize: bold ? 16 : 13,
        ),
      ),
    ],
  );
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onDiscover});

  final VoidCallback onDiscover;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            color: Color(0xFF6C63FF),
            size: 54,
          ),
          const SizedBox(height: 15),
          const Text(
            'Your cart is empty',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 7),
          const Text(
            'Find something delicious to add.',
            style: TextStyle(color: Color(0xFF898796)),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: onDiscover,
            child: const Text('Discover food'),
          ),
        ],
      ),
    ),
  );
}
