import '../data/food_catalog_data.dart';
import '../models/food_definition.dart';

class FoodCatalog {
  static const foods = popularMalaysianFoods;
  static final _ids = {for (final food in foods) food.id: food};
  static final _names = {
    for (final food in foods)
      for (final name in [food.name, ...food.aliases]) normalize(name): food,
  };
  static String normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  static FoodDefinition? byId(String? id) => _ids[id];

  static FoodDefinition? byName(String value) {
    return _names[normalize(value)];
  }

  static List<String> get categories =>
      foods.map((f) => f.category).toSet().toList();
  static List<FoodDefinition> search(String query, {String? category}) {
    final needle = normalize(query);
    return foods
        .where(
          (food) =>
              (category == null || food.category == category) &&
              [
                food.name,
                ...food.aliases,
              ].any((name) => normalize(name).contains(needle)),
        )
        .toList();
  }
}
