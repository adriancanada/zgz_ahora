class LineStop {
  final String poste; // solo el número, ej. "401"
  final String title; // nombre visible de la parada
  final double lat;
  final double lon;

  LineStop({
    required this.poste,
    required this.title,
    required this.lat,
    required this.lon,
  });
}
