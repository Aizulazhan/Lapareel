import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/cart.dart';

class OrderService {
  OrderService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<String> placeOrder({
    required String userId,
    required Cart cart,
    required double totalAmount,
    double promoDiscount = 0,
    String paymentMethod = 'demo-card',
    String fulfilmentMethod = 'delivery',
  }) async {
    if (!['demo-card', 'demo-online-banking'].contains(paymentMethod)) {
      throw ArgumentError('Select a demo payment method.');
    }
    if (cart.isEmpty || cart.restaurantId == null) {
      throw StateError('Add an item to your cart before checkout.');
    }

    if (!['pickup', 'delivery'].contains(fulfilmentMethod)) {
      throw ArgumentError('Select pickup or delivery.');
    }
    final ref = _firestore.collection('Orders').doc();
    final deliveryFee = fulfilmentMethod == 'pickup' ? 0.0 : 2.0;
    await ref.set({
      'orderId': ref.id,
      'userId': userId,
      'restaurantId': cart.restaurantId,
      'restaurantName': cart.restaurantName,
      'items': cart.lines
          .map(
            (line) => {
              'itemId': line.food.id,
              'name': line.food.name,
              'quantity': line.quantity,
              'unitPrice': line.food.price,
              'subtotal': line.subtotal,
            },
          )
          .toList(growable: false),
      'subtotal': cart.subtotal,
      'deliveryFee': deliveryFee,
      'promoDiscount': promoDiscount,
      'totalAmount': totalAmount,
      'status': 'Confirmed',
      'isDemo': true,
      'paymentMethod': paymentMethod,
      'paymentStatus': 'simulated',
      'fulfilmentMethod': fulfilmentMethod,
      'orderDate': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }
}
