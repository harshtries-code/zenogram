import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:zenogram/core/settings/app_settings.dart';

class ZColors {
  ZColors._();

  static const Color accentSky = Color(0xFF2AABEE);
  static const Color accentSkyDark = Color(0xFF1A96D9);
  static const Color accentIndigo = Color(0xFF7B5CF0);
  static const Color accentEmerald = Color(0xFF34C759);
  static const Color accentAmber = Color(0xFFFF9500);
  static const Color accentRed = Color(0xFFFF3B30);
}

@immutable
class ZThemeExtension extends ThemeExtension<ZThemeExtension> {
  const ZThemeExtension({
    required this.isDark,
    required this.windowBg,
    required this.windowBgGrey,
    required this.sectionBg,
    required this.surfaceRaised,
    required this.dividerColor,
    required this.textPrimary,
    required this.textSecondary,
    required this.appBarBg,
    required this.appBarTitle,
    required this.navGlassColor,
    required this.navPillColor,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.accentTertiary,
    required this.accentWarning,
    required this.accentSuccess,
    required this.accentDanger,
    required this.bubbleIncoming,
    required this.bubbleOutgoing,
    required this.shadowColor,
  });

  final bool isDark;
  final Color windowBg;
  final Color windowBgGrey;
  final Color sectionBg;
  final Color surfaceRaised;
  final Color dividerColor;
  final Color textPrimary;
  final Color textSecondary;
  final Color appBarBg;
  final Color appBarTitle;
  final Color navGlassColor;
  final Color navPillColor;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color accentTertiary;
  final Color accentWarning;
  final Color accentSuccess;
  final Color accentDanger;
  final Color bubbleIncoming;
  final Color bubbleOutgoing;
  final Color shadowColor;

  @override
  ZThemeExtension copyWith({
    bool? isDark,
    Color? windowBg,
    Color? windowBgGrey,
    Color? sectionBg,
    Color? surfaceRaised,
    Color? dividerColor,
    Color? textPrimary,
    Color? textSecondary,
    Color? appBarBg,
    Color? appBarTitle,
    Color? navGlassColor,
    Color? navPillColor,
    Color? accentPrimary,
    Color? accentSecondary,
    Color? accentTertiary,
    Color? accentWarning,
    Color? accentSuccess,
    Color? accentDanger,
    Color? bubbleIncoming,
    Color? bubbleOutgoing,
    Color? shadowColor,
  }) {
    return ZThemeExtension(
      isDark: isDark ?? this.isDark,
      windowBg: windowBg ?? this.windowBg,
      windowBgGrey: windowBgGrey ?? this.windowBgGrey,
      sectionBg: sectionBg ?? this.sectionBg,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      dividerColor: dividerColor ?? this.dividerColor,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      appBarBg: appBarBg ?? this.appBarBg,
      appBarTitle: appBarTitle ?? this.appBarTitle,
      navGlassColor: navGlassColor ?? this.navGlassColor,
      navPillColor: navPillColor ?? this.navPillColor,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentSecondary: accentSecondary ?? this.accentSecondary,
      accentTertiary: accentTertiary ?? this.accentTertiary,
      accentWarning: accentWarning ?? this.accentWarning,
      accentSuccess: accentSuccess ?? this.accentSuccess,
      accentDanger: accentDanger ?? this.accentDanger,
      bubbleIncoming: bubbleIncoming ?? this.bubbleIncoming,
      bubbleOutgoing: bubbleOutgoing ?? this.bubbleOutgoing,
      shadowColor: shadowColor ?? this.shadowColor,
    );
  }

