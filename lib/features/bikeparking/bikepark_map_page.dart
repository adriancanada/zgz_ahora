import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:zgz_ahora/models/bike_parking.dart';
import 'package:zgz_ahora/repositories/bikepark_repo.dart';
import '../../data/sources/zgz_bikepark_api.dart';
import '../../data/sources/zgz_mock.dart';

class BikeparkMapPage extends StatefulWidget {
  const BikeparkMapPage({super.key});
  @override
  State<BikeparkMapPage> createState() => _BikeparkMapPageState();
}

class _BikeparkMapPageState extends State<BikeparkMapPage> {
  final repo = BikeparkRepo(
    api: ZgzBikeparkApi(),
    mock: ZgzMock(),
    useMock: true,
  );
  List<BikeParking> parks = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await repo.all();
    if (mounted) {
      setState(() {
        parks = data;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = parks.isEmpty
        ? const LatLng(41.6488, -0.8891)
        : LatLng(parks.first.lat, parks.first.lon);
    return Scaffold(
      appBar: AppBar(title: const Text('Aparcabicis')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 13),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                ),
                MarkerLayer(
                  markers: parks.map((p) {
                    return Marker(
                      point: LatLng(p.lat, p.lon),
                      width: 40,
                      height: 40,
                      child: Tooltip(
                        message: 'Capacidad: ${p.capacity}',
                        child: const Icon(Icons.local_parking, size: 34),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
    );
  }
}
