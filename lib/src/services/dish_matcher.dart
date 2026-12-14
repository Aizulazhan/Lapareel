import '../models/video_post.dart';
import 'food_catalog.dart';

class DishMatcher {
  static final suggestions = FoodCatalog.foods
      .map((food) => food.name)
      .toList();
  static const legacySuggestions = [
    'Nasi lemak',
    'Nasi goreng',
    'Chicken rice',
    'Roti canai',
    'Laksa',
    'Satay',
    'Mee goreng',
    'Burger',
    'Pizza',
    'Tteokbokki',
    'Cake',
  ];

  static String normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static const _aliases = <String, String>{
    'nasilemak': 'nasi lemak',
    'nasigoreng': 'nasi goreng',
    'nasi ayam': 'chicken rice',
    'burgers': 'burger',
    'sate': 'satay',
    'roti prata': 'roti canai',
  };

  static String canonical(String value) {
    final food = FoodCatalog.byName(value);
    if (food != null) return normalize(food.name);
    final normalized = normalize(value);
    return _aliases[normalized] ?? normalized;
  }

  static bool matches(String menuDish, String search) {
    final needle = canonical(search);
    return needle.isNotEmpty &&
        ' ${canonical(menuDish)} '.contains(' $needle ');
  }

  static String forVideo(VideoPost video) {
    final food = FoodCatalog.byId(video.foodId);
    if (food != null) return food.name;
    if (video.dishName.trim().isNotEmpty) return video.dishName.trim();
    final text = normalize('${video.title} ${video.description}');
    final sorted = FoodCatalog.foods.toList()
      ..sort((a, b) => b.name.length.compareTo(a.name.length));
    for (final food in sorted) {
      for (final name in [food.name, ...food.aliases]) {
        if (' $text '.contains(' ${normalize(name)} ')) return food.name;
      }
    }
    for (final dish in legacySuggestions) {
      if (matches(text, dish)) return dish;
    }
    for (final alias in _aliases.entries) {
      if (' $text '.contains(' ${alias.key} ')) return alias.value;
    }
    return '';
  }
}
