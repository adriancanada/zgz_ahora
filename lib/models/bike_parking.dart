class BikeParking {
  final String id;
  final double lat;
  final double lon;
  final int capacity;
  BikeParking({
    required this.id,
    required this.lat,
    required this.lon,
    required this.capacity,
  });
  factory BikeParking.fromJson(Map<String, dynamic> j) => BikeParking(
    id: j['id'].toString(),
    lat: (j['lat']).toDouble(),
    lon: (j['lon']).toDouble(),
    capacity: j['capacity'] ?? 0,
  );
}
