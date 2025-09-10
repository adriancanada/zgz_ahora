import 'package:flutter/material.dart';
import 'package:zgz_ahora/features/home/home_tab.dart';
import 'package:zgz_ahora/monetizacion/ads_manager.dart'; // 👈 importa el banner
import 'package:zgz_ahora/tram/tram_lookup_page.dart';
import '../features/transport/nearby_stops_page.dart';
import '../features/bizi/bizi_map_page.dart';
import '../features/events/events_list_page.dart';
import '../features/news/news_list_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  final titles = const [
    'Farmacias',
    'Bus',
    'Tranvía',
    'Acitvidades',
    'Noticias',
  ];

  late final screens = <Widget>[
    const HomeTab(), // contenido sin Scaffold propio
    const NearbyStopsPage(inShell: true), // evita su barra inferior propia
    const TramLookupPage(),
    const EventsListPage(),
    const NewsListPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(titles[index])),
      body: IndexedStack(index: index, children: screens),

      // 👇 Banner + NavigationBar juntos para evitar barras duplicadas
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 🔹 Banner global (si lo quieres solo en Inicio, usa: if (index == 0) ... )
          SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: const SizedBox(height: 50, child: AdBanner()),
            ),
          ),

          // 🔹 Barra de navegación inferior (única)
          NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.directions_bus),
                selectedIcon: Icon(Icons.directions_bus_filled),
                label: 'Transporte',
              ),
              NavigationDestination(
                icon: Icon(Icons.tram),
                selectedIcon: Icon(Icons.tram),
                label: 'Tranvía',
              ),
              NavigationDestination(
                icon: Icon(Icons.event_outlined),
                selectedIcon: Icon(Icons.event),
                label: 'Cultura',
              ),
              NavigationDestination(
                icon: Icon(Icons.article_outlined),
                selectedIcon: Icon(Icons.article),
                label: 'Noticias',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
