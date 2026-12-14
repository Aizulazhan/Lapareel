import 'dart:math' as math;
import 'food_item.dart';
import '../services/food_catalog.dart';

class RestaurantLocation {
  const RestaurantLocation(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  static const demoArea = RestaurantLocation(3.1390, 101.6869);

  double distanceKmTo(RestaurantLocation other) {
    const radians = math.pi / 180;
    final latDelta = (other.latitude - latitude) * radians;
    final lonDelta = (other.longitude - longitude) * radians;
    final a =
        math.pow(math.sin(latDelta / 2), 2) +
        math.cos(latitude * radians) *
            math.cos(other.latitude * radians) *
            math.pow(math.sin(lonDelta / 2), 2);
    return 6371 * 2 * math.asin(math.sqrt(a.clamp(0, 1)));
  }

  RestaurantLocation offsetKm(double distance, double bearingDegrees) {
    final angular = distance / 6371;
    final bearing = bearingDegrees * math.pi / 180;
    final lat = latitude * math.pi / 180;
    final lon = longitude * math.pi / 180;
    final destLat = math.asin(
      math.sin(lat) * math.cos(angular) +
          math.cos(lat) * math.sin(angular) * math.cos(bearing),
    );
    final destLon =
        lon +
        math.atan2(
          math.sin(bearing) * math.sin(angular) * math.cos(lat),
          math.cos(angular) - math.sin(lat) * math.sin(destLat),
        );
    return RestaurantLocation(
      destLat * 180 / math.pi,
      (destLon * 180 / math.pi + 540) % 360 - 180,
    );
  }
}

class NearbyRestaurant {
  const NearbyRestaurant({
    required this.id,
    required this.name,
    required this.location,
    required this.dishes,
    required this.priceFrom,
    required this.emoji,
  });
  final String id, name, emoji;
  final RestaurantLocation location;
  final List<String> dishes;
  final double priceFrom;

  List<FoodItem> get menuItems => [
    for (var i = 0; i < dishes.length; i++)
      FoodItem(
        id: '$id-${FoodCatalog.byName(dishes[i])?.id ?? 'dish-$i'}',
        name: dishes[i],
        restaurantId: id,
        restaurantName: name,
        category: FoodCatalog.byName(dishes[i])?.category ?? 'Menu',
        price: FoodCatalog.byName(dishes[i])?.price ?? priceFrom + i * 1.5,
        description: 'Sample dish from our fictional restaurant menu.',
        emoji: emoji,
      ),
  ];
}

class RestaurantMatch {
  const RestaurantMatch(this.restaurant, this.distanceKm);
  final NearbyRestaurant restaurant;
  final double distanceKm;
}
