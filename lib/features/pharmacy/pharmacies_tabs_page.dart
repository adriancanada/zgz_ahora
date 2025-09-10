// features/pharmacy/pharmacies_tabs_page.dart
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:zgz_ahora/data/sources/zgz_api.dart';
import 'package:zgz_ahora/models/pharmacy.dart';
import 'package:zgz_ahora/repositories/pharmacy_repo.dart';
import 'pharmacy_detail_page.dart';

class PharmaciesTabsPage extends StatelessWidget {
  const PharmaciesTabsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          // 🔹 Cabecera con degradado
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  cs.primary, // color principal (azulado)
                  cs.primaryContainer, // tono más suave
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(16),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: TabBar(
                labelColor: cs.onPrimary, // texto/icono seleccionados
                unselectedLabelColor: cs.onPrimary.withOpacity(0.7),
                indicatorColor: cs.onPrimary,
                indicatorWeight: 3,
                tabs: const [
                  Tab(icon: Icon(Icons.local_hospital), text: 'De guardia'),
                  Tab(icon: Icon(Icons.access_time), text: 'Horario ampliado'),
                ],
              ),
            ),
          ),

          // 🔹 Contenido de pestañas
          const Expanded(
            child: TabBarView(
              children: [
                _PharmacyList(kind: _Kind.guard),
                _PharmacyList(kind: _Kind.extended),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _Kind { guard, extended }

class _PharmacyList extends StatefulWidget {
  final _Kind kind;
  const _PharmacyList({required this.kind});

  @override
  State<_PharmacyList> createState() => _PharmacyListState();
}

class _PharmacyListState extends State<_PharmacyList> {
  final repo = PharmacyRepo(api: ZgzApi());
  bool loading = true;
  String? error;
  List<Pharmacy> items = [];
  Position? pos;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _cleanHtml(String? raw) {
    if (raw == null) return '';
    final noTags = raw.replaceAll(RegExp(r'<[^>]+>'), ' ');
    return noTags.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _cleanPhone(String? raw) =>
      (raw ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
  String _fmtDist(double m) =>
      m < 950 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = switch (widget.kind) {
        _Kind.guard => await repo.guardToday(),
        _Kind.extended => await repo.horarioAmpliado(),
      };

      Position? p;
      try {
        var perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.denied ||
            perm == LocationPermission.deniedForever) {
          perm = await Geolocator.requestPermission();
        }
        if (perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse) {
          p = await Geolocator.getCurrentPosition();
        }
      } catch (_) {
        p = null;
      }

      final sorted = List<Pharmacy>.of(data);
      if (p != null) {
        final dist = Distance();
        sorted.sort((a, b) {
          final d1 = dist(
            LatLng(p!.latitude, p.longitude),
            LatLng(a.lat, a.lon),
          );
          final d2 = dist(
            LatLng(p.latitude, p.longitude),
            LatLng(b.lat, b.lon),
          );
          return d1.compareTo(d2);
        });
      }

      if (!mounted) return;
      setState(() {
        items = sorted;
        pos = p;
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

  Future<void> _openMapsChooser(double lat, double lon, String? label) async {
    final name = Uri.encodeComponent(label ?? 'Farmacia');
    final gmapsApp = Uri.parse(
      'comgooglemaps://?q=$lat,$lon($name)&center=$lat,$lon&zoom=16',
    );
    final gmapsWeb = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lon',
    );
    final appleMaps = Uri.parse('http://maps.apple.com/?q=$name&ll=$lat,$lon');
    final geo = Uri.parse('geo:$lat,$lon?q=$lat,$lon($name)');

    Future<void> open(Uri u) async =>
        launchUrl(u, mode: LaunchMode.externalApplication);
    if (!mounted) return;

    if (Platform.isIOS) {
      final canGoogle = await canLaunchUrl(gmapsApp);
      await showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.map),
                title: const Text('Apple Maps'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(appleMaps);
                },
              ),
              if (canGoogle)
                ListTile(
                  leading: const Icon(Icons.map_outlined),
                  title: const Text('Google Maps'),
                  onTap: () async {
                    Navigator.pop(context);
                    await open(gmapsApp);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Navegador'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(gmapsWeb);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    final canGoogle = await canLaunchUrl(gmapsApp);
    final canGeo = await canLaunchUrl(geo);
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
                title: const Text('Google Maps'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(gmapsApp);
                },
              ),
            if (canGeo)
              ListTile(
                leading: const Icon(Icons.explore),
                title: const Text('Otra app de mapas'),
                onTap: () async {
                  Navigator.pop(context);
                  await open(geo);
                },
              ),
            ListTile(
              leading: const Icon(Icons.public),
              title: const Text('Navegador'),
              onTap: () async {
                Navigator.pop(context);
                await open(gmapsWeb);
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

    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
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
      );
    }
    if (items.isEmpty) return const Center(child: Text('Sin resultados'));

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final p = items[i];
        final phone = _cleanPhone(p.phone);
        final horario = _cleanHtml(p.horario);
        double? meters;
        if (pos != null) {
          meters = Distance()(
            LatLng(pos!.latitude, pos!.longitude),
            LatLng(p.lat, p.lon),
          );
        }

        return Material(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PharmacyDetailPage(pharmacy: p),
              ),
            ),
            onLongPress: () => _openMapsChooser(p.lat, p.lon, p.name),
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
                        Icons.local_pharmacy_rounded,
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
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                              // Distancia (opcional)
                              if (meters != null) ...[
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.place_outlined,
                                      size: 16,
                                      color: cs.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _fmtDist(meters),
                                      style: text.labelSmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                          if (horario.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
                          if (phone.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _extractPhones(phone).map((num) {
                                return InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => launchUrl(Uri.parse('tel:$num')),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                      horizontal: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.secondaryContainer.withOpacity(
                                        0.6,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.phone_iphone,
                                          size: 16,
                                          color: cs.onSecondaryContainer,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          num,
                                          style: text.labelMedium?.copyWith(
                                            color: cs.onSecondaryContainer,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      children: [
                        IconButton(
                          tooltip: 'Abrir en mapas',
                          onPressed: () =>
                              _openMapsChooser(p.lat, p.lon, p.name),
                          icon: const Icon(Icons.map),
                          color: cs.primary,
                        ),
                        /*if (phone.isNotEmpty)
                          IconButton(
                            tooltip: 'Llamar',
                            onPressed: () => launchUrl(Uri.parse('tel:$phone')),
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
    );
  }

  List<String> _extractPhones(String raw) {
    final matches = RegExp(r'\d{9}').allMatches(raw);
    return matches.map((m) => m.group(0)!).toList();
  }
}
