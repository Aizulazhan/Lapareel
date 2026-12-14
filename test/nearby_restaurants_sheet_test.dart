import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lapareel/src/models/nearby_restaurant.dart';
import 'package:lapareel/src/services/nearby_location_service.dart';
import 'package:lapareel/src/widgets/nearby_restaurants_sheet.dart';

class DeniedLocation extends NearbyLocationService {
  @override
  Future<RestaurantLocation> currentLocation() async =>
      throw const NearbyLocationException('Location access was not granted.');
}

void main() {
  testWidgets(
    'radius and dish searches update demo results on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NearbyRestaurantsSheet(initialDish: 'Nasi lemak'),
          ),
        ),
      );
      expect(find.text('Demo area: Kuala Lumpur'), findsOneWidget);
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('20 km'),
        200,
        scrollable: scrollable,
      );
      expect(find.text('5 demo restaurants within 20 km'), findsOneWidget);
      await tester.tap(find.text('15 km'));
      await tester.pumpAndSettle();
      expect(find.text('4 demo restaurants within 15 km'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('nearby-dish')),
        -200,
        scrollable: scrollable,
      );
      await tester.enterText(
        find.byKey(const ValueKey('nearby-dish')),
        'Unlisted food',
      );
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Try Nasi lemak'),
        200,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.text('Try Nasi lemak'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try Nasi lemak'));
      await tester.pumpAndSettle();
      expect(find.text('4 demo restaurants within 15 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('denied location leaves the demo searchable', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyRestaurantsSheet(
            initialDish: 'Nasi lemak',
            locationService: DeniedLocation(),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(find.text('Location access was not granted.'), findsOneWidget);
    expect(find.text('Demo area: Kuala Lumpur'), findsOneWidget);
    expect(find.text('5 demo restaurants within 20 km'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
