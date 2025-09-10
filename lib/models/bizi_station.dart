class BiziStation {
  final int id;
  final String name;
  final double lat;
  final double lon;
  final int bikes;
  final int docks;
  BiziStation({
    required this.id,
    required this.name,
    required this.lat,
    required this.lon,
    required this.bikes,
    required this.docks,
  });
  factory BiziStation.fromJson(Map<String, dynamic> j) => BiziStation(
    id: j['id'],
    name: j['name'],
    lat: (j['lat']).toDouble(),
    lon: (j['lon']).toDouble(),
    bikes: j['bikes'] ?? 0,
    docks: j['docks'] ?? 0,
  );
}