  @override
  ZThemeExtension lerp(ThemeExtension<ZThemeExtension>? other, double t) {
    if (other is! ZThemeExtension) {
      return this;
    }

    return ZThemeExtension(
      isDark: t < 0.5 ? isDark : other.isDark,
      windowBg: Color.lerp(windowBg, other.windowBg, t)!,
      windowBgGrey: Color.lerp(windowBgGrey, other.windowBgGrey, t)!,
      sectionBg: Color.lerp(sectionBg, other.sectionBg, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      appBarBg: Color.lerp(appBarBg, other.appBarBg, t)!,
      appBarTitle: Color.lerp(appBarTitle, other.appBarTitle, t)!,
      navGlassColor: Color.lerp(navGlassColor, other.navGlassColor, t)!,
      navPillColor: Color.lerp(navPillColor, other.navPillColor, t)!,
      accentPrimary: Color.lerp(accentPrimary, other.accentPrimary, t)!,
      accentSecondary: Color.lerp(accentSecondary, other.accentSecondary, t)!,
      accentTertiary: Color.lerp(accentTertiary, other.accentTertiary, t)!,
      accentWarning: Color.lerp(accentWarning, other.accentWarning, t)!,
      accentSuccess: Color.lerp(accentSuccess, other.accentSuccess, t)!,
      accentDanger: Color.lerp(accentDanger, other.accentDanger, t)!,
      bubbleIncoming: Color.lerp(bubbleIncoming, other.bubbleIncoming, t)!,
      bubbleOutgoing: Color.lerp(bubbleOutgoing, other.bubbleOutgoing, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
    );
  }
}

class ZenogramAppTheme {
  ZenogramAppTheme._();

  static ThemeData themeData({
    required ZenogramThemePreset preset,
    required Brightness brightness,
  }) {
    final ext = _palette(preset: preset, brightness: brightness);
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: ext.accentPrimary,
        onPrimary: Colors.white,
        secondary: ext.accentSecondary,
        onSecondary: Colors.white,
        error: ext.accentDanger,
        onError: Colors.white,
        surface: ext.windowBg,
        onSurface: ext.textPrimary,
      ),
      scaffoldBackgroundColor: ext.windowBgGrey,
      dividerColor: ext.dividerColor,
      appBarTheme: AppBarTheme(
        backgroundColor: ext.appBarBg,
        foregroundColor: ext.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ext.sectionBg.withValues(alpha: 0.88),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
    );

    final textTheme = GoogleFonts.interTextTheme(
      base.textTheme,
    ).apply(bodyColor: ext.textPrimary, displayColor: ext.textPrimary);

    return base.copyWith(
      textTheme: textTheme,
      splashFactory: InkRipple.splashFactory,
      cardColor: ext.sectionBg,
      extensions: [ext],
    );
  }

  static ZThemeExtension _palette({
    required ZenogramThemePreset preset,
    required Brightness brightness,
  }) {
    final isDark = brightness == Brightness.dark;

    switch (preset) {
      case ZenogramThemePreset.telegramSky:
        return ZThemeExtension(
          isDark: isDark,
          windowBg: isDark ? const Color(0xFF111C28) : Colors.white,
          windowBgGrey: isDark
              ? const Color(0xFF0F1923)
              : const Color(0xFFF0F2F4),
          sectionBg: isDark ? const Color(0xFF1B2836) : Colors.white,
          surfaceRaised: isDark
              ? const Color(0xFF223244)
              : const Color(0xFFF8FBFF),
          dividerColor: isDark
              ? const Color(0xFF26384A)
              : const Color(0xFFDEE4EA),
          textPrimary: isDark ? Colors.white : const Color(0xFF1A1A1A),
          textSecondary: isDark
              ? const Color(0xFF88A0B8)
              : const Color(0xFF8593A2),
          appBarBg: isDark ? const Color(0xFF0F1923) : const Color(0xFFF0F2F4),
          appBarTitle: isDark ? Colors.white : const Color(0xFF2AABEE),
          navGlassColor: isDark
              ? const Color(0x30111C28)
              : const Color(0xCCFFFFFF),
          navPillColor: isDark
              ? const Color(0x552AABEE)
              : const Color(0x302AABEE),
          accentPrimary: const Color(0xFF2AABEE),
          accentSecondary: const Color(0xFF5A7CFF),
          accentTertiary: const Color(0xFF7BD0FF),
          accentWarning: const Color(0xFFFF9500),
          accentSuccess: const Color(0xFF34C759),
          accentDanger: const Color(0xFFFF3B30),
          bubbleIncoming: isDark ? const Color(0xFF1B2836) : Colors.white,
          bubbleOutgoing: const Color(0xFF2AABEE),
          shadowColor: isDark ? Colors.black : const Color(0x1F203040),
        );
      case ZenogramThemePreset.ivoryNoir:
        return ZThemeExtension(
          isDark: isDark,
          windowBg: isDark ? const Color(0xFF101010) : const Color(0xFFFFFBF5),
          windowBgGrey: isDark
              ? const Color(0xFF080808)
              : const Color(0xFFF4EFE7),
          sectionBg: isDark ? const Color(0xFF171717) : const Color(0xFFFFFDFA),
          surfaceRaised: isDark
              ? const Color(0xFF202020)
              : const Color(0xFFF8F2E8),
          dividerColor: isDark
              ? const Color(0xFF292929)
              : const Color(0xFFE3DCCF),
          textPrimary: isDark
              ? const Color(0xFFF5EFE3)
              : const Color(0xFF141414),
          textSecondary: isDark
              ? const Color(0xFF9B9387)
              : const Color(0xFF7E776E),
          appBarBg: isDark ? const Color(0xFF080808) : const Color(0xFFF4EFE7),
          appBarTitle: isDark
              ? const Color(0xFFF5EFE3)
              : const Color(0xFF141414),
          navGlassColor: isDark
              ? const Color(0x30171717)
              : const Color(0xD9FFFDF8),
          navPillColor: isDark
              ? const Color(0x30F5EFE3)
              : const Color(0x14141414),
          accentPrimary: isDark
              ? const Color(0xFFF0E8D8)
              : const Color(0xFF1E1E1E),
          accentSecondary: const Color(0xFF8E8578),
          accentTertiary: const Color(0xFFC4B8A5),
          accentWarning: const Color(0xFFCC8A3B),
          accentSuccess: const Color(0xFF87936B),
          accentDanger: const Color(0xFFC35B54),
          bubbleIncoming: isDark
              ? const Color(0xFF171717)
              : const Color(0xFFFFFDFA),
          bubbleOutgoing: isDark
              ? const Color(0xFF242424)
              : const Color(0xFF1E1E1E),
          shadowColor: isDark ? Colors.black : const Color(0x14231E17),
        );
      case ZenogramThemePreset.washiVermilion:
        return ZThemeExtension(
          isDark: isDark,
          windowBg: isDark ? const Color(0xFF251913) : const Color(0xFFFFFAF0),
          windowBgGrey: isDark
              ? const Color(0xFF1F140F)
              : const Color(0xFFF7F0E3),
          sectionBg: isDark ? const Color(0xFF34221A) : const Color(0xFFFFFCF6),
          surfaceRaised: isDark
              ? const Color(0xFF402A21)
              : const Color(0xFFF9F2E7),
          dividerColor: isDark
              ? const Color(0xFF53382C)
              : const Color(0xFFE6D8C2),
          textPrimary: isDark
              ? const Color(0xFFF9ECDA)
              : const Color(0xFF2D2018),
          textSecondary: isDark
              ? const Color(0xFFB49F87)
              : const Color(0xFF8C7863),
          appBarBg: isDark ? const Color(0xFF1F140F) : const Color(0xFFF7F0E3),
          appBarTitle: isDark
              ? const Color(0xFFF9ECDA)
              : const Color(0xFFC4462C),
          navGlassColor: isDark
              ? const Color(0x30251913)
              : const Color(0xD9FFF9EF),
          navPillColor: isDark
              ? const Color(0x55D24F33)
              : const Color(0x30D24F33),
          accentPrimary: const Color(0xFFD24F33),
          accentSecondary: const Color(0xFF2E79B2),
          accentTertiary: const Color(0xFFE0B55A),
          accentWarning: const Color(0xFFE08E35),
          accentSuccess: const Color(0xFF7AA26A),
          accentDanger: const Color(0xFFDB5A4C),
          bubbleIncoming: isDark
              ? const Color(0xFF34221A)
              : const Color(0xFFFFFCF6),
          bubbleOutgoing: const Color(0xFFD24F33),
          shadowColor: isDark ? Colors.black : const Color(0x142D2018),
        );
    }
  }
}
