// utils/maps_launcher.dart
import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openMapsChooser(
  BuildContext context, {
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
  final appleMapsUri = Uri.parse('http://maps.apple.com/?q=$name&ll=$lat,$lng');
  final geoUri = Uri.parse(
    'geo:$lat,$lng?q=$lat,$lng($name)',
  ); // Android: cualquier app de mapas

  Future<void> launch(Uri uri) async {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // iOS: Apple Maps + (si está) Google Maps
  if (Platform.isIOS) {
    final canGoogle = await canLaunchUrl(gmapsUriApp);
    // hoja de opciones
    // ignore: use_build_context_synchronously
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

  // Android: Google Maps si está; si no, intent geo; y como fallback, web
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
