import '../models/nearby_restaurant.dart';
import 'dish_matcher.dart';
import 'dart:math';
import 'food_catalog.dart';

/// Sample venues are generated around the selected area for prototype testing.
/// These coordinates do not represent real businesses.
class NearbyRestaurantsService {
  List<NearbyRestaurant> demoRestaurants(RestaurantLocation origin) {
    const cuisines = [
      ['Malay'],
      ['Malay', 'Mamak'],
      ['Chinese', 'Nyonya'],
      ['Malay', 'Street'],
      ['Malay', 'Nyonya'],
      ['Street', 'Dessert'],
      ['Malay', 'Mamak'],
      ['Malay', 'Dessert', 'Street'],
      ['Mamak'],
      ['Chinese'],
      ['Nyonya'],
      ['Sarawak'],
      ['Sabah'],
      ['Dessert'],
      ['Sarawak', 'Sabah'],
      ['Street', 'Dessert'],
    ];
    const names = [
      'Dapur Kampung',
      'Warung Santai',
      'The Little Kitchen',
      'Kedai Selera',
      'Dapur Bonda',
      'Urban Bites',
      'Warung Rasa',
      'Cafe Jauh',
      'Nasi Kandar Ria',
      'Kopitiam Sentosa',
      'Dapur Peranakan',
      'Selera Sarawak',
      'Dapur Sabah',
      'Kuih & Manis',
      'Selera Borneo',
      'Gerai Pasar Malam',
    ];
    const distances = [
      1.8,
      4.5,
      6.2,
      9.7,
      14.2,
      16.4,
      18.6,
      24.0,
      3.4,
      8.1,
      11.3,
      5.7,
      12.8,
      4.9,
      17.6,
      19.2,
    ];
    final menus = List.generate(names.length, (_) => <String>[]);
    final random = Random(20261126);
    for (final food in FoodCatalog.foods) {
      if (food.id == 'nasi-lemak') {
        for (final i in [0, 1, 3, 4, 6, 7]) {
          menus[i].add(food.name);
        }
        continue;
      }
      final suitable = List.generate(
        names.length,
        (i) => i,
      ).where((i) => cuisines[i].contains(food.cuisine)).toList();
      final nearby = suitable.where((i) => distances[i] <= 20).toList()
        ..shuffle(random);
      final first = nearby.first;
      menus[first].add(food.name);
      final others = suitable.where((i) => i != first).toList()
        ..shuffle(random);
      if (others.isNotEmpty) menus[others.first].add(food.name);
    }
    return List.generate(
      names.length,
      (i) => NearbyRestaurant(
        id: 'demo-$i',
        name: names[i],
        location: origin.offsetKm(distances[i], i * 47.0),
        dishes: menus[i],
        priceFrom: menus[i]
            .map((dish) => FoodCatalog.byName(dish)!.price)
            .reduce(min),
        emoji: ['🍛', '🍚', '🍔', '🍜'][i % 4],
      ),
    );
  }

  List<RestaurantMatch> search({
    required String dish,
    required RestaurantLocation origin,
    double radiusKm = 20,
    List<NearbyRestaurant>? restaurants,
  }) {
    if (radiusKm <= 0 || !radiusKm.isFinite) {
      throw ArgumentError('Enter a valid radius.');
    }
    final matches = <RestaurantMatch>[];
    for (final restaurant in restaurants ?? demoRestaurants(origin)) {
      if (!restaurant.dishes.any(
        (menuDish) => DishMatcher.matches(menuDish, dish),
      )) {
        continue;
      }
      final distance = origin.distanceKmTo(restaurant.location);
      if (distance <= radiusKm + 0.000001) {
        matches.add(RestaurantMatch(restaurant, distance));
      }
    }
    matches.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return matches;
  }
}
