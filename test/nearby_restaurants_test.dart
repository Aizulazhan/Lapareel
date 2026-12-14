import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/models/nearby_restaurant.dart';
import 'package:lapareel/src/models/video_post.dart';
import 'package:lapareel/src/services/dish_matcher.dart';
import 'package:lapareel/src/services/nearby_restaurants_service.dart';

VideoPost video({
  String title = '',
  String description = '',
  String dish = '',
}) => VideoPost(
  id: 'video',
  uploaderId: 'user',
  title: title,
  description: description,
  category: 'Nasi',
  videoUrl: '',
  likesCount: 0,
  dishName: dish,
);

void main() {
  test('dish tags take priority; existing video captions work without AI', () {
    expect(
      DishMatcher.forVideo(video(title: 'Nasi lemak ayam goreng!')),
      'Nasi lemak',
    );
    expect(
      DishMatcher.forVideo(video(description: '#NasiLemak in KL')),
      'Nasi lemak',
    );
    expect(
      DishMatcher.forVideo(video(title: 'Nasi lemak', dish: 'Roti canai')),
      'Roti canai',
    );
    expect(DishMatcher.forVideo(video(title: 'My lunch')), '');
    expect(DishMatcher.matches('Burgers', 'Burger'), isTrue);
    expect(DishMatcher.matches('Nasi ayam', 'Chicken rice'), isTrue);
    expect(DishMatcher.matches('Shellfish soup', 'fish'), isFalse);
  });

  test('15 and 20 km filter dish menus and sort by actual distance', () {
    final service = NearbyRestaurantsService();
    for (final origin in [
      RestaurantLocation.demoArea,
      const RestaurantLocation(6.12, 100.36),
    ]) {
      final within15 = service.search(
        dish: 'Nasi lemak',
        origin: origin,
        radiusKm: 15,
      );
      final within20 = service.search(
        dish: 'Nasi lemak',
        origin: origin,
        radiusKm: 20,
      );
      expect(within15.length, 4);
      expect(within20.length, 5);
      expect(within20.map((match) => match.restaurant.id), [
        'demo-0',
        'demo-1',
        'demo-3',
        'demo-4',
        'demo-6',
      ]);
      expect(within20.last.distanceKm, closeTo(18.6, 0.001));
      expect(
        within20.every(
          (match) => match.restaurant.dishes.any(
            (dish) => DishMatcher.matches(dish, 'Nasi lemak'),
          ),
        ),
        isTrue,
      );
      expect(service.search(dish: '', origin: origin), isEmpty);
      expect(service.search(dish: 'Unknown dish', origin: origin), isEmpty);
    }
  });

  test(
    'distance handles radius boundary, date line, and identical coordinates',
    () {
      const origin = RestaurantLocation(0, 179.9);
      expect(origin.distanceKmTo(origin), 0);
      expect(
        origin.distanceKmTo(origin.offsetKm(20, 90)),
        closeTo(20, 0.00001),
      );
      final service = NearbyRestaurantsService();
      final venues = [20.0, 20.01]
          .map(
            (distance) => NearbyRestaurant(
              id: '$distance',
              name: 'Boundary',
              location: origin.offsetKm(distance, 90),
              dishes: const ['Nasi lemak'],
              priceFrom: 5,
              emoji: '',
            ),
          )
          .toList();
      expect(
        service
            .search(dish: 'Nasi lemak', origin: origin, restaurants: venues)
            .map((match) => match.restaurant.id),
        ['20.0'],
      );
    },
  );
}
