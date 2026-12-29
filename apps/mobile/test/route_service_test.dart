import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:salomat/core/route_service.dart';

void main() {
  test('does not request transit estimates without transit routing data', () async {
    final plan = await RouteService.route(
      const LatLng(41.3, 69.25),
      const LatLng(41.31, 69.27),
      mode: TravelMode.transit,
    );

    expect(plan, isNull);
  });

  test('navigation links preserve destination and travel mode', () {
    const destination = LatLng(41.3, 69.2);
    final expectedModes = {
      TravelMode.car: 'driving',
      TravelMode.walking: 'walking',
      TravelMode.transit: 'transit',
      TravelMode.bicycle: 'bicycling',
    };

    for (final entry in expectedModes.entries) {
      final uri = RouteService.navigationUri(
        const LatLng(41.31, 69.27),
        destination,
        entry.key,
      );

      expect(uri.host, 'www.google.com');
      expect(uri.queryParameters['destination'], '41.3,69.2');
      expect(uri.queryParameters['origin'], '41.31,69.27');
      expect(uri.queryParameters['travelmode'], entry.value);
      expect(uri.queryParameters['dir_action'], 'navigate');
    }
  });

  test('navigation link can defer origin to the map provider', () {
    final uri = RouteService.navigationUri(
      null,
      const LatLng(41.3, 69.2),
      TravelMode.transit,
    );

    expect(uri.queryParameters.containsKey('origin'), isFalse);
    expect(uri.queryParameters['travelmode'], 'transit');
  });
}
