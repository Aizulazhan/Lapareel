import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/cart.dart';
import '../models/food_item.dart';
import '../models/nearby_restaurant.dart';
import 'nearby_restaurants_service.dart';

class CartStorage {
  CartStorage({required this.userId, required this.cart});
  final String userId;
  final Cart cart;
  SharedPreferences? _preferences;
  bool _disposed = false;
  Future<void> _writes = Future.value();
  String get _key => 'lapareel.cart.v1.$userId';

  Future<void> restore() async {
    final preferences = await SharedPreferences.getInstance().timeout(
      const Duration(seconds: 5),
    );
    if (_disposed) return;
    _preferences = preferences;
    final raw = preferences.getString(_key);
    if (raw != null) {
      try {
        final data = jsonDecode(raw);
        if (data is! Map || data['version'] != 1 || data['items'] is! List) {
          throw const FormatException('Invalid cart');
        }
        final menu = [
          ...demoFoods,
          ...NearbyRestaurantsService()
              .demoRestaurants(RestaurantLocation.demoArea)
              .expand((r) => r.menuItems),
        ];
        final foods = {for (final food in menu) food.id: food};
        final lines = <CartLine>[];
        final seen = <String>{};
        String? restaurantId;
        for (final item in data['items'] as List) {
          if (item is! Map || item['id'] is! String || item['quantity'] is! int) {
            continue;
          }
          final food = foods[item['id']];
          final quantity = item['quantity'] as int;
          if (food == null ||
              quantity < 1 ||
              quantity > 999 ||
              !seen.add(food.id)) {
            continue;
          }
          restaurantId ??= food.restaurantId;
          if (food.restaurantId != restaurantId) continue;
          lines.add(CartLine(food: food, quantity: quantity));
        }
        cart.restoreLines(lines);
      } on FormatException {
        await preferences.remove(_key);
      }
    }
    if (!_disposed) cart.addListener(_save);
  }

  void _save() {
    final data = jsonEncode({
      'version': 1,
      'items': cart.lines
          .map((line) => {'id': line.food.id, 'quantity': line.quantity})
          .toList(),
    });
    _writes = _writes
        .then((_) async {
          final saved = await _preferences!.setString(_key, data);
          if (!saved) throw StateError('Could not save cart');
        })
        .catchError((Object error) {
          debugPrint('Cart storage: $error');
        });
  }

  Future<void> flush() => _writes;
  void dispose() {
    _disposed = true;
    cart.removeListener(_save);
  }
}
