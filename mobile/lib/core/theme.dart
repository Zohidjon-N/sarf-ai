import 'package:flutter/material.dart';

ThemeData appTheme(Brightness brightness) => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0E473D), brightness: brightness),
  inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
);

const categoryColors = <String, Color>{
  'Oziq-ovqat': Color(0xFF43A047),
  'Transport': Color(0xFF1E88E5),
  'Kafe/Ovqat': Color(0xFFFB8C00),
  'Kommunal': Color(0xFF8E24AA),
  'Xaridlar': Color(0xFFD81B60),
  "Sog'liq": Color(0xFFE53935),
  'Boshqa': Color(0xFF757575),
};
