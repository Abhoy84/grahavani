import 'package:flutter/material.dart';

/// Grahavani brand colours: a midnight sky with temple gold.
abstract final class AppColors {
  static const indigo = Color(0xFF3B2A6B);
  static const gold = Color(0xFFE8B754);
  static const goldLight = Color(0xFFF7DC9A);
  static const goldDeep = Color(0xFFA8741A);
  static const saffron = Color(0xFFFF9933);
  static const night = Color(0xFF070B1F);
  static const nightMid = Color(0xFF15113A);
  static const nightPurple = Color(0xFF2B1648);
  static const ivory = Color(0xFFF3EEDD);
  static const parchment = Color(0xFFFBF5E9);
}

/// Extra colours of the celestial look that the Material [ColorScheme] does
/// not cover (background gradient, stars, card glass, gold hairlines).
class Celestial {
  const Celestial._({
    required this.isDark,
    required this.background,
    required this.star,
    required this.gold,
    required this.goldSoft,
    required this.cardTop,
    required this.cardBottom,
    required this.cardBorder,
    required this.text,
    required this.muted,
    required this.glow,
  });

  final bool isDark;
  final List<Color> background;
  final Color star;
  final Color gold;
  final Color goldSoft;
  final Color cardTop;
  final Color cardBottom;
  final Color cardBorder;
  final Color text;
  final Color muted;
  final Color glow;

  static const dark = Celestial._(
    isDark: true,
    background: [AppColors.night, AppColors.nightMid, AppColors.nightPurple],
    star: Colors.white,
    gold: AppColors.gold,
    goldSoft: AppColors.goldLight,
    cardTop: Color(0xCC211C4F),
    cardBottom: Color(0xB3130F33),
    cardBorder: Color(0x55E8B754),
    text: AppColors.ivory,
    muted: Color(0xFFB4ADCD),
    glow: Color(0x66E8B754),
  );

  static const light = Celestial._(
    isDark: false,
    background: [AppColors.parchment, Color(0xFFF6EBD6), Color(0xFFEBDCC0)],
    star: AppColors.goldDeep,
    gold: AppColors.goldDeep,
    goldSoft: Color(0xFFC9963B),
    cardTop: Color(0xEEFFFFFF),
    cardBottom: Color(0xDDFFF8EA),
    cardBorder: Color(0x66C9963B),
    text: Color(0xFF2A1E3F),
    muted: Color(0xFF6B5F80),
    glow: Color(0x33C9963B),
  );

  static Celestial of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

abstract final class AppTheme {
  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.indigo,
          primary: const Color(0xFF4A2C7A),
          secondary: AppColors.goldDeep,
        ).copyWith(
          surface: AppColors.parchment,
          onSurface: Celestial.light.text,
          onSurfaceVariant: Celestial.light.muted,
          secondaryContainer: const Color(0xFFF5E2B8),
          onSecondaryContainer: const Color(0xFF4A3410),
          outline: const Color(0xFFC9A869),
          outlineVariant: const Color(0x55C9963B),
        );
    return _build(scheme, Celestial.light);
  }

  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.indigo,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.gold,
          onPrimary: AppColors.night,
          primaryContainer: const Color(0xFF3A2C10),
          onPrimaryContainer: AppColors.goldLight,
          secondary: AppColors.goldLight,
          onSecondary: AppColors.night,
          secondaryContainer: const Color(0xFF3B2F5E),
          onSecondaryContainer: AppColors.goldLight,
          tertiaryContainer: const Color(0xFF2E2552),
          onTertiaryContainer: AppColors.ivory,
          surface: const Color(0xFF110E2B),
          onSurface: AppColors.ivory,
          onSurfaceVariant: Celestial.dark.muted,
          surfaceContainerLowest: const Color(0xFF0C0A22),
          surfaceContainerLow: const Color(0xFF17133A),
          surfaceContainer: const Color(0xFF1C1842),
          surfaceContainerHigh: const Color(0xFF231E4D),
          surfaceContainerHighest: const Color(0xFF2B2558),
          outline: const Color(0xFF7D6A45),
          outlineVariant: const Color(0x44E8B754),
        );
    return _build(scheme, Celestial.dark);
  }

  /// Classical serif for headings; falls back to the platform serif.
  static const serif = 'serif';

  static ThemeData _build(ColorScheme scheme, Celestial c) {
    final base = ThemeData(useMaterial3: true, colorScheme: scheme);
    final t = base.textTheme;
    TextStyle? head(TextStyle? s, {double spacing = 0.3}) => s?.copyWith(
      fontFamily: serif,
      color: c.text,
      fontWeight: FontWeight.w600,
      letterSpacing: spacing,
    );

    final textTheme = t.copyWith(
      displaySmall: head(t.displaySmall),
      headlineLarge: head(t.headlineLarge),
      headlineMedium: head(t.headlineMedium),
      headlineSmall: head(t.headlineSmall),
      titleLarge: head(t.titleLarge),
      titleMedium: t.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: c.text,
      ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.background.first,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: c.text,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 21,
          letterSpacing: 0.6,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: c.cardTop,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.cardBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: c.cardBorder, thickness: 0.8),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.isDark ? const Color(0x661C1842) : const Color(0xCCFFFFFF),
        prefixIconColor: c.gold,
        labelStyle: TextStyle(color: c.muted),
        floatingLabelStyle: TextStyle(color: c.gold),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.gold, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          backgroundColor: c.gold,
          foregroundColor: c.isDark ? AppColors.night : Colors.white,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            fontSize: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: Colors.transparent,
        selectedColor: c.gold.withValues(alpha: 0.22),
        side: BorderSide(color: c.cardBorder),
        labelStyle: TextStyle(color: c.text, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        checkmarkColor: c.gold,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: c.cardBorder)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? c.gold.withValues(alpha: 0.22)
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.gold : c.text,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: c.gold,
        unselectedLabelColor: c.muted,
        indicatorColor: c.gold,
        dividerColor: c.cardBorder,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
        indicatorSize: TabBarIndicatorSize.label,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.isDark
            ? const Color(0xF20A0820)
            : const Color(0xF2FFF8EA),
        indicatorColor: c.gold.withValues(alpha: 0.2),
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? c.gold : c.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? c.gold : c.muted,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.gold,
        foregroundColor: c.isDark ? AppColors.night : Colors.white,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (c.isDark ? AppColors.night : Colors.white)
              : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.gold : null,
        ),
      ),
      listTileTheme: ListTileThemeData(iconColor: c.gold),
      dialogTheme: DialogThemeData(
        backgroundColor: c.isDark
            ? const Color(0xFF17133A)
            : AppColors.parchment,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: c.cardBorder),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.isDark
            ? const Color(0xFF2B2558)
            : const Color(0xFF2A1E3F),
        contentTextStyle: const TextStyle(color: AppColors.ivory),
      ),
    );
  }
}
