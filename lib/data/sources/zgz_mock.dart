import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;

class ZgzMock {
  Future<List<Map<String, dynamic>>> nearbyStops() async =>
      ((json.decode(
                await rootBundle.loadString('assets/mocks/nearby_stops.json'),
              ))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> arrivalsStop() async =>
      ((json.decode(
                await rootBundle.loadString(
                  'assets/mocks/arrivals_stop_123.json',
                ),
              ))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> pharmaciesGuard() async =>
      ((json.decode(
                await rootBundle.loadString(
                  'assets/mocks/pharmacies_guard.json',
                ),
              ))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> news() async =>
      ((json.decode(await rootBundle.loadString('assets/mocks/news.json')))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> events() async =>
      ((json.decode(await rootBundle.loadString('assets/mocks/events.json')))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> biziStations() async =>
      ((json.decode(
                await rootBundle.loadString('assets/mocks/bizi_stations.json'),
              ))
              as List)
          .cast<Map<String, dynamic>>();
  Future<List<Map<String, dynamic>>> bikeParkings() async =>
      ((json.decode(
                await rootBundle.loadString('assets/mocks/bike_parkings.json'),
              ))
              as List)
          .cast<Map<String, dynamic>>();
}
