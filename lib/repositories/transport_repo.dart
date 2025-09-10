import 'dart:math' show cos, sqrt, asin;

import 'package:zgz_ahora/data/line_stop.dart';
import 'package:zgz_ahora/data/sources/zgz_api.dart';
import 'package:zgz_ahora/data/sources/zgz_mock.dart';

import '../models/stop.dart';
import '../models/arrival.dart'; // 👈 MODELO (no widgets)

class TransportRepo {
  final ZgzApi api;
  final ZgzMock mock;
  final bool useMock;

  TransportRepo({required this.api, required this.mock, this.useMock = false});

  // --- Paradas (postes) de una línea ---
  Future<List<LineStop>> lineStops(String linea) async {
    final detail = await api.busLineDetail(linea);
    final list = <LineStop>[];

    final results = (detail['result'] as List?) ?? const [];
    for (final item in results) {
      final geom = item['geometry'];
      if (geom is Map && geom['type'] == 'Point') {
        final coords = (geom['coordinates'] as List?) ?? const [];
        if (coords.length >= 2 && coords[0] != null && coords[1] != null) {
          final lon = (coords[0] as num).toDouble();
          final lat = (coords[1] as num).toDouble();
          final title = (item['title'] ?? '').toString();
          final poste = api.extractPosteFromAbout(item['about']?.toString());
          if (poste != null) {
            list.add(LineStop(poste: poste, title: title, lat: lat, lon: lon));
          }
        }
      }
    }
    return list;
  }

  // --- Ordenar por distancia (Haversine) ---
  List<LineStop> sortByDistance(List<LineStop> stops, double lat, double lon) {
    double dist(double lat1, double lon1, double lat2, double lon2) {
      const p = 0.017453292519943295; // pi/180
      final a =
          0.5 -
          cos((lat2 - lat1) * p) / 2 +
          cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
      return 12742 * asin(sqrt(a)); // km
    }

    final copy = [...stops];
    copy.sort(
      (a, b) =>
          dist(lat, lon, a.lat, a.lon).compareTo(dist(lat, lon, b.lat, b.lon)),
    );
    return copy;
  }

  // --- Tiempos por poste filtrados por línea (devuelve modelo Arrival) ---
  Future<List<Arrival>> arrivalsForPosteFilteredByLine(
    String poste,
    String linea,
  ) async {
    final detail = await api.stopDetailByPoste(poste);
    final destinos = (detail['destinos'] as List?) ?? const [];
    final list = <Arrival>[];

    int toMin(String s) {
      final m = RegExp(r'(\d+)').firstMatch(s);
      return m != null ? int.parse(m.group(1)!) : 0;
    }

    for (final d in destinos) {
      final lin = (d['linea'] ?? '').toString();
      if (lin != linea) continue;

      final destino = (d['destino'] ?? '').toString().trim();
      final primero = (d['primero'] ?? '').toString();
      final segundo = (d['segundo'] ?? '').toString();

      list.add(
        Arrival(
          line: lin,
          destination: destino,
          firstMinutes: primero.isEmpty ? null : toMin(primero),
          secondMinutes: segundo.isEmpty ? null : toMin(segundo),
        ),
      );
    }
    return list;
  }

  // --- Paradas cercanas ---
  Future<List<Stop>> nearbyStops({
    required double lat,
    required double lon,
  }) async {
    final raw = useMock
        ? await mock.nearbyStops()
        : await api.nearbyStops(lat: lat, lon: lon);

    final stops = raw
        .map((j) => Stop.fromJson(j))
        .where((s) => s.lat != 0.0 && s.lon != 0.0)
        .toList();

    return stops;
  }

  // --- Tiempos por poste (modelo simplificado Arrival) ---
  Future<List<Arrival>> arrivals(String stopId) async {
    final raw = useMock
        ? await mock.arrivalsStop()
        : await api.arrivalsForStop(stopId);

    // La API suele traer: linea, destino, primero, segundo
    int toMin(String s) {
      final m = RegExp(r'(\d+)').firstMatch(s);
      return m != null ? int.parse(m.group(1)!) : 0;
    }

    final list = <Arrival>[];
    for (final j in raw) {
      final linea = (j['linea'] ?? '').toString();
      final destino = (j['destino'] ?? '').toString().trim();
      final primero = (j['primero'] ?? '').toString();
      final segundo = (j['segundo'] ?? '').toString();

      list.add(
        Arrival(
          line: linea,
          destination: destino,
          firstMinutes: primero.isEmpty ? null : toMin(primero),
          secondMinutes: segundo.isEmpty ? null : toMin(segundo),
        ),
      );
    }
    return list;
  }

