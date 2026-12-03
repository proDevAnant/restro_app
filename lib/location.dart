import 'package:geolocator/geolocator.dart';

class LocationError implements Exception {
  final String message;
  LocationError(this.message);
  @override
  String toString() => message;
}

/// Small wrapper around geolocator with friendly errors.
class LocationHelper {
  static const settings = LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 20);

  static Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LocationError('Please turn ON location (GPS) in your phone settings.');
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied) throw LocationError('Location permission is needed for this.');
    if (p == LocationPermission.deniedForever) {
      throw LocationError('Location permission is blocked. Allow it in App settings → Permissions.');
    }
  }

  static Future<Position> current() async {
    await ensurePermission();
    return Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high))
        .timeout(const Duration(seconds: 20));
  }

  static Stream<Position> stream() => Geolocator.getPositionStream(locationSettings: settings);

  static Future<void> openSettings() => Geolocator.openAppSettings();
}
