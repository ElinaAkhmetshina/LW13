import 'dart:async';
import 'package:geolocator/geolocator.dart';

enum LocationProblem { serviceDisabled, denied, deniedForever, timeout, unknown }

class LocationException implements Exception {
  final LocationProblem problem;
  final String message;

  const LocationException(this.problem, this.message);

  @override
  String toString() => message;
}

class LocationService {
  Future<Position> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationException(
        LocationProblem.serviceDisabled,
        'Location services are turned off. Please enable GPS.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const LocationException(
          LocationProblem.denied,
          'Location permission was denied.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        LocationProblem.deniedForever,
        'Location permission is permanently denied. Enable it in Settings.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } on TimeoutException {
      throw const LocationException(
        LocationProblem.timeout,
        'Could not get a GPS fix in time. Try again near a window or outside.',
      );
    } catch (e) {
      throw LocationException(LocationProblem.unknown, 'Failed to get location: $e');
    }
  }
}
