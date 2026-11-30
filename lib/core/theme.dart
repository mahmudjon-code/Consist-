import 'package:flutter/material.dart';

class Accent {
  const Accent(this.id, this.color, this.onColor);
  final String id;
  final Color color;
  final Color onColor;
}

const accents = <Accent>[
  Accent('violet', Color(0xFF8B6CF0), Colors.white),
  Accent('blue', Color(0xFF4C8DFF), Colors.white),
  Accent('teal', Color(0xFF1FC8B5), Color(0xFF06251F)),
  Accent('gold', Color(0xFFE8B02E), Color(0xFF2A1D00)),
  Accent('rose', Color(0xFFF2677F), Colors.white),
];

Accent accentById(String id) =>
    accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

const progressGreen = Color(0xFF34D399);

ThemeData buildTheme(Accent accent, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF0E0D12) : const Color(0xFFF5F4F9);
  final base = dark ? const Color(0xFF17151D) : Colors.white;
  final surface = Color.alphaBlend(accent.color.withOpacity(dark ? 0.07 : 0.04), base);

  final scheme = ColorScheme.fromSeed(seedColor: accent.color, brightness: brightness)
      .copyWith(primary: accent.color, onPrimary: accent.onColor, surface: surface);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      indicatorColor: accent.color.withOpacity(0.18),
      labelTextStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
    ),
  );
}