  // --- Vista rica para StopDetailPage (como ya tenías) ---
  Future<StopConsultaResult> arrivalsByPoste(String posteNumber) async {
    final detail = await api.stopDetailByPoste(posteNumber);
    return _mapDetail(detail);
  }

  StopConsultaResult _mapDetail(Map<String, dynamic> detail) {
    final title = (detail['title'] ?? '').toString();
    final destinos = (detail['destinos'] as List?) ?? const [];
    final arrivals = <ArrivalByLine>[];

    int toMin(String s) {
      final m = RegExp(r'(\d+)').firstMatch(s);
      return m != null ? int.parse(m.group(1)!) : 0;
    }

    for (final d in destinos) {
      final linea = (d['linea'] ?? '-').toString();
      final destino = (d['destino'] ?? '').toString().trim();
      final primero = (d['primero'] ?? '').toString();
      final segundo = (d['segundo'] ?? '').toString();

      arrivals.add(
        ArrivalByLine(
          line: linea,
          destination: destino,
          firstMinutes: primero.isEmpty ? null : toMin(primero),
          secondMinutes: segundo.isEmpty ? null : toMin(segundo),
          firstRaw: primero,
          secondRaw: segundo,
        ),
      );
    }

    return StopConsultaResult(title: title, arrivals: arrivals);
  }

  Future<List<String>> rawDestinationsForPosteAndLine(
    String poste,
    String linea,
  ) async {
    final detail = await api.stopDetailByPoste(poste);
    final destinos = (detail['destinos'] as List?) ?? const [];
    final list = <String>[];
    for (final d in destinos) {
      final lin = (d['linea'] ?? '').toString();
      if (lin != linea) continue;
      final dest = (d['destino'] ?? '').toString().trim();
      if (dest.isNotEmpty) list.add(dest);
    }
    return list;
  }

  Future<ArrivalsDetailed> arrivalsByPosteDetailed(
    String poste,
    String linea,
  ) async {
    final detail = await api.stopDetailByPoste(poste);
    final destinos = (detail['destinos'] as List?) ?? const [];
    final arrivals = <ArrivalByLine>[];
    final allDest = <String>{};

    int toMin(String s) {
      final m = RegExp(r'(\d+)').firstMatch(s);
      return m != null ? int.parse(m.group(1)!) : 0;
    }

    for (final d in destinos) {
      final lin = (d['linea'] ?? '').toString();
      if (lin != linea) continue;
      final destino = (d['destino'] ?? '').toString().trim();
      allDest.add(destino);
      final primero = (d['primero'] ?? '').toString();
      final segundo = (d['segundo'] ?? '').toString();

      arrivals.add(
        ArrivalByLine(
          line: lin,
          destination: destino,
          firstMinutes: primero.isEmpty ? null : toMin(primero),
          secondMinutes: segundo.isEmpty ? null : toMin(segundo),
          firstRaw: primero,
          secondRaw: segundo,
        ),
      );
    }

    return ArrivalsDetailed(
      arrivals: arrivals,
      allDestinations: allDest.toList(),
    );
  }
}

/// ViewModels “bonitos” para la pantalla
class StopConsultaResult {
  final String title;
  final List<ArrivalByLine> arrivals;
  StopConsultaResult({required this.title, required this.arrivals});
}

class ArrivalsDetailed {
  final List<ArrivalByLine> arrivals;
  final List<String> allDestinations;
  ArrivalsDetailed({required this.arrivals, required this.allDestinations});
}

class ArrivalByLine {
  final String line;
  final String destination;
  final int? firstMinutes;
  final int? secondMinutes;
  final String firstRaw;
  final String secondRaw;
  ArrivalByLine({
    required this.line,
    required this.destination,
    required this.firstMinutes,
    required this.secondMinutes,
    required this.firstRaw,
    required this.secondRaw,
  });
}
