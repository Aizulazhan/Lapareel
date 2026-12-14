import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/nearby_restaurant.dart';
import '../models/cart.dart';
import '../screens/restaurant_menu_screen.dart';
import '../services/order_service.dart';
import 'food_picker_sheet.dart';
import '../services/dish_matcher.dart';
import '../services/nearby_location_service.dart';
import '../services/nearby_restaurants_service.dart';

class NearbyRestaurantsSheet extends StatefulWidget {
  const NearbyRestaurantsSheet({
    super.key,
    this.initialDish = '',
    this.locationService,
    this.userId = '',
    this.cart,
    this.onCartChanged,
    this.onHome,
    this.orderService,
  });
  final String initialDish;
  final NearbyLocationService? locationService;
  final String userId;
  final Cart? cart;
  final VoidCallback? onCartChanged, onHome;
  final OrderService? orderService;

  @override
  State<NearbyRestaurantsSheet> createState() => _NearbyRestaurantsSheetState();
}

class _NearbyRestaurantsSheetState extends State<NearbyRestaurantsSheet> {
  final _restaurants = NearbyRestaurantsService();
  late final _cart = widget.cart ?? Cart();
  late final _location = widget.locationService ?? NearbyLocationService();
  late final _dish = TextEditingController(text: widget.initialDish);
  RestaurantLocation _origin = RestaurantLocation.demoArea;
  int _radius = 20;
  bool _locating = false, _usingMyLocation = false;
  NearbyLocationException? _locationError;

  @override
  void dispose() {
    _dish.dispose();
    super.dispose();
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final location = await _location.currentLocation();
      if (mounted) {
        setState(() {
          _origin = location;
          _usingMyLocation = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _locationError = error is NearbyLocationException
              ? error
              : const NearbyLocationException(
                  'Could not get your location. Please retry, or explore the demo area.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _restaurants.search(
      dish: _dish.text,
      origin: _origin,
      radiusKm: _radius.toDouble(),
    );
    return Column(
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Craving what you see?',
                  style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Close nearby restaurants',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              24 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            children: [
              const Text(
                'Find restaurants serving this dish',
                style: TextStyle(color: Color(0xFF777586)),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('nearby-dish'),
                controller: _dish,
                textCapitalization: TextCapitalization.words,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: 'Dish',
                  hintText: 'e.g. Nasi lemak',
                  prefixIcon: const Icon(Icons.restaurant_menu),
                  suffixIcon: IconButton(
                    tooltip: 'Choose food',
                    icon: const Icon(Icons.tune),
                    onPressed: () async {
                      final food = await pickFood(context);
                      if (food != null && mounted) {
                        setState(() => _dish.text = food.name);
                      }
                    },
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (_dish.text.trim().isEmpty)
                Wrap(
                  spacing: 8,
                  children: DishMatcher.suggestions
                      .take(5)
                      .map(
                        (dish) => ActionChip(
                          label: Text(dish),
                          onPressed: () => setState(() => _dish.text = dish),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F3FF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.my_location,
                          color: Color(0xFF6C63FF),
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _usingMyLocation
                                ? 'Sample locations around you'
                                : 'Demo area: Kuala Lumpur',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Demo restaurants only. Names, menus, prices and locations are fictional. Sample locations are generated around the selected area.',
                      style: TextStyle(fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      children: [
                        TextButton.icon(
                          onPressed: _locating ? null : _useMyLocation,
                          icon: _locating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.gps_fixed, size: 18),
                          label: Text(
                            _locating
                                ? 'Finding your location…'
                                : _usingMyLocation
                                ? 'Refresh my location'
                                : 'Use my location',
                          ),
                        ),
                        if (_usingMyLocation)
                          TextButton(
                            onPressed: _locating
                                ? null
                                : () => setState(() {
                                    _origin = RestaurantLocation.demoArea;
                                    _usingMyLocation = false;
                                    _locationError = null;
                                  }),
                            child: const Text('Use demo area'),
                          ),
                      ],
                    ),
                    if (_locationError != null) ...[
                      Text(
                        _locationError!.message,
                        style: const TextStyle(
                          color: Color(0xFFB3261E),
                          fontSize: 12,
                        ),
                      ),
                      if (_locationError!.appSettings)
                        TextButton(
                          onPressed: () => Geolocator.openAppSettings(),
                          child: const Text('Open app settings'),
                        ),
                      if (_locationError!.locationSettings)
                        TextButton(
                          onPressed: () => Geolocator.openLocationSettings(),
                          child: const Text('Open location settings'),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  const Text(
                    'Search radius',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  ...[15, 20].map(
                    (km) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text('$km km'),
                        selected: _radius == km,
                        onSelected: (_) => setState(() => _radius = km),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                _dish.text.trim().isEmpty
                    ? 'Choose a dish to explore'
                    : '${results.length} demo restaurants within $_radius km',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Nearest first · straight-line distances',
                style: TextStyle(color: Color(0xFF777586), fontSize: 12),
              ),
              const SizedBox(height: 14),
              if (_dish.text.trim().isNotEmpty && results.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.restaurant_outlined,
                        size: 36,
                        color: Color(0xFF8B899A),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No demo restaurants serve “${_dish.text.trim()}” within $_radius km.',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () =>
                            setState(() => _dish.text = 'Nasi lemak'),
                        child: const Text('Try Nasi lemak'),
                      ),
                    ],
                  ),
                ),
              ...results.map(_restaurantCard),
            ],
          ),
        ),
      ],
    );
  }

  Widget _restaurantCard(RestaurantMatch match) {
    final restaurant = match.restaurant;
    final matchingDishes = restaurant.dishes.where(
      (dish) => DishMatcher.matches(dish, _dish.text),
    );
    return Card(
      elevation: 0,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFEAE8F2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showRestaurant(match),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF0DD),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  restaurant.emoji,
                  style: const TextStyle(fontSize: 28),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      restaurant.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      matchingDishes.join(' · '),
                      style: const TextStyle(color: Color(0xFF6C63FF)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${match.distanceKm.toStringAsFixed(1)} km · From RM ${restaurant.priceFrom.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'DEMO · View sample menu',
                      style: TextStyle(fontSize: 11, color: Color(0xFF777586)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF777586)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showRestaurant(RestaurantMatch match) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RestaurantMenuScreen(
          restaurantName: match.restaurant.name,
          restaurantId: match.restaurant.id,
          foods: match.restaurant.menuItems,
          cart: _cart,
          userId: widget.userId,
          onHome: widget.onHome ?? () {},
          onCartChanged: () {
            if (mounted) setState(() {});
            widget.onCartChanged?.call();
          },
          isDemo: true,
          locationLabel:
              '${match.distanceKm.toStringAsFixed(1)} km · Sample location',
          orderService: widget.orderService,
        ),
      ),
    );
  }
}
