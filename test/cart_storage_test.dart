import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lapareel/src/models/cart.dart';
import 'package:lapareel/src/models/nearby_restaurant.dart';
import 'package:lapareel/src/services/cart_storage.dart';
import 'package:lapareel/src/services/nearby_restaurants_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'restores items and quantities for the same account and keeps accounts separate',
    () async {
      final food = NearbyRestaurantsService()
          .demoRestaurants(RestaurantLocation.demoArea)
          .first
          .menuItems
          .first;
      final cart = Cart();
      final storage = CartStorage(userId: 'alice', cart: cart);
      await storage.restore();
      cart.add(food);
      cart.add(food);
      await storage.flush();
      storage.dispose();
      final restored = Cart();
      final second = CartStorage(userId: 'alice', cart: restored);
      await second.restore();
      expect(restored.lines.single.food.id, food.id);
      expect(restored.itemCount, 2);
      expect(restored.subtotal, food.price * 2);
      final other = Cart();
      final otherStore = CartStorage(userId: 'bob', cart: other);
      await otherStore.restore();
      expect(other.isEmpty, isTrue);
      restored.clear();
      await second.flush();
      second.dispose();
      final afterCheckout = Cart();
      final third = CartStorage(userId: 'alice', cart: afterCheckout);
      await third.restore();
      expect(afterCheckout.isEmpty, isTrue);
      otherStore.dispose();
      third.dispose();
    },
  );

  test(
    'restores valid current menu entries and discards unknown or malformed entries',
    () async {
      final food = NearbyRestaurantsService()
          .demoRestaurants(RestaurantLocation.demoArea)
          .first
          .menuItems
          .first;
      SharedPreferences.setMockInitialValues({
        'lapareel.cart.v1.alice': jsonEncode({
          'version': 1,
          'items': [
            {'id': 'gone', 'quantity': 2},
            {'id': food.id, 'quantity': 3},
            {'id': food.id, 'quantity': -4},
          ],
        }),
      });
      final cart = Cart();
      final storage = CartStorage(userId: 'alice', cart: cart);
      await storage.restore();
      expect(cart.itemCount, 3);
      expect(cart.lines.single.food.price, food.price);
      storage.dispose();
    },
  );

  test(
    'damaged saved data does not prevent using and saving the cart',
    () async {
      SharedPreferences.setMockInitialValues({
        'lapareel.cart.v1.alice': 'not json',
      });
      final cart = Cart();
      final storage = CartStorage(userId: 'alice', cart: cart);
      await storage.restore();
      expect(cart.isEmpty, isTrue);
      cart.clear();
      await storage.flush();
      expect(
        jsonDecode(
          (await SharedPreferences.getInstance()).getString(
            'lapareel.cart.v1.alice',
          )!,
        )['items'],
        isEmpty,
      );
      storage.dispose();
    },
  );
}
