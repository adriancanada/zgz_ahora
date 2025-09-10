import 'dart:io' show Platform;
import 'dart:math' as math; // para distancia Haversine
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zgz_ahora/features/poste_lookup_page.dart';

import 'package:zgz_ahora/models/stop.dart';
import 'package:zgz_ahora/monetizacion/ads_manager.dart';
import 'package:zgz_ahora/repositories/transport_repo.dart';
import '../../data/sources/zgz_api.dart';
import '../../data/sources/zgz_mock.dart';

import 'stop_detail_page.dart';

class NearbyStopsPage extends StatefulWidget {
  const NearbyStopsPage({super.key, required this.inShell});
  final bool inShell;

  @override
  State<NearbyStopsPage> createState() => _NearbyStopsPageState();
}

class _NearbyStopsPageState extends State<NearbyStopsPage> {
  final repo = TransportRepo(api: ZgzApi(), mock: ZgzMock(), useMock: false);

  List<Stop> stops = [];
  Stop? _nearest; // parada más cercana
  Position? _pos; // posición del usuario
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Distancia Haversine en metros
  double _distMeters(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371000.0; // radio Tierra en m
    final p = math.pi / 180.0;
    final dLat = (lat2 - lat1) * p;
    final dLon = (lon2 - lon1) * p;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * p) *
            math.cos(lat2 * p) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return R * c;
  }

  Future<void> _load() async {
    try {
      List<Stop> data;
      Position? pos;

      if (repo.useMock) {
        data = await repo.nearbyStops(lat: 0, lon: 0);
      } else {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied ||
            perm == LocationPermission.deniedForever) {
          perm = await Geolocator.requestPermission();
        }
        pos = await Geolocator.getCurrentPosition();
        data = await repo.nearbyStops(lat: pos.latitude, lon: pos.longitude);
      }

      // Elegimos la más cercana (si tenemos posición)
      Stop? nearest;
      if (data.isNotEmpty) {
        if (pos != null) {
          double best = double.infinity;
          for (final s in data) {
            final d = _distMeters(pos.latitude, pos.longitude, s.lat, s.lon);
            if (d < best) {
              best = d;
              nearest = s;
            }
          }
        } else {
          nearest = data.first;
        }
      }

      if (!mounted) return;
      setState(() {
        stops = data;
        _pos = pos;
        _nearest = nearest;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString());
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  void _openPosteLookup() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PosteLookupPage()),
    );
  }

  void _showPosteHelp() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.confirmation_number_outlined, color: cs.primary),
                  const SizedBox(width: 8),
                  Text(
                    '¿Qué es el poste?',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'El “poste” es el número identificador de la parada. '
                'Lo verás en la marquesina o en la placa del poste, junto al '
                'nombre de la parada. Ej.: “Poste 1003”.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  icon: const Icon(Icons.search),
                  label: const Text('Consultar por poste'),
                  onPressed: () {
                    Navigator.pop(context);
                    _openPosteLookup();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===== Helper para abrir Apple/Google Maps =====
  Future<void> openMapsChooser({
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
  // ===== Fin helper =====

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    // Distancia de la parada más cercana (si hay posición)
    double? meters;
    if (_nearest != null && _pos != null) {
      meters = _distMeters(
        _pos!.latitude,
        _pos!.longitude,
        _nearest!.lat,
        _nearest!.lon,
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Cabecera con un solo CTA y ayuda
          // 🔹 Cabecera con los botones
          SliverAppBar(
            pinned: true,
            automaticallyImplyLeading: false,
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            expandedHeight: 120,
            collapsedHeight: 120,
            title: null,
            toolbarHeight: 0,
            flexibleSpace: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cs.primary, cs.primaryContainer],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: _QuickAction(
                          label: 'Consultar por poste',
                          icon: Icons.confirmation_number_outlined,
                          onTap: _openPosteLookup,
                          bg: cs.onPrimary.withOpacity(0.08),
                          fg: cs.onPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _QuickAction(
                          label: '¿Qué es el poste?',
                          icon: Icons.help_outline,
                          onTap:
                              _showPosteHelp, // 👉 función que abre un diálogo explicativo
                          bg: cs.onPrimary.withOpacity(0.08),
                          fg: cs.onPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Errores
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            sliver: SliverToBoxAdapter(
              child: error != null
                  ? _ErrorCard(message: error!, onRetry: _load)
                  : const SizedBox.shrink(),
            ),
          ),

          // Estado de carga / vacío / parada única
          if (loading)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_nearest == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('No hay paradas cerca ahora mismo')),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              sliver: SliverToBoxAdapter(
                child: error != null
                    ? _ErrorCard(message: error!, onRetry: _load)
                    : loading
                    ? const Center(child: CircularProgressIndicator())
                    : stops.isEmpty
                    ? const Text('No se encontró ninguna parada cercana')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 🔹 Texto explicativo
                          Text(
                            'Tu parada más cercana es:',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 12),

                          // 🔹 La tarjeta con la parada
                          _StopCard(
                            stop: stops.first,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    StopDetailPage(stop: stops.first),
                              ),
                            ),
                            onOpenMaps: () => openMapsChooser(
                              lat: stops.first.lat,
                              lng: stops.first.lon,
                              label: stops.first.name,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
        ],
      ),

      // Banner de anuncios (fijo abajo si NO estamos en el shell)
      bottomNavigationBar: widget.inShell
          ? null
          : SafeArea(
              top: false,
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: const SizedBox(height: 50, child: AdBanner()),
              ),
            ),
    );
  }
}

class _StopCard extends StatelessWidget {
  final Stop stop;
  final double? meters; // 👈 NUEVO: distancia en metros
  final VoidCallback onTap;
  final VoidCallback onOpenMaps;
  const _StopCard({
    required this.stop,
    required this.onTap,
    required this.onOpenMaps,
    this.meters,
  });

  String _cleanStopName(String raw) {
    return raw
        .replaceAll(RegExp(r'^\([^)]*\)\s*'), '')
        .replaceAll(RegExp(r'\s*\([^)]*\)$'), '')
        .trim();
  }

  String _fmtDistance(double m) {
    if (m < 950) return '${m.round()} m';
    return '${(m / 1000).toStringAsFixed(1)} km';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      onLongPress: onOpenMaps,
      child: Ink(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cs.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.directions_bus, color: cs.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nombre
                    Text(
                      _cleanStopName(stop.name),
                      style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: cs.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    // Chips: Poste + Distancia (si hay)
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (stop.poste != null && stop.poste!.isNotEmpty)
                          _Pill(
                            icon: Icons.confirmation_number_outlined,
                            label: 'Poste ${stop.poste}',
                          ),
                        if (meters != null)
                          _Pill(
                            icon: Icons.place_outlined,
                            label: _fmtDistance(meters!),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Abrir en mapas',
                onPressed: onOpenMaps,
                icon: const Icon(Icons.map),
                color: cs.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color bg;
  final Color fg;
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _Pill({required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final content = Row(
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
    );

    final pill = Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withOpacity(0.6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: content,
    );

    if (onTap == null) return pill;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: pill,
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.error.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: cs.onErrorContainer),
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
            style: TextButton.styleFrom(foregroundColor: cs.onErrorContainer),
          ),
        ],
      ),
    );
  }
}
