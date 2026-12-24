import 'dart:convert';

import 'package:http/http.dart' as http;

/// Search result returned by OpenStreetMap Nominatim.
class PlaceSuggestion {
  const PlaceSuggestion({
    required this.name,
    required this.displayName,
    required this.latitude,
    required this.longitude,
    this.category = 'pin',
  });

  final String name;
  final String displayName;
  final double latitude;
  final double longitude;
  final String category;
}

/// Searches places and reverse-geocodes coordinates using OpenStreetMap
/// Nominatim (no API key required).
class PlaceSearchService {
  PlaceSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _headers = {
    'User-Agent':
        'LocationAlarmApp/1.0 (https://github.com/abhilashorgs/Location-Alarm)',
    'Accept': 'application/json',
  };

  Future<List<PlaceSuggestion>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': trimmed,
      'format': 'jsonv2',
      'limit': '8',
      'addressdetails': '1',
    });

    final response = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Place search failed (${response.statusCode})');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return [];

    return decoded.whereType<Map<String, dynamic>>().map((item) {
      final display = item['display_name'] as String? ?? trimmed;
      final explicitName = (item['name'] as String?)?.trim() ?? '';
      final name = explicitName.isNotEmpty
          ? explicitName
          : display.split(',').first.trim();
      final category = item['category'] as String? ?? 'pin';
      return PlaceSuggestion(
        name: name.isEmpty ? trimmed : name,
        displayName: display,
        latitude: double.tryParse(item['lat']?.toString() ?? '') ?? 0,
        longitude: double.tryParse(item['lon']?.toString() ?? '') ?? 0,
        category: category,
      );
    }).toList();
  }

  Future<String?> reverseGeocode({
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': latitude.toStringAsFixed(6),
      'lon': longitude.toStringAsFixed(6),
      'format': 'jsonv2',
    });

    final response = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return null;
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) return null;
    final display = decoded['display_name'] as String?;
    return display?.trim();
  }

  void dispose() {
    _client.close();
  }
}
