import 'package:flutter/material.dart';
import 'package:zgz_ahora/monetizacion/ads_manager.dart';
import 'core/theme.dart';
import 'core/bottom_nav.dart';

class ZgzApp extends StatefulWidget {
  const ZgzApp({super.key});
  @override
  State<ZgzApp> createState() => _ZgzAppState();
}

class _ZgzAppState extends State<ZgzApp> {
  @override
  void initState() {
    super.initState();
    AdsManager.init();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZGZ Ahora',
      theme: light,
      darkTheme: dark,
      home: const Shell(),
    );
  }
}
