import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AccentPreset {
  final String key;
  final String bnName;
  final Color color;
  final Color deep;
  final Color glassTint;

  const AccentPreset(this.key, this.bnName, this.color, this.deep, this.glassTint);
}

// মাত্র ৫টি প্রভাবশালী প্রিমিয়াম কালার
const List<AccentPreset> kAccentPresets = [
  AccentPreset('emerald', 'সবুজ', Color(0xFF059669), Color(0xFF064E3B), Color(0xFFD1FAE5)),
  AccentPreset('indigo', 'ইন্ডিগো', Color(0xFF6366F1), Color(0xFF1E1B4B), Color(0xFFE0E7FF)),
  AccentPreset('blue', 'রয়েল ব্লু', Color(0xFF2563EB), Color(0xFF1E3A8A), Color(0xFFDBEAFE)),
  AccentPreset('purple', 'বেগুনি', Color(0xFF7C3AED), Color(0xFF3B0764), Color(0xFFF3E8FF)),
  AccentPreset('amber', 'সোনালি', Color(0xFFD97706), Color(0xFF78350F), Color(0xFFFEF3C7)),
];

AccentPreset accentPresetFor(String key) {
  for (final p in kAccentPresets) {
    if (p.key == key) return p;
  }
  return kAccentPresets.first;
}

Color accentColorFor(String key) => accentPresetFor(key).color;

// মাত্র ৩টি স্পষ্ট থিম: light | dark | glass
String normalizeThemeMode(String raw) {
  if (raw == 'dark' || raw == 'darkglass' || raw == 'indigo') return 'dark';
  if (raw == 'glass') return 'glass';
  return 'light';
}

bool isDarkThemeMode(String themeMode) => normalizeThemeMode(themeMode) == 'dark';

ThemeData buildAppTheme(String rawThemeMode, String accentKey) {
  final mode = normalizeThemeMode(rawThemeMode);
  final isDark = mode == 'dark';
  final preset = accentPresetFor(accentKey);

  final base = ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: preset.color,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: preset.color,
    ),
    scaffoldBackgroundColor: isDark
        ? const Color(0xFF060A14)
        : mode == 'glass'
            ? preset.glassTint
            : const Color(0xFFF4F6FA),
  );

  return base.copyWith(
    textTheme: GoogleFonts.hindSiliguriTextTheme(base.textTheme),
  );
}

class AppBackground extends StatelessWidget {
  final String themeMode;
  final String accentKey;
  final Widget child;

  const AppBackground({
    super.key,
    required this.themeMode,
    required this.accentKey,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final mode = normalizeThemeMode(themeMode);
    final preset = accentPresetFor(accentKey);

    if (mode == 'glass') {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              preset.glassTint,
              Colors.white,
              Color.lerp(preset.glassTint, const Color(0xFFE0F2FE), 0.5)!,
            ],
          ),
        ),
        child: child,
      );
    }

    if (mode == 'dark') {
      return Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.0),
            radius: 1.15,
            colors: [
              preset.deep.withAlpha(115),
              const Color(0xFF060A14),
            ],
          ),
        ),
        child: child,
      );
    }

    return child;
  }
}

/// হাই-স্পিড স্মুথ কার্ড (কোনো ভারী BackdropFilter নেই → ৬০-১২০ FPS স্মুথ স্ক্রল ও ট্যাপ)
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
    final mode = normalizeThemeMode(themeMode);
    final isDark = mode == 'dark';
    final isGlass = mode == 'glass';

    final BoxDecoration decoration = isGlass
        ? BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withAlpha(215),
                Colors.white.withAlpha(145),
              ],
            ),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: borderColor ?? Colors.white.withAlpha(235), width: 1.4),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(14),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          )
        : BoxDecoration(
            color: isDark ? const Color(0xFF111827) : Colors.white,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor ?? (isDark ? Colors.white.withAlpha(22) : Colors.black.withAlpha(14)),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(isDark ? 60 : 10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          );

    final inner = Container(
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (onTap == null) return inner;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(borderRadius),
        onTap: onTap,
        child: inner,
      ),
    );
  }
}

/// দ্রুত ও স্মুথ ২০০ms পেজ ট্রানজিশন
Route<T> fastSlideRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 200),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, animation, __, child) {
      final tween = Tween(begin: const Offset(0.06, 0), end: Offset.zero)
          .chain(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: animation,
        child: SlideTransition(position: animation.drive(tween), child: child),
      );
    },
  );
}

/// LTR-নিরাপদ টাকা/রিয়াল প্রদর্শন (রিয়াল চিহ্ন কখনোই ডানে যাবে না বা ব্র্যাকেট ভাঙবে না)
class MoneyDisplay extends StatelessWidget {
  final String primaryText;
  final String? bdtSubText;
  final TextStyle primaryStyle;
  final TextStyle? subStyle;
  final CrossAxisAlignment alignment;

  const MoneyDisplay({
    super.key,
    required this.primaryText,
    this.bdtSubText,
    required this.primaryStyle,
    this.subStyle,
    this.alignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        crossAxisAlignment: alignment,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment == CrossAxisAlignment.end ? Alignment.centerRight : Alignment.centerLeft,
            child: Text(primaryText, maxLines: 1, style: primaryStyle),
          ),
          if (bdtSubText != null && bdtSubText!.isNotEmpty) ...[
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignment == CrossAxisAlignment.end ? Alignment.centerRight : Alignment.centerLeft,
              child: Text(
                bdtSubText!,
                maxLines: 1,
                style: subStyle ??
                    primaryStyle.copyWith(
                      fontSize: (primaryStyle.fontSize ?? 16) * 0.62,
                      fontWeight: FontWeight.w600,
                      color: (primaryStyle.color ?? Colors.grey).withAlpha(195),
                    ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
