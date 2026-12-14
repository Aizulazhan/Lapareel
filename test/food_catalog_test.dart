import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/services/food_catalog.dart';
import 'package:lapareel/src/services/nearby_restaurants_service.dart';
import 'package:lapareel/src/services/video_feed_service.dart';
import 'package:lapareel/src/models/nearby_restaurant.dart';
import 'package:lapareel/src/widgets/food_picker_sheet.dart';
import 'package:lapareel/src/screens/discover_screen.dart';
import 'package:lapareel/src/models/cart.dart';

void main() {
  testWidgets(
    'Discover shows the catalog menus and searches food aliases on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: DiscoverScreen(
            cart: Cart(),
            userId: 'viewer',
            onHome: () {},
            onOpenCart: () {},
            onCartChanged: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Search food'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'hainanese chicken rice',
      );
      await tester.pumpAndSettle();
      expect(find.text('Nasi ayam'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
  test(
    '100 unique canonical foods have searchable names, aliases and valid prices',
    () {
      expect(FoodCatalog.foods.length, 100);
      expect(FoodCatalog.foods.map((food) => food.id).toSet().length, 100);
      expect(FoodCatalog.foods.map((food) => food.name).toSet().length, 100);
      expect(
        FoodCatalog.foods.every(
          (food) => food.price > 0 && food.category.isNotEmpty,
        ),
        isTrue,
      );
      expect(FoodCatalog.byName('chicken rice')!.id, 'nasi-ayam');
      expect(FoodCatalog.search('nasilemak').single.id, 'nasi-lemak');
    },
  );

  test('every food has a nearby matching menu and assignments stay stable', () {
    final service = NearbyRestaurantsService();
    final restaurants = service.demoRestaurants(RestaurantLocation.demoArea);
    final again = service.demoRestaurants(RestaurantLocation.demoArea);
    expect(
      restaurants.map((restaurant) => restaurant.dishes.join('|')),
      again.map((restaurant) => restaurant.dishes.join('|')),
    );
    for (final food in FoodCatalog.foods) {
      final matches = service.search(
        dish: food.name,
        origin: RestaurantLocation.demoArea,
      );
      expect(matches, isNotEmpty, reason: food.name);
      expect(
        matches.any(
          (match) => match.restaurant.menuItems.any(
            (item) => item.name == food.name && item.price == food.price,
          ),
        ),
        isTrue,
      );
    }
    expect(
      restaurants
          .firstWhere((r) => r.name == 'Selera Sarawak')
          .dishes
          .every((dish) => FoodCatalog.byName(dish)!.cuisine == 'Sarawak'),
      isTrue,
    );
    expect(
      restaurants
          .firstWhere((r) => r.name == 'Dapur Sabah')
          .dishes
          .every((dish) => FoodCatalog.byName(dish)!.cuisine == 'Sabah'),
      isTrue,
    );
  });

  test(
    'food filter runs before the feed limit and never exposes unapproved videos',
    () async {
      final db = FakeFirebaseFirestore();
      for (var i = 0; i < 35; i++) {
        await db.doc('Videos/new-$i').set({
          'foodId': 'roti-canai',
          'moderationStatus': 'approved',
          'videoUrl': 'https://example.com/video.mp4',
          'uploadDate': Timestamp.fromMillisecondsSinceEpoch(1000 + i),
        });
      }
      for (final status in ['approved', 'pending', 'rejected']) {
        await db.doc('Videos/$status').set({
          'uploaderId': 'alice',
          'foodId': 'nasi-lemak',
          'dishName': 'Nasi lemak',
          'moderationStatus': status,
          'videoUrl': 'https://example.com/video.mp4',
          'uploadDate': Timestamp.fromMillisecondsSinceEpoch(1),
        });
      }
      final service = VideoFeedService(firestore: db);
      expect(
        (await service.watchVideos(foodId: 'nasi-lemak').first).map(
          (video) => video.id,
        ),
        ['approved'],
      );
      await db.doc('Follows/me_alice').set({
        'followerId': 'me',
        'followingId': 'alice',
      });
      final following = await service
          .watchFollowingVideos('me', foodId: 'nasi-lemak')
          .firstWhere((v) => v.isNotEmpty);
      expect(following.map((video) => video.id), ['approved']);
    },
  );

  testWidgets('food picker searches aliases and filters by category', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: FoodPickerSheet())),
    );
    expect(find.text('100 foods'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('food-picker-search')),
      'chicken rice',
    );
    await tester.pumpAndSettle();
    expect(find.text('Nasi ayam'), findsOneWidget);
    expect(find.text('1 foods'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('food-picker-search')),
      '',
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Mi'));
    await tester.pumpAndSettle();
    expect(find.text('Nasi lemak'), findsNothing);
    expect(find.text('Char kuey teow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
