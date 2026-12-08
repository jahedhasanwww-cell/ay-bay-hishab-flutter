import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AccentPreset {
  final String key;
  final String bnName;
  final Color color;

  const AccentPreset(this.key, this.bnName, this.color);
}

const List<AccentPreset> kAccentPresets = [
  AccentPreset('emerald', 'সবুজ', Color(0xFF059669)),
  AccentPreset('indigo', 'ইন্ডিগো', Color(0xFF6366F1)),
  AccentPreset('blue', 'নীল', Color(0xFF2563EB)),
  AccentPreset('purple', 'বেগুনি', Color(0xFF7C3AED)),
  AccentPreset('rose', 'গোলাপি', Color(0xFFE11D48)),
  AccentPreset('amber', 'কমলা', Color(0xFFD97706)),
  AccentPreset('teal', 'টিল', Color(0xFF0D9488)),
  AccentPreset('cyan', 'সায়ান', Color(0xFF0891B2)),
  AccentPreset('slate', 'স্লেট', Color(0xFF475569)),
  AccentPreset('white', 'সাদা', Color(0xFFE2E8F0)),
];

Color accentColorFor(String key) {
  for (final p in kAccentPresets) {
    if (p.key == key) return p.color;
  }
  return kAccentPresets.first.color;
}

bool isDarkThemeMode(String themeMode) {
  return themeMode == 'dark' || themeMode == 'darkglass' || themeMode == 'indigo';
}

ThemeData buildAppTheme(String themeMode, String accentKey) {
  final isDark = isDarkThemeMode(themeMode);
  final accent = accentColorFor(accentKey);
  final effectiveAccent = (!isDark && accentKey == 'white') ? const Color(0xFF334155) : accent;

  final base = ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: effectiveAccent,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: effectiveAccent,
    ),
    scaffoldBackgroundColor: themeMode == 'indigo'
        ? const Color(0xFF020617)
        : themeMode == 'darkglass'
            ? const Color(0xFF060B1A)
            : themeMode == 'dark'
                ? const Color(0xFF0F172A)
                : themeMode == 'glass'
                    ? const Color(0xFFDCEEFB)
                    : const Color(0xFFF1F5F9),
  );

  return base.copyWith(
    textTheme: GoogleFonts.hindSiliguriTextTheme(base.textTheme),
  );
}

class AppBackground extends StatelessWidget {
  final String themeMode;
  final Color accent;
  final Widget child;

  const AppBackground({
    super.key,
    required this.themeMode,
    required this.accent,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    BoxDecoration? dec;
    if (themeMode == 'glass') {
      dec = const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBAE6FD), Color(0xFFDCFCE7), Color(0xFFF3E8FF)],
        ),
      );
    } else if (themeMode == 'darkglass') {
      dec = const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF060B18), Color(0xFF0E1A36), Color(0xFF1A1238)],
        ),
      );
    } else if (themeMode == 'indigo') {
      dec = const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.9),
          radius: 1.2,
          colors: [Color(0xFF1E1B4B), Color(0xFF020617)],
        ),
      );
    }

    if (dec == null) return child;
    return Container(decoration: dec, child: child);
  }
}

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final String themeMode;
  final Color? borderColor;

  const GlassCard({
    super.key,
    required this.child,
    required this.themeMode,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkThemeMode(themeMode);
    final isGlass = themeMode == 'glass' || themeMode == 'darkglass' || themeMode == 'indigo';

    final bgColor = themeMode == 'indigo'
        ? const Color(0xFF1E293B).withAlpha(125)
        : themeMode == 'darkglass'
            ? const Color(0xFF0F172A).withAlpha(155)
            : themeMode == 'glass'
                ? Colors.white.withAlpha(140)
                : isDark
                    ? const Color(0xFF1E293B)
                    : Colors.white;

    final bdr = borderColor ??
        (isGlass
            ? Colors.white.withAlpha(isDark ? 45 : 190)
            : (isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(14)));

    Widget box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: bdr, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 65 : 14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (isGlass) {
      box = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: box,
        ),
      );
    }

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadius),
          onTap: onTap,
          child: box,
        ),
      );
    }
    return box;
  }
}
