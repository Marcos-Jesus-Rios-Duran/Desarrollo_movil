import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class WeatherService {
  const WeatherService();

  Future<double> temperatureAt(LatLng point) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': point.latitude.toStringAsFixed(2),
      'longitude': point.longitude.toStringAsFixed(2),
      'current': 'temperature_2m',
      'temperature_unit': 'celsius',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data case {'current': {'temperature_2m': num value}}) {
        return value.toDouble();
      }
    }
    throw const FormatException('Temperatura no disponible.');
  }
}
