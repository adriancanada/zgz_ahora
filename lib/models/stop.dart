class Stop {
  final String id;
  final String name;
  final double lat;
  final double lon;
  final String? poste; // <-- NUEVO: nº de poste (p.ej. "401")

  Stop({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    this.poste,
  });

  // helper seguro
  static double? _asDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) {
      final s = v.replaceAll(',', '.').trim();
      return double.tryParse(s);
    }
    return null;
  }

  static String? _extractPoste(dynamic v) {
    final s = (v ?? '').toString();
    final m = RegExp(r'tuzsa-(\d+)').firstMatch(s);
    return m?.group(1);
  }

  factory Stop.fromJson(Map<String, dynamic> j) {
    // 1) intenta campos planos
    double? lat = _asDouble(j['lat'] ?? j['latitude']);
    double? lon = _asDouble(j['lon'] ?? j['longitude']);

    // 2) intenta GeoJSON: geometry.coordinates = [lon, lat]
    if ((lat == null || lon == null) && j['geometry'] is Map) {
      final geom = j['geometry'] as Map;
      final coords = geom['coordinates'];
      if (coords is List && coords.length >= 2) {
        // OJO: orden habitual es [lon, lat]
        lon = lon ?? _asDouble(coords[0]);
        lat = lat ?? _asDouble(coords[1]);
      }
    }

    // 3) si siguen nulos, pon 0.0 o lanza error (elige una)
    lat ??= 0.0;
    lon ??= 0.0;

    // intenta sacar el poste de varios campos
    String? poste =
        _extractPoste(j['id']) ??
        _extractPoste(j['about']) ??
        _extractPoste(j['link']) ??
        _extractPoste(j['title']);

    return Stop(
      id: (j['id'] ?? j['gtfsId'] ?? '').toString(),
      name: (j['name'] ?? j['title'] ?? 'Parada').toString(),
      lat: lat,
      lon: lon,
      poste: poste,
    );
  }
}
