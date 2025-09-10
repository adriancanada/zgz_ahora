import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:zgz_ahora/models/pharmacy.dart';
import 'package:zgz_ahora/repositories/pharmacy_repo.dart';
import '../../data/sources/zgz_api.dart';
import '../../data/sources/zgz_mock.dart';

import 'pharmacy_detail_page.dart';

class GuardPage extends StatefulWidget {
  const GuardPage({super.key});

  @override
  State<GuardPage> createState() => _GuardPageState();
}

class _GuardPageState extends State<GuardPage> {
  final repo = PharmacyRepo(api: ZgzApi());

  bool loading = true;
  String? error;
  List<Pharmacy> list = [];

  Position? _pos; // ubicación del usuario (si disponible)

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Limpia tags HTML del horario
  String _cleanHtml(String? raw) {
    if (raw == null) return '';
    final noTags = raw.replaceAll(RegExp(r'<[^>]+>'), ' ');
    return noTags.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  // Normaliza el teléfono para "tel:"
  String _cleanPhone(String? raw) {
    if (raw == null) return '';
    return raw.replaceAll(RegExp(r'[^0-9+]'), '');
  }

  // Formatea distancia (m o km)
  String _fmtDistance(double meters) {
    if (meters < 950) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      // 1) Cargar lista desde API
      final data = await repo.horarioAmpliado();

      // 2) Intentar obtener ubicación (permiso + posición)
      Position? pos;
      try {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied ||
            perm == LocationPermission.deniedForever) {
          perm = await Geolocator.requestPermission();
        }
        if (perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse) {
          pos = await Geolocator.getCurrentPosition();
        }
      } catch (_) {
        // Si falla, simplemente no ordenamos por distancia
        pos = null;
      }

      // 3) Ordenar por cercanía si tenemos pos
      List<Pharmacy> sorted = List.of(data);
      if (pos != null) {
        final distance = Distance();
        sorted.sort((a, b) {
          final d1 = distance(
            LatLng(pos!.latitude, pos.longitude),
            LatLng(a.lat, a.lon),
          );
          final d2 = distance(
            LatLng(pos.latitude, pos.longitude),
            LatLng(b.lat, b.lon),
          );
          return d1.compareTo(d2);
        });
      }

      if (!mounted) return;
      setState(() {
        list = sorted;
        _pos = pos;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error cargando farmacias: $e')));
    }
  }

  // Selector Apple/Google Maps (o web)
  Future<void> _openMapsChooser({
    required double lat,
    required double lng,
    String? label,
  }) async {
    final name = Uri.encodeComponent(label ?? 'Farmacia');
    final gmapsUriApp = Uri.parse(
      'comgooglemaps://?q=$lat,$lng($name)&center=$lat,$lng&zoom=16',
    );
    final gmapsUriWeb = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    final appleMapsUri = Uri.parse(
      'http://maps.apple.com/?q=$name&ll=$lat,$lng',
    );
    final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng($name)');

    Future<void> open(Uri uri) async {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }

    if (!mounted) return;

    if (Platform.isIOS) {
      final canGoogle = await canLaunchUrl(gmapsUriApp);
      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.map),
                title: const Text('Abrir en Apple Maps'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(appleMapsUri);
                },
              ),
              if (canGoogle)
                ListTile(
                  leading: const Icon(Icons.map_outlined),
                  title: const Text('Abrir en Google Maps'),
                  onTap: () async {
                    Navigator.pop(context);
                    await open(gmapsUriApp);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Abrir en el navegador'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(gmapsUriWeb);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    final canGoogle = await canLaunchUrl(gmapsUriApp);
    final canGeo = await canLaunchUrl(geoUri);

    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canGoogle)
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: const Text('Abrir en Google Maps'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(gmapsUriApp);
                },
              ),
            if (canGeo)
              ListTile(
                leading: const Icon(Icons.explore),
                title: const Text('Abrir en otra app de mapas'),
                subtitle: const Text('Here, Maps, etc.'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(geoUri);
                },
              ),
            ListTile(
              leading: const Icon(Icons.public),
              title: const Text('Abrir en el navegador'),
              onTap: () async {
                Navigator.pop(context);
                await open(gmapsUriWeb);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Farmacias de guardia')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Error: $error', textAlign: TextAlign.center),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : list.isEmpty
          ? const Center(child: Text('No hay farmacias disponibles'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final p = list[i];
                final phone = _cleanPhone(p.phone);
                final horario = _cleanHtml(p.horario);
                double? meters;

                if (_pos != null) {
                  final d = Distance().call(
                    LatLng(_pos!.latitude, _pos!.longitude),
                    LatLng(p.lat, p.lon),
                  );
                  meters = d; // double (m)
                }

                return Material(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PharmacyDetailPage(pharmacy: p),
                        ),
                      );
                    },
                    onLongPress: () =>
                        _openMapsChooser(lat: p.lat, lng: p.lon, label: p.name),
                    child: Ink(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.local_pharmacy,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style: text.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurface,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p.address,
                                          style: text.bodyMedium?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (meters != null) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 4,
                                            horizontal: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: cs.secondaryContainer
                                                .withOpacity(0.6),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          child: Text(
                                            _fmtDistance(meters),
                                            style: text.labelSmall?.copyWith(
                                              color: cs.onSecondaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (horario.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.access_time,
                                          size: 16,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            horario,
                                            style: text.labelLarge?.copyWith(
                                              color: cs.onSurfaceVariant,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  /*if (phone.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: () =>
                                          launchUrl(Uri.parse('tel:$phone')),
                                      child: Text(
                                        phone,
                                        style: text.labelMedium?.copyWith(
                                          color: cs.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],*/
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              children: [
                                IconButton(
                                  tooltip: 'Abrir en mapas',
                                  onPressed: () => _openMapsChooser(
                                    lat: p.lat,
                                    lng: p.lon,
                                    label: p.name,
                                  ),
                                  icon: const Icon(Icons.map),
                                  color: cs.primary,
                                ),
                                /* if (phone.isNotEmpty)
                                  IconButton(
                                    tooltip: 'Llamar',
                                    onPressed: () =>
                                        launchUrl(Uri.parse('tel:$phone')),
                                    icon: const Icon(Icons.phone),
                                    color: cs.primary,
                                  ),*/
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
