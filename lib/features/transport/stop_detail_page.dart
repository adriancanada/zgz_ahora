import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zgz_ahora/features/transport/widgets/arrival_row.dart';
import 'package:zgz_ahora/models/stop.dart';
import 'package:zgz_ahora/monetizacion/ads_manager.dart';
import 'package:zgz_ahora/repositories/transport_repo.dart';
import '../../data/sources/zgz_api.dart';
import '../../data/sources/zgz_mock.dart';

class StopDetailPage extends StatefulWidget {
  final Stop stop;
  const StopDetailPage({super.key, required this.stop});

  @override
  State<StopDetailPage> createState() => _StopDetailPageState();
}

class _StopDetailPageState extends State<StopDetailPage> {
  final repo = TransportRepo(api: ZgzApi(), mock: ZgzMock(), useMock: false);
  late Future<StopConsultaResult> _future;

  @override
  void initState() {
    super.initState();
    if (widget.stop.poste == null || widget.stop.poste!.isEmpty) {
      _future = Future.error(
        'No se identificó el nº de poste para esta parada.',
      );
    } else {
      _future = repo.arrivalsByPoste(widget.stop.poste!);
    }
  }

  // Limpia cualquier "(...)" al final del nombre
  String _cleanStopName(String raw) {
    return raw.replaceAll(RegExp(r'\s*\([^)]*\)$'), '').trim();
  }

  // Helper para abrir Apple/Google Maps
  Future<void> _openMapsChooser({
    required double lat,
    required double lng,
    String? label,
  }) async {
    final name = Uri.encodeComponent(label ?? 'Parada');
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

    Future<void> launch(Uri uri) async {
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
                  await launch(appleMapsUri);
                },
              ),
              if (canGoogle)
                ListTile(
                  leading: const Icon(Icons.map_outlined),
                  title: const Text('Abrir en Google Maps'),
                  onTap: () async {
                    Navigator.pop(context);
                    await launch(gmapsUriApp);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Abrir en el navegador (Google Maps)'),
                onTap: () async {
                  Navigator.pop(context);
                  await launch(gmapsUriWeb);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    // Android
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
                  await launch(gmapsUriApp);
                },
              ),
            if (canGeo)
              ListTile(
                leading: const Icon(Icons.explore),
                title: const Text('Abrir en otra app de mapas'),
                subtitle: const Text('Here, Maps, etc.'),
                onTap: () async {
                  Navigator.pop(context);
                  await launch(geoUri);
                },
              ),
            ListTile(
              leading: const Icon(Icons.public),
              title: const Text('Abrir en el navegador (Google Maps)'),
              onTap: () async {
                Navigator.pop(context);
                await launch(gmapsUriWeb);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(int? m, String raw) {
    if (m == null || m == 0) {
      final s = raw.replaceAll('.', '').trim();
      return s.isEmpty ? '—' : s;
    }
    return '$m min';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final stop = widget.stop;

    return Scaffold(
      appBar: AppBar(
        title: Text(_cleanStopName(stop.name)),
        actions: [
          IconButton(
            tooltip: 'Abrir en mapas',
            icon: const Icon(Icons.map),
            onPressed: () => _openMapsChooser(
              lat: stop.lat,
              lng: stop.lon,
              label: stop.name,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.primaryContainer, cs.surface],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border(bottom: BorderSide(color: cs.outlineVariant)),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.directions_bus, color: cs.onPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    runSpacing: 4,
                    spacing: 8,
                    children: [
                      _HeaderPill(
                        icon: Icons.confirmation_number_outlined,
                        label: 'Poste ${stop.poste ?? '—'}',
                      ),
                      // Eliminada la píldora de coordenadas
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Contenido
          Expanded(
            child: FutureBuilder<StopConsultaResult>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('Error: ${snap.error}'));
                }
                final data = snap.data!;
                if (data.arrivals.isEmpty) {
                  return const Center(child: Text('Sin tiempos disponibles'));
                }

                // Agrupamos por destino/sentido
                final byDest = <String, List<ArrivalByLine>>{};
                for (final a in data.arrivals) {
                  byDest.putIfAbsent(a.destination, () => []).add(a);
                }

                // Construimos bloques
                final blocks = byDest.entries.map((e) {
                  final destino = e.key;
                  final items = e.value;

                  // Orden por 1º tiempo ascendente
                  items.sort(
                    (a, b) => (a.firstMinutes ?? 999).compareTo(
                      b.firstMinutes ?? 999,
                    ),
                  );

                  return _ArrivalBlock(
                    destino: destino,
                    items: items.map((a) {
                      return ArrivalRow(
                        line: a.line,
                        destination: destino,
                        firstTime: _fmt(a.firstMinutes, a.firstRaw),
                        secondTime: _fmt(a.secondMinutes, a.secondRaw),
                      );
                    }).toList(),
                  );
                }).toList();

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: blocks,
                );
              },
            ),
          ),

          // Banner ads
          Container(
            decoration: BoxDecoration(
              color: cs.surface,
              border: Border(top: BorderSide(color: cs.outlineVariant)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: const Center(child: AdBanner()),
          ),
        ],
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _HeaderPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withOpacity(0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: cs.onSecondaryContainer),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: cs.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class _ArrivalBlock extends StatelessWidget {
  final String destino;
  final List<Widget> items;
  const _ArrivalBlock({required this.destino, required this.items});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sentido: $destino',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          ...items.expand((w) => [w, const SizedBox(height: 8)]).toList()
            ..removeLast(),
        ],
      ),
    );
  }
}
