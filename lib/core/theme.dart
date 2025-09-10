import 'package:flutter/material.dart';

final light = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF0066CC),
    brightness: Brightness.light,
  ),
  useMaterial3: true,
);
final dark = ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF8AB4F8),
    brightness: Brightness.dark,
  ),
  useMaterial3: true,
);
