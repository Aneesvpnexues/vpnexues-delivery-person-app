import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationException implements Exception {
  const LocationException(this.message, {this.permissionDenied = false});

  final String message;
  final bool permissionDenied;

  @override
  String toString() => message;
}

class DetectedLocation {
  const DetectedLocation({
    required this.latitude,
    required this.longitude,
    this.city,
    this.locality,
    this.region,
  });

  final double latitude;
  final double longitude;
  final String? city;
  final String? locality;
  final String? region;

  String get label {
    for (final value in [city, locality, region]) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) return trimmed;
    }
    return '${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}';
  }
}

/// Shared device-location helper used by My Zone, city selection and SOS.
class LocationService {
  static const _timeLimit = Duration(seconds: 10);

  static Future<Position> _position() async {
    bool enabled;
    try {
      enabled = await Geolocator.isLocationServiceEnabled().timeout(
        const Duration(seconds: 4),
      );
    } catch (_) {
      // Some web browsers cannot report service state; let the permission and
      // position request decide instead of blocking here.
      enabled = true;
    }
    if (!enabled) {
      throw const LocationException(
        'Location services are turned off. Turn on GPS/location and try again.',
      );
    }

    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission().timeout(
        const Duration(seconds: 5),
      );
      if (permission == LocationPermission.denied) {
        // The browser/OS permission prompt waits for the user.
        permission = await Geolocator.requestPermission().timeout(
          const Duration(seconds: 30),
        );
      }
    } on TimeoutException {
      throw const LocationException(
        'Location detection is taking too long. Select your city manually.',
      );
    } catch (_) {
      throw const LocationException(
        'Could not access location on this device. Select your city manually.',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(
        'Location permission was denied. Allow location access and try again.',
        permissionDenied: true,
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Location permission is blocked. Enable it in your browser or app settings.',
        permissionDenied: true,
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _timeLimit,
        ),
      ).timeout(_timeLimit + const Duration(seconds: 2));
    } catch (_) {
      try {
        final last = await Geolocator.getLastKnownPosition().timeout(
          const Duration(seconds: 3),
        );
        if (last != null) return last;
      } catch (_) {}
      throw const LocationException(
        'Could not detect your current location in time. Move to an open area or select your city manually.',
      );
    }
  }

  static Future<DetectedLocation> detect({bool reverseGeocode = true}) async {
    final position = await _position();
    DetectedLocation detected = DetectedLocation(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    if (reverseGeocode) {
      final place = await _reverseGeocode(
        position.latitude,
        position.longitude,
      );
      if (place != null) {
        detected = DetectedLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          city: place.$1,
          locality: place.$2,
          region: place.$3,
        );
      }
    }
    return detected;
  }

  /// Free, key-less reverse geocoder. Failures are ignored so coordinate-based
  /// matching against known cities still works offline.
  static Future<(String?, String?, String?)?> _reverseGeocode(
    double lat,
    double lng,
  ) async {
    try {
      final uri = Uri.https('api.bigdatacloud.net', '/data/reverse-geocode-client', {
        'latitude': '$lat',
        'longitude': '$lng',
        'localityLanguage': 'en',
      });
      final res = await http.get(uri).timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! Map) return null;
      String? pick(String key) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
        return null;
      }

      final city = pick('city') ?? pick('locality');
      final locality = pick('locality');
      final region = pick('principalSubdivision');
      if (city == null && locality == null && region == null) return null;
      return (city, locality, region);
    } catch (_) {
      return null;
    }
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Finds the city row from `/v1/cities` that matches the detected location.
  static Map<String, dynamic>? matchCity(
    DetectedLocation location,
    List<Map<String, dynamic>> cities,
  ) {
    if (cities.isEmpty) return null;
    final candidates = [
      location.city,
      location.locality,
      location.region,
    ].whereType<String>().map(_normalize).where((v) => v.isNotEmpty).toList();

    for (final city in cities) {
      final name = _normalize('${city['name'] ?? ''}');
      if (name.isEmpty) continue;
      for (final candidate in candidates) {
        if (candidate == name ||
            candidate.contains(name) ||
            name.contains(candidate)) {
          return city;
        }
      }
    }

    Map<String, dynamic>? nearest;
    var nearestKm = double.infinity;
    for (final city in cities) {
      final coords = _cityCoords[_normalize('${city['name'] ?? ''}')];
      if (coords == null) continue;
      final km = distanceKm(
        location.latitude,
        location.longitude,
        coords.$1,
        coords.$2,
      );
      if (km < nearestKm) {
        nearestKm = km;
        nearest = city;
      }
    }
    // Only accept a coordinate match when reasonably close (150 km).
    return nearestKm <= 150 ? nearest : null;
  }

  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const earthKm = 6371.0;
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static const Map<String, (double, double)> _cityCoords = {
    'chennai': (13.0827, 80.2707),
    'coimbatore': (11.0168, 76.9558),
    'bengaluru': (12.9716, 77.5946),
    'bangalore': (12.9716, 77.5946),
    'mysuru': (12.2958, 76.6394),
    'madurai': (9.9252, 78.1198),
    'salem': (11.6643, 78.1460),
    'tiruchirappalli': (10.7905, 78.7047),
    'trichy': (10.7905, 78.7047),
    'tiruppur': (11.1085, 77.3411),
    'erode': (11.3410, 77.7172),
    'vellore': (12.9165, 79.1325),
    'thoothukudi': (8.7642, 78.1348),
    'tirunelveli': (8.7139, 77.7567),
    'dindigul': (10.3624, 77.9695),
    'thanjavur': (10.7870, 79.1378),
    'hosur': (12.7409, 77.8253),
    'puducherry': (11.9416, 79.8083),
    'mumbai': (19.0760, 72.8777),
    'pune': (18.5204, 73.8567),
    'nagpur': (21.1458, 79.0882),
    'nashik': (19.9975, 73.7898),
    'aurangabad': (19.8762, 75.3433),
    'thane': (19.2183, 72.9781),
    'navimumbai': (19.0330, 73.0297),
    'delhi': (28.7041, 77.1025),
    'newdelhi': (28.6139, 77.2090),
    'gurugram': (28.4595, 77.0266),
    'faridabad': (28.4089, 77.3178),
    'noida': (28.5355, 77.3910),
    'ghaziabad': (28.6692, 77.4538),
    'hyderabad': (17.3850, 78.4867),
    'secunderabad': (17.4399, 78.4983),
    'warangal': (17.9689, 79.5941),
    'vijayawada': (16.5062, 80.6480),
    'visakhapatnam': (17.6868, 83.2185),
    'guntur': (16.3067, 80.4365),
    'nellore': (14.4426, 79.9865),
    'kolkata': (22.5726, 88.3639),
    'howrah': (22.5958, 88.2636),
    'durgapur': (23.5204, 87.3119),
    'siliguri': (26.7271, 88.3953),
    'bhubaneswar': (20.2961, 85.8245),
    'cuttack': (20.4625, 85.8830),
    'patna': (25.5941, 85.1376),
    'ranchi': (23.3441, 85.3096),
    'jamshedpur': (22.8046, 86.2029),
    'guwahati': (26.1445, 91.7362),
    'shillong': (25.5788, 91.8933),
    'imphal': (24.8170, 93.9368),
    'aizawl': (23.7271, 92.7176),
    'agartala': (23.8315, 91.2868),
    'kohima': (25.6751, 94.1086),
    'jaipur': (26.9124, 75.7873),
    'jodhpur': (26.2389, 73.0243),
    'udaipur': (24.5854, 73.7125),
    'kota': (25.2138, 75.8648),
    'ajmer': (26.4499, 74.6399),
    'lucknow': (26.8467, 80.9462),
    'kanpur': (26.4499, 80.3319),
    'varanasi': (25.3176, 82.9739),
    'agra': (27.1767, 78.0081),
    'prayagraj': (25.4358, 81.8463),
    'meerut': (28.9845, 77.7064),
    'bareilly': (28.3670, 79.4304),
    'gorakhpur': (26.7606, 83.3732),
    'bhopal': (23.2599, 77.4126),
    'indore': (22.7196, 75.8577),
    'jabalpur': (23.1815, 79.9864),
    'gwalior': (26.2183, 78.1828),
    'ujjain': (23.1793, 75.7849),
    'ahmedabad': (23.0225, 72.5714),
    'surat': (21.1702, 72.8311),
    'vadodara': (22.3072, 73.1812),
    'rajkot': (22.3039, 70.8022),
    'gandhinagar': (23.2156, 72.6369),
    'chandigarh': (30.7333, 76.7794),
    'ludhiana': (30.9010, 75.8573),
    'amritsar': (31.6340, 74.8723),
    'jalandhar': (31.3260, 75.5762),
    'dehradun': (30.3165, 78.0322),
    'jammu': (32.7266, 74.8570),
    'srinagar': (34.0837, 74.7973),
    'shimla': (31.1048, 77.1734),
    'kochi': (9.9312, 76.2673),
    'ernakulam': (9.9816, 76.2999),
    'thiruvananthapuram': (8.5241, 76.9366),
    'kozhikode': (11.2588, 75.7804),
    'thrissur': (10.5276, 76.2144),
    'kollam': (8.8932, 76.6141),
    'kottayam': (9.5916, 76.5222),
    'kannur': (11.8745, 75.3704),
    'mangaluru': (12.9141, 74.8560),
    'hubballi': (15.3647, 75.1240),
    'belagavi': (15.8497, 74.4977),
    'shivamogga': (13.9299, 75.5681),
    'davangere': (14.4644, 75.9218),
    'tumakuru': (13.3392, 77.1140),
    'portblair': (11.6234, 92.7265),
  };
}
