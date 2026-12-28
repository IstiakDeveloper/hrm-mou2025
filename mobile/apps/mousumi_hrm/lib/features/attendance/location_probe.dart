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
      LocationProblem.off => 'ফোনের লোকেশন বন্ধ আছে। চালু করুন।',
      LocationProblem.denied => 'হাজিরা দিতে লোকেশনের অনুমতি লাগবে।',
      LocationProblem.blocked => 'লোকেশনের অনুমতি বন্ধ আছে। অ্যাপ সেটিংস থেকে চালু করুন।',
      LocationProblem.weak => 'GPS দুর্বল। খোলা জায়গায় গিয়ে আবার চেষ্টা করুন।',
      LocationProblem.unavailable => 'লোকেশন পাওয়া যায়নি। আবার চেষ্টা করুন।',
      LocationProblem.mocked => 'নকল লোকেশন অ্যাপ চালু আছে। বন্ধ করে আবার চেষ্টা করুন।',
    };
