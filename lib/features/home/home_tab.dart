// lib/features/home/home_tab.dart
import 'package:flutter/material.dart';
import 'package:zgz_ahora/features/pharmacy/pharmacies_tabs_page.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});
  @override
  Widget build(BuildContext context) {
    // contenido de inicio: farmacias con TabBar interno (sin Scaffold)
    return const PharmaciesTabsPage();
  }
}
