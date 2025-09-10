import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:zgz_ahora/models/bizi_station.dart';
import 'package:zgz_ahora/repositories/bizi_repo.dart';
import '../../data/sources/zgz_bizi_api.dart';
import '../../data/sources/zgz_mock.dart';

class BiziMapPage extends StatefulWidget {
  const BiziMapPage({super.key});
  @override
  State<BiziMapPage> createState() => _BiziMapPageState();
}

class _BiziMapPageState extends State<BiziMapPage> {
  final repo = BiziRepo(api: ZgzBiziApi(), mock: ZgzMock(), useMock: true);
  List<BiziStation> stations = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await repo.stations();
    if (mounted) {
      setState(() {
        stations = data;
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = stations.isEmpty
        ? const LatLng(41.6488, -0.8891)
        : LatLng(stations.first.lat, stations.first.lon);
    return Scaffold(
      appBar: AppBar(title: const Text('Bizi Zaragoza')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 13),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                ),
                MarkerLayer(
                  markers: stations.map((s) {
                    return Marker(
                      point: LatLng(s.lat, s.lon),
                      width: 44,
                      height: 44,
                      child: Tooltip(
                        message:
                            '${s.name}\nBicis: ${s.bikes} • Anclajes: ${s.docks}',
                        child: const Icon(Icons.pedal_bike, size: 36),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
    );
  }
}
