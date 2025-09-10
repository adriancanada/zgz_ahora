class Pharmacy {
  final int id;
  final String name;
  final String address;
  final String phone;
  final String? horario; // puede venir con etiquetas HTML
  final double lat;
  final double lon;
  final String? email;

  Pharmacy({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.lat,
    required this.lon,
    this.horario,
    this.email,
  });

  factory Pharmacy.fromJson(Map<String, dynamic> json) {
    final coords = json['geometry']?['coordinates'];
    return Pharmacy(
      id: json['id'] ?? 0,
      name: json['title'] ?? '',
      address: json['calle'] ?? '',
      phone: (json['telefonos'] ?? '').toString(),
      lat: coords != null && coords.length == 2
          ? (coords[1] as num).toDouble()
          : 0.0,
      lon: coords != null && coords.length == 2
          ? (coords[0] as num).toDouble()
          : 0.0,
      horario: json['horario'],
      email: json['email'],
    );
  }

  // --- CSV (nuevo) ---
  // El CSV trae:
  // id;title;telefonos;email;fax;horario;descripcion;servicios;url;clasificacion;calle;geometry;guardia;type
  // id viene como URL, geometry viene "lon,lat"
  factory Pharmacy.fromCsv(Map<String, String> row) {
    final idUrl = row['id'] ?? '';
    final idMatch = RegExp(r'(\d+)$').firstMatch(idUrl);
    final id = int.tryParse(idMatch?.group(1) ?? '') ?? 0;

    final geom = (row['geometry'] ?? '').trim();
    final parts = geom.split(',');
    final lon = parts.isNotEmpty ? double.tryParse(parts[0]) ?? 0.0 : 0.0;
    final lat = parts.length > 1 ? double.tryParse(parts[1]) ?? 0.0 : 0.0;

    return Pharmacy(
      id: id,
      name: row['title'] ?? '',
      address: row['calle'] ?? '',
      phone: (row['telefonos'] ?? '').trim(),
      lat: lat,
      lon: lon,
      horario: (row['horario'] ?? '').trim().isEmpty
          ? null
          : row['horario']!.trim(),
      email: (row['email'] ?? '').trim().isEmpty ? null : row['email']!.trim(),
    );
  }
}
