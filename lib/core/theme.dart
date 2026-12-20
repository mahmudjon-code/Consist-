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
  Accent('teal', Color(0xFF20C7B5), Color(0xFF06251F)),
  Accent('mint', Color(0xFF48DDB0), Color(0xFF06251F)),
  Accent('lime', Color(0xFFA3D94B), Color(0xFF1D2A08)),
  Accent('cyan', Color(0xFF42C9E8), Color(0xFF06232B)),
  Accent('gold', Color(0xFFE8B02E), Color(0xFF2A1D00)),
  Accent('orange', Color(0xFFFF914D), Color(0xFF351605)),
  Accent('rose', Color(0xFFF267A5), Colors.white),
  Accent('coral', Color(0xFFFF756B), Color(0xFF35100D)),
  Accent('malachite', Color(0xFF008F6B), Colors.white),
  Accent('carmine', Color(0xFF960018), Colors.white),
  Accent('periwinkle', Color(0xFF8E9BFF), Color(0xFF171A3A)),
  Accent('emerald', Color(0xFF046B45), Colors.white),
  Accent('indigo', Color(0xFF4B0082), Colors.white),
  Accent('saffron', Color(0xFFF4C430), Color(0xFF302300)),
  Accent('magenta', Color(0xFFD000A8), Colors.white),
  Accent('terracotta', Color(0xFFC65D3A), Colors.white),
  Accent('burgundy', Color(0xFF800020), Colors.white),
  Accent('slate', Color(0xFF52677F), Colors.white),
];

Accent accentById(String id) =>
    accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

const progressGreen = Color(0xFF34D399);

ThemeData buildTheme(Accent accent, Brightness brightness) {
  final dark = brightness == Brightness.dark;

  // Базовый фон
  final baseBackground = dark
      ? const Color(0xFF0E0D12)
      : const Color(0xFFF5F4F9);

  // Лёгкий оттенок фона от выбранного акцента
  final bg = Color.alphaBlend(
    accent.color.withOpacity(dark ? 0.055 : 0.0),
    baseBackground,
  );

  // Основные поверхности
  final base = dark
      ? const Color(0xFF17151D)
      : Colors.white;

  final surface = Color.alphaBlend(
    accent.color.withOpacity(dark ? 0.07 : 0.04),
    base,
  );

  final scheme = ColorScheme.fromSeed(
    seedColor: accent.color,
    brightness: brightness,
  ).copyWith(
    primary: accent.color,
    onPrimary: accent.onColor,
    secondary: accent.color,
    onSecondary: accent.onColor,
    surface: surface,
  );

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
      labelTextStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent.color,
      foregroundColor: accent.onColor,
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent.color,
        foregroundColor: accent.onColor,
      ),
    ),
  );
}
