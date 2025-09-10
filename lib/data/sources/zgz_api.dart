import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;

class ZgzApi {
  static const String _baseUrbanismo =
      'https://www.zaragoza.es/sede/servicio/urbanismo-infraestructuras/transporte-urbano';
  static const String _base = 'https://www.zaragoza.es/sede/servicio';

  final String baseLineas = '$_baseUrbanismo/linea-autobus';
  final String basePostes = '$_baseUrbanismo/poste-autobus';

  String _digitsOnly(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  // ---------- Farmacias de guardia (horario ampliado) ----------
  Future<List<dynamic>> guardPharmacies() async {
    final url = Uri.parse('$_base/farmacia.json?tipo=horarioAmpliado&rows=200');
    final res = await http.get(url);

    if (res.statusCode != 200) {
      throw Exception('Error ${res.statusCode}');
    }

    final data =
        json.decode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (data['result'] as List<dynamic>);
  }

  // CSV: farmacias de guardia por fecha (dd-MM-yyyy)
  Future<List<Map<String, String>>> guardPharmaciesCsv(String fecha) async {
    final url = Uri.parse('$_base/farmacia.csv?tipo=guardia&fecha=$fecha');
    final res = await http.get(url);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    final csv = utf8.decode(res.bodyBytes);
    return _parseSemicolonCsv(csv);
  }

  // --- parser CSV ; con "comillas" ---
  List<Map<String, String>> _parseSemicolonCsv(String input) {
    final rows = <List<String>>[];
    final current = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < input.length; i++) {
      final ch = input[i];
      if (inQuotes) {
        if (ch == '"') {
          final esc = i + 1 < input.length && input[i + 1] == '"';
          if (esc) {
            buf.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buf.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ';') {
          current.add(buf.toString());
          buf.clear();
        } else if (ch == '\r') {
        } else if (ch == '\n') {
          current.add(buf.toString());
          buf.clear();
          if (current.any((c) => c.isNotEmpty)) rows.add(List.of(current));
          current.clear();
        } else {
          buf.write(ch);
        }
      }
    }
    current.add(buf.toString());
    if (current.any((c) => c.isNotEmpty)) rows.add(current);
    if (rows.isEmpty) return [];

    final headers = rows.first
        .map((h) => h.trim().replaceAll('"', ''))
        .toList();
    final out = <Map<String, String>>[];
    for (var i = 1; i < rows.length; i++) {
      final r = rows[i];
      final cols = List<String>.generate(
        headers.length,
        (j) => j < r.length ? r[j].trim().replaceAll('"', '') : '',
      );
      final m = <String, String>{};
      for (var j = 0; j < headers.length; j++) {
        m[headers[j]] = cols[j];
      }
      out.add(m);
    }
    return out;
  }

  // ---------- Paradas cercanas ----------
  Future<List<Map<String, dynamic>>> nearbyStops({
    required double lat,
    required double lon,
    int dist = 500,
  }) async {
    final latStr = lat.toStringAsFixed(6);
    final lonStr = lon.toStringAsFixed(6);

    final tries = <Uri>[
      Uri.parse('$basePostes.json?lat=$latStr&lon=$lonStr&dist=$dist'),
      Uri.parse('$basePostes.json?latlon=$latStr,$lonStr&dist=$dist'),
      Uri.parse('$basePostes.json?point=$lonStr,$latStr&distance=$dist'),
    ];

    Exception? lastErr;
    for (final url in tries) {
      try {
        final r = await http.get(url);
        if (r.statusCode != 200) {
          throw Exception('HTTP ${r.statusCode} en $url');
        }
        final body = utf8.decode(r.bodyBytes);
        final data = json.decode(body);

        if (data is Map && data['result'] is List) {
          return (data['result'] as List).cast<Map<String, dynamic>>();
        }
        if (data is List) {
          return data.cast<Map<String, dynamic>>();
        }
        return const <Map<String, dynamic>>[];
      } catch (e) {
        lastErr = Exception('Fallo en $url → $e');
      }
    }
    throw lastErr ?? Exception('No se pudo obtener paradas cercanas');
  }

  // ---------- Llegadas por poste ----------
  Future<List<Map<String, dynamic>>> arrivalsForStop(String stopIdRaw) async {
    final poste = _digitsOnly(stopIdRaw.trim());
    final url = Uri.parse('$basePostes/tuzsa-$poste.json');

    final data = await _getJsonWithRetry(url); // 👈 reintentos aquí
    if (data['destinos'] is List) {
      return (data['destinos'] as List).cast<Map<String, dynamic>>();
    }
    return const <Map<String, dynamic>>[];
  }

  // 👇 Códigos que consideramos "transitorios" y reintentables
  static const _retryableStatus = {404, 408, 425, 429, 500, 502, 503, 504};

  Future<Map<String, dynamic>> _getJsonWithRetry(
    Uri url, {
    int maxRetries = 3,
    Duration baseDelay = const Duration(milliseconds: 450),
  }) async {
    Exception? lastErr;

    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        final res = await http.get(url);
        if (res.statusCode == 200) {
          final body = utf8.decode(res.bodyBytes);
          final data = json.decode(body);
          if (data is Map<String, dynamic>) return data;
          throw Exception('Respuesta no válida en $url');
        }

        if (_retryableStatus.contains(res.statusCode)) {
          throw Exception('HTTP ${res.statusCode} ${res.reasonPhrase}');
        } else {
          // No reintentar: error definitivo (p.ej. 400/401/403/404 “real”)
          throw Exception('HTTP ${res.statusCode} ${res.reasonPhrase}');
        }
      } catch (e) {
        lastErr = Exception('Intento ${attempt + 1}/$maxRetries → $e');

        if (attempt == maxRetries - 1) break;

        // Exponential backoff + jitter
        final factor = math.pow(2, attempt).toDouble();
        final jitter = 0.75 + math.Random().nextDouble() * 0.5; // 0.75..1.25
        final waitMs = (baseDelay.inMilliseconds * factor * jitter).round();
        await Future.delayed(Duration(milliseconds: waitMs));
      }
    }

    throw lastErr ?? Exception('Fallo en $url');
  }

  // ---------- Detalle de línea ----------
  Future<Map<String, dynamic>> busLineDetail(String lineaRaw) async {
    final linea = _digitsOnly(lineaRaw.trim());
    final url = Uri.parse('$baseLineas/$linea.json');
    final r = await http.get(url);
    if (r.statusCode != 200) {
      throw Exception('HTTP ${r.statusCode} en $url');
    }
    final body = utf8.decode(r.bodyBytes);
    return json.decode(body) as Map<String, dynamic>;
  }

  // ---------- Detalle de poste ----------
  Future<Map<String, dynamic>> stopDetailByPoste(String posteRaw) async {
    final poste = _digitsOnly(posteRaw.trim());
    final url = Uri.parse('$basePostes/tuzsa-$poste.json');
    final data = await _getJsonWithRetry(url); // 👈 reintentos aquí
    return data;
  }

  // ---------- Utilidad: extraer poste desde "about" ----------
  String? extractPosteFromAbout(String? aboutUrl) {
    if (aboutUrl == null) return null;
    final m = RegExp(r'tuzsa-(\d+)').firstMatch(aboutUrl);
    return m?.group(1);
  }
}
