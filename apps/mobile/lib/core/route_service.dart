import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RouteService {
  static Future<List<LatLng>> shortestRoute(
    LatLng origin,
    LatLng destination,
  ) async {
    final request = {
      'locations': [
        {'lat': origin.latitude, 'lon': origin.longitude},
        {'lat': destination.latitude, 'lon': destination.longitude},
      ],
      'costing': 'auto',
      'costing_options': {
        'auto': {'shortest': 1},
      },
      'shape_format': 'polyline6',
    };
    final uri = Uri.https('valhalla1.openstreetmap.de', '/route', {
      'json': jsonEncode(request),
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw HttpException(
        'Routing service returned ${response.statusCode}.',
      );
    }

    final payload = jsonDecode(response.body);
    if (payload is! Map<String, dynamic>) {
      throw const FormatException(
          'The routing service returned an invalid response.');
    }
    final trip = payload['trip'];
    final legs = trip is Map<String, dynamic> ? trip['legs'] : null;
    final firstLeg = legs is List && legs.isNotEmpty ? legs.first : null;
    final shape = firstLeg is Map<String, dynamic> ? firstLeg['shape'] : null;
    if (shape is! String) {
      final message = payload['status_message'] ?? payload['error'];
      throw FormatException(
          message is String ? message : 'No route was found.');
    }
    return _decodePolyline6(shape);
  }

  static List<LatLng> _decodePolyline6(String encoded) {
    var index = 0;
    var latitude = 0;
    var longitude = 0;
    final points = <LatLng>[];

    int readDelta() {
      var result = 0;
      var shift = 0;
      int byte;
      do {
        if (index >= encoded.length || shift > 30) {
          throw const FormatException(
            'The routing service returned invalid route geometry.',
          );
        }
        byte = encoded.codeUnitAt(index++) - 63;
        if (byte < 0 || byte > 63) {
          throw const FormatException(
            'The routing service returned invalid route geometry.',
          );
        }
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);

      return result.isOdd ? ~(result >> 1) : result >> 1;
    }

    while (index < encoded.length) {
      latitude += readDelta();
      longitude += readDelta();
      points.add(LatLng(latitude / 1e6, longitude / 1e6));
    }

    if (points.length < 2) {
      throw const FormatException(
          'The routing service returned an empty route.');
    }
    return points;
  }
}
