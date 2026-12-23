import 'package:flutter_test/flutter_test.dart';
import 'package:vpnexues_partner/core/location_service.dart';

void main() {
  const cities = [
    {'id': 1, 'name': 'Chennai', 'state': 'Tamil Nadu'},
    {'id': 3, 'name': 'Coimbatore', 'state': 'Tamil Nadu'},
    {'id': 17, 'name': 'Ahmedabad', 'state': 'Gujarat'},
  ];

  test('matches a detected city by name', () {
    const detected = DetectedLocation(
      latitude: 0,
      longitude: 0,
      city: 'Coimbatore',
    );
    expect(LocationService.matchCity(detected, cities)?['id'], 3);
  });

  test('matches a detected city by coordinates when geocoding fails', () {
    const detected = DetectedLocation(
      latitude: 11.02,
      longitude: 76.96,
      locality: 'Ukkadam',
    );
    expect(LocationService.matchCity(detected, cities)?['id'], 3);
  });

  test('does not guess a city far away from every known city', () {
    const detected = DetectedLocation(
      latitude: 0,
      longitude: 0,
      locality: 'Somewhere',
    );
    expect(LocationService.matchCity(detected, cities), isNull);
  });
}
