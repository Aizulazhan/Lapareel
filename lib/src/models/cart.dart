import 'food_item.dart';
import 'package:flutter/foundation.dart';

class CartLine {
  const CartLine({required this.food, required this.quantity});

  final FoodItem food;
  final int quantity;

  double get subtotal => food.price * quantity;
}

class Cart extends ChangeNotifier {
  Cart();

  final Map<String, CartLine> _lines = {};

  List<CartLine> get lines => List.unmodifiable(_lines.values);
  int get itemCount =>
      _lines.values.fold(0, (sum, line) => sum + line.quantity);
  double get subtotal =>
      _lines.values.fold(0, (sum, line) => sum + line.subtotal);
  bool get isEmpty => _lines.isEmpty;

  String? get restaurantId => _lines.values.firstOrNull?.food.restaurantId;
  String? get restaurantName => _lines.values.firstOrNull?.food.restaurantName;

  void add(FoodItem food) {
    final line = _lines[food.id];
    _lines[food.id] = CartLine(food: food, quantity: (line?.quantity ?? 0) + 1);
    notifyListeners();
  }

  void decrement(FoodItem food) {
    final line = _lines[food.id];
    if (line == null) return;
    if (line.quantity <= 1) {
      _lines.remove(food.id);
    } else {
      _lines[food.id] = CartLine(food: food, quantity: line.quantity - 1);
    }
    notifyListeners();
  }

  void remove(FoodItem food) {
    _lines.remove(food.id);
    notifyListeners();
  }

  void clear() {
    _lines.clear();
    notifyListeners();
  }

  void restoreLines(List<CartLine> lines) {
    _lines.clear();
    for (final line in lines) {
      _lines[line.food.id] = line;
    }
    notifyListeners();
  }
}
