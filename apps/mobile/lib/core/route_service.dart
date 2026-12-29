import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum TravelMode { car, walking, transit, bicycle }

class RoutePlan {
  const RoutePlan({
    required this.points,
    required this.distanceKm,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceKm;
  final double durationSeconds;
}

class RouteService {
  static Future<List<LatLng>> shortestRoute(
    LatLng origin,
    LatLng destination,
  ) async {
    final plan = await route(origin, destination);
    if (plan == null) {
      throw const FormatException('Transit route estimates are unavailable.');
    }
    return plan.points;
  }

  static Uri navigationUri(
    LatLng? origin,
    LatLng destination,
    TravelMode mode,
  ) {
    final travelmode = switch (mode) {
      TravelMode.car => 'driving',
      TravelMode.walking => 'walking',
      TravelMode.transit => 'transit',
      TravelMode.bicycle => 'bicycling',
    };
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      if (origin != null) 'origin': '${origin.latitude},${origin.longitude}',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': travelmode,
      'dir_action': 'navigate',
    });
  }

  static Future<RoutePlan?> route(
    LatLng origin,
    LatLng destination, {
    TravelMode mode = TravelMode.car,
  }) async {
    // The public Valhalla endpoint has no transit graph; Maps handles transit.
    if (mode == TravelMode.transit) return null;

    final costing = switch (mode) {
      TravelMode.car => 'auto',
      TravelMode.walking => 'pedestrian',
      TravelMode.transit => 'multimodal',
      TravelMode.bicycle => 'bicycle',
    };
    final request = <String, dynamic>{
      'locations': [
        {'lat': origin.latitude, 'lon': origin.longitude},
        {'lat': destination.latitude, 'lon': destination.longitude},
      ],
      'costing': costing,
      if (mode == TravelMode.transit) 'date_time': {'type': 0},
      'units': 'kilometers',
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

    final summary = trip is Map<String, dynamic> ? trip['summary'] : null;
    final legSummaries = legs is List
        ? legs
            .whereType<Map<String, dynamic>>()
            .map((leg) => leg['summary'])
            .whereType<Map<String, dynamic>>()
            .toList()
        : <Map<String, dynamic>>[];
    final summaries =
        summary is Map<String, dynamic> ? [summary] : legSummaries;
    if (summaries.isEmpty) {
      throw const FormatException(
          'The routing service did not return an estimated duration.');
    }
    var distanceKm = 0.0;
    var durationSeconds = 0.0;
    for (final item in summaries) {
      final length = item['length'];
      final time = item['time'];
      if (length is! num ||
          time is! num ||
          !length.isFinite ||
          !time.isFinite ||
          length < 0 ||
          time < 0) {
        throw const FormatException(
            'The routing service returned invalid route estimates.');
      }
      distanceKm += length.toDouble();
      durationSeconds += time.toDouble();
    }
    return RoutePlan(
      points: _decodePolyline6(shape),
      distanceKm: distanceKm,
      durationSeconds: durationSeconds,
    );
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
