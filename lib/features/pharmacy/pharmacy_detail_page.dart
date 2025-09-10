import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zgz_ahora/models/pharmacy.dart';

class PharmacyDetailPage extends StatelessWidget {
  final Pharmacy pharmacy;
  const PharmacyDetailPage({super.key, required this.pharmacy});

  @override
  Widget build(BuildContext context) {
    final LatLng center = LatLng(pharmacy.lat, pharmacy.lon);
    final phones = _extractPhones(pharmacy.phone);
    return Scaffold(
      appBar: AppBar(title: Text(pharmacy.name)),
      body: Column(
        children: [
          SizedBox(
            height: 220,
            child: FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: 16),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 40,
                      height: 40,
                      child: const Icon(Icons.location_on, size: 40),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.place),
            title: Text(pharmacy.address),
          ),
          // 🔹 Teléfonos (uno por línea). Si no hay, no pinta nada.
          ...phones.map(
            (n) => ListTile(
              leading: const Icon(Icons.phone_iphone),
              title: Text(_fmtEsPhone(n)),
              onTap: () => launchUrl(Uri.parse('tel:${_asTel(n)}')),
            ),
          ),

          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              icon: const Icon(Icons.directions),
              label: const Text('Abrir en Google Maps'),
              onPressed: () {
                final uri = Uri.parse(
                  'https://www.google.com/maps/search/?api=1&query=${pharmacy.lat},${pharmacy.lon}',
                );
                launchUrl(uri, mode: LaunchMode.externalApplication);
              },
            ),
          ),
        ],
      ),
    );
  }
}

List<String> _extractPhones(String raw) {
  // normaliza espacios raros y extrae secuencias tipo +34 976 123 456, etc.
  final text = raw.replaceAll(RegExp(r'\s+'), ' ');
  final matches = RegExp(r'\+?\d[\d\s\-\.\(\)]{6,}\d').allMatches(text);
  final cleaned = matches
      .map((m) => m.group(0)!)
      .map((s) => s.replaceAll(RegExp(r'[^+\d]'), ''))
      .map((s) {
        s = s.replaceFirst(RegExp(r'^\+?0034'), '+34');
        s = s.replaceFirst(RegExp(r'^\+?34\+?34'), '+34');
        return s;
      })
      .where((s) => s.length >= 9)
      .toSet() // quita duplicados exactos
      .toList();
  return cleaned;
}

String _fmtEsPhone(String n) {
  var s = n;
  if (s.startsWith('+34')) s = s.substring(3);
  final digits = s.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 9) {
    return '${digits.substring(0, 3)} ${digits.substring(3, 6)} ${digits.substring(6)}';
  }
  return n;
}

String _asTel(String n) {
  if (n.startsWith('+')) return n;
  final digits = n.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 9) return '+34$digits';
  return digits;
}
