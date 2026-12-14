import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/models/cart.dart';
import 'package:lapareel/src/models/food_item.dart';
import 'package:lapareel/src/models/nearby_restaurant.dart';
import 'package:lapareel/src/screens/restaurant_menu_screen.dart';
import 'package:lapareel/src/screens/cart_screen.dart';
import 'package:lapareel/src/services/nearby_restaurants_service.dart';
import 'package:lapareel/src/services/order_service.dart';
import 'package:lapareel/src/widgets/nearby_restaurants_sheet.dart';

class FailingOrders extends OrderService {
  FailingOrders() : super(firestore: FakeFirebaseFirestore());
  @override
  Future<String> placeOrder({
    required String userId,
    required Cart cart,
    required double totalAmount,
    double promoDiscount = 0,
    String paymentMethod = 'demo-card',
    String fulfilmentMethod = 'delivery',
  }) async {
    throw StateError('Unable to save demo order');
  }
}

void main() {
  testWidgets(
    'pickup checkout removes the delivery fee and saves the selected option',
    (tester) async {
      final db = FakeFirebaseFirestore();
      final cart = Cart()..add(demoFoods.first);
      await tester.pumpWidget(
        MaterialApp(
          home: CartScreen(
            userId: 'buyer',
            cart: cart,
            onHome: () {},
            onCartChanged: () {},
            orderService: OrderService(firestore: db),
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('fulfilment-method')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('fulfilment-method')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delivery · RM 2.00'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pickup · no delivery fee').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay RM 8.90 (demo)'));
      await tester.pumpAndSettle();
      final data = (await db.collection('Orders').get()).docs.single.data();
      expect(data['fulfilmentMethod'], 'pickup');
      expect(data['deliveryFee'], 0);
      expect(data['totalAmount'], 8.9);
      expect(find.text('Selected: pickup (demo)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('a failed order save keeps the cart and allows another attempt', (
    tester,
  ) async {
    final cart = Cart()..add(demoFoods.first);
    await tester.pumpWidget(
      MaterialApp(
        home: CartScreen(
          userId: 'buyer',
          cart: cart,
          onHome: () {},
          onCartChanged: () {},
          orderService: FailingOrders(),
        ),
      ),
    );
    final payButton = find.text('Pay RM 10.90 (demo)');
    await tester.tap(payButton);
    await tester.pumpAndSettle();
    expect(cart.itemCount, 1);
    await tester.scrollUntilVisible(
      find.textContaining('Could not place order'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Unable to save demo order'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(of: payButton, matching: find.byType(FilledButton)),
          )
          .onPressed,
      isNotNull,
    );
    expect(find.text('Demo order placed! 🎉'), findsNothing);
  });
  testWidgets(
    'nearby restaurant supports quantities, demo bank payment, and receipt',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = FakeFirebaseFirestore();
      final cart = Cart();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyRestaurantsSheet(
              initialDish: 'Nasi lemak',
              userId: 'buyer',
              cart: cart,
              orderService: OrderService(firestore: db),
            ),
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Dapur Kampung'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Dapur Kampung'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dapur Kampung'));
      await tester.pumpAndSettle();
      expect(find.text('DEMO RESTAURANT · Sample menu'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byIcon(Icons.add_rounded),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.byIcon(Icons.add_rounded).first),
        alignment: 0.3,
      );
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      expect(cart.itemCount, 2);
      expect(cart.subtotal, 13);
      await tester.tap(find.text('View Cart'));
      await tester.pumpAndSettle();
      expect(find.text('Pay RM 15.00 (demo)'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Card (demo)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('payment-method')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Card (demo)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Online banking (demo)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay RM 15.00 (demo)'));
      await tester.pumpAndSettle();
      expect(find.text('Demo order placed! 🎉'), findsOneWidget);
      expect(cart.isEmpty, isTrue);
      final orders = await db.collection('Orders').get();
      expect(orders.docs.length, 1);
      final order = orders.docs.single.data();
      expect(order['userId'], 'buyer');
      expect(order['restaurantId'], 'demo-0');
      expect((order['items'] as List).single['quantity'], 2);
      expect(order['totalAmount'], 15);
      expect(order['paymentMethod'], 'demo-online-banking');
      expect(order['paymentStatus'], 'simulated');
      expect(order['isDemo'], true);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switching restaurants requires confirmation before replacing cart',
    (tester) async {
      final cart = Cart()..add(demoFoods.first);
      final restaurant = NearbyRestaurantsService()
          .demoRestaurants(RestaurantLocation.demoArea)
          .first;
      await tester.pumpWidget(
        MaterialApp(
          home: RestaurantMenuScreen(
            restaurantName: restaurant.name,
            restaurantId: restaurant.id,
            foods: restaurant.menuItems,
            cart: cart,
            userId: 'buyer',
            onHome: () {},
            onCartChanged: () {},
            isDemo: true,
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.byIcon(Icons.add_rounded),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.byIcon(Icons.add_rounded).first),
        alignment: 0.3,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep cart'));
      await tester.pumpAndSettle();
      expect(cart.restaurantId, demoFoods.first.restaurantId);
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear and add'));
      await tester.pumpAndSettle();
      expect(cart.restaurantId, restaurant.id);
      expect(cart.itemCount, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
