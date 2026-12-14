import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/models/cart.dart';
import 'package:lapareel/src/models/food_item.dart';

void main() {
  group('Cart', () {
    test('adds items, increments quantities and totals correctly', () {
      final cart = Cart();
      final food = demoFoods.first;

      cart.add(food);
      cart.add(food);

      expect(cart.itemCount, 2);
      expect(cart.lines.single.quantity, 2);
      expect(cart.subtotal, food.price * 2);
      expect(cart.restaurantId, food.restaurantId);
    });

    test('decrements and removes the last item', () {
      final cart = Cart();
      final food = demoFoods.first;

      cart.add(food);
      cart.add(food);
      cart.decrement(food);
      expect(cart.itemCount, 1);

      cart.decrement(food);
      expect(cart.itemCount, 0);
      expect(cart.isEmpty, isTrue);
    });

    test('removing the final line clears the restaurant', () {
      final cart = Cart();
      final food = demoFoods.first;

      cart.add(food);
      cart.remove(food);

      expect(cart.restaurantId, isNull);
      expect(cart.subtotal, 0);
    });
  });
}
