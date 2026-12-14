class RestaurantDetails {
  const RestaurantDetails({
    required this.address,
    required this.openingHours,
    this.pickup = true,
    this.delivery = true,
  });
  final String address, openingHours;
  final bool pickup, delivery;

  factory RestaurantDetails.demo(String restaurantId) {
    final index = int.tryParse(restaurantId.replaceFirst('demo-', '')) ?? 0;
    return RestaurantDetails(
      address:
          'Lot ${index + 1}, Jalan Demo ${index % 4 + 1}, Bandar Contoh, Malaysia',
      openingHours: 'Daily · ${8 + index % 3}:00–${20 + index % 3}:00',
    );
  }
}
