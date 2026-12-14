import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../models/nearby_restaurant.dart';

class NearbyLocationException implements Exception {
  const NearbyLocationException(
    this.message, {
    this.appSettings = false,
    this.locationSettings = false,
  });
  final String message;
  final bool appSettings, locationSettings;
  @override
  String toString() => message;
}

class NearbyLocationService {
  Future<RestaurantLocation> currentLocation() => _locate().timeout(
    const Duration(seconds: 25),
    onTimeout: () => throw const NearbyLocationException(
      'Location took too long. Try again or explore the demo area.',
    ),
  );

  Future<RestaurantLocation> _locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const NearbyLocationException(
        'Turn on location services to search around you.',
        locationSettings: true,
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const NearbyLocationException(
        'Location access is blocked. Allow it in app settings, or explore the demo area.',
        appSettings: true,
      );
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      throw const NearbyLocationException(
        'Location access was not granted. You can still explore the demo area.',
      );
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return RestaurantLocation(position.latitude, position.longitude);
    } on TimeoutException {
      throw const NearbyLocationException(
        'Could not get your location in time. Try again or explore the demo area.',
      );
    }
  }
}
