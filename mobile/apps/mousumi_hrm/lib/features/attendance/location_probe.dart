import 'package:geolocator/geolocator.dart';

enum LocationProblem { off, denied, blocked, weak, unavailable, mocked }

class LocationReading {
  const LocationReading({this.position, this.problem});

  final Position? position;
  final LocationProblem? problem;

  bool get usable => position != null && problem == null;
}

/// The server decides the geofence; this only collects a trustworthy fix.
Future<LocationReading> readLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) return const LocationReading(problem: LocationProblem.off);
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
  if (permission == LocationPermission.deniedForever) return const LocationReading(problem: LocationProblem.blocked);
  if (permission == LocationPermission.denied) return const LocationReading(problem: LocationProblem.denied);
  final position = await _currentPosition();
  if (position == null) return const LocationReading(problem: LocationProblem.unavailable);
  if (position.isMocked) return LocationReading(position: position, problem: LocationProblem.mocked);
  return LocationReading(position: position, problem: position.accuracy > maxAccuracyMeters ? LocationProblem.weak : null);
}

/// The server accepts readings up to this accuracy. Being stricter here blocked people indoors.
const maxAccuracyMeters = 500;

/// GPS often finds nothing inside a building, so fall back to Wi-Fi and network, then to a very recent fix.
Future<Position?> _currentPosition() async {
  for (final (accuracy, seconds) in const [(LocationAccuracy.high, 12), (LocationAccuracy.medium, 10)]) {
    try {
      return await Geolocator.getCurrentPosition(locationSettings: LocationSettings(accuracy: accuracy, timeLimit: Duration(seconds: seconds)));
    } on Exception {
      continue;
    }
  }
  try {
    final last = await Geolocator.getLastKnownPosition();
    return last != null && DateTime.now().difference(last.timestamp).inMinutes < 3 ? last : null;
  } on Exception {
    return null;
  }
}

String locationMessage(LocationProblem problem) => switch (problem) {
      LocationProblem.off => 'Phone location is off. Please turn it on.',
      LocationProblem.denied => 'Location permission is needed to give attendance.',
      LocationProblem.blocked => 'Location permission is blocked. Turn it on from app settings.',
      LocationProblem.weak => 'GPS is weak. Go to an open area and try again.',
      LocationProblem.unavailable => 'Location not found. Please try again.',
      LocationProblem.mocked => 'A fake location app is running. Turn it off and try again.',
    };
