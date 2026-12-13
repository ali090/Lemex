import 'package:flutter/material.dart';

class Accent {
  final String id;
  final String ar;
  final String en;
  final Color color;
  const Accent(this.id, this.ar, this.en, this.color);
}

const accents = <Accent>[
  Accent('violet', 'بنفسجي', 'Violet', Color(0xFF9D6BFF)),
  Accent('orchid', 'أوركيد', 'Orchid', Color(0xFFC77DFF)),
  Accent('magenta', 'وردي', 'Magenta', Color(0xFFE05CC4)),
  Accent('crimson', 'قرمزي', 'Crimson', Color(0xFFEF4F63)),
  Accent('amber', 'عنبري', 'Amber', Color(0xFFF5A524)),
  Accent('teal', 'فيروزي', 'Teal', Color(0xFF2DD4BF)),
  Accent('indigo', 'نيلي', 'Indigo', Color(0xFF6C7BFF)),
];

Accent accentById(String id) =>
    accents.firstWhere((a) => a.id == id, orElse: () => accents.first);

/// Surface tones used by cards and fields so every screen looks consistent.
class Tones {
  final Color bg;
  final Color card;
  final Color field;
  final Color line;
  const Tones(this.bg, this.card, this.field, this.line);
}

Tones tonesOf(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final bg = Theme.of(context).scaffoldBackgroundColor;
  if (!dark) {
    return const Tones(Color(0xFFF7F5FB), Color(0xFFFFFFFF), Color(0xFFEDE9F6),
        Color(0xFFDDD6EC));
  }
  final oled = bg.toARGB32() == 0xFF000000;
  return oled
      ? const Tones(Color(0xFF000000), Color(0xFF0F0F14), Color(0xFF17171E),
          Color(0xFF24242E))
      : const Tones(Color(0xFF0E0E12), Color(0xFF16161C), Color(0xFF1E1E26),
          Color(0xFF2A2A34));
}

ThemeData buildTheme({
  required Color accent,
  required bool oled,
  required bool light,
}) {
  final brightness = light ? Brightness.light : Brightness.dark;
  final base = ColorScheme.fromSeed(seedColor: accent, brightness: brightness);
  final bg = light
      ? const Color(0xFFF7F5FB)
      : (oled ? const Color(0xFF000000) : const Color(0xFF0E0E12));
  final scheme = base.copyWith(
    primary: accent,
    onPrimary: ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : Colors.black,
    surface: bg,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withAlpha(48),
    ),
  );
}
