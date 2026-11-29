import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Semantic and surface tokens derived from styling.md.
@immutable
class TaskspacePalette extends ThemeExtension<TaskspacePalette> {
  const TaskspacePalette({
    required this.background,
    required this.surface,
    required this.subtleSurface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentForeground,
    required this.positive,
    required this.negative,
    required this.info,
    required this.warning,
    required this.resolved,
    required this.isDark,
  });

  final Color background;
  final Color surface;
  final Color subtleSurface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentForeground;
  final Color positive;
  final Color negative;
  final Color info;
  final Color warning;
  final Color resolved;
  final bool isDark;

  /// Subtle tinted fill for badges, chips, and icon wells (12% light / 22% dark).
  Color tint(Color color) => color.withValues(alpha: isDark ? 0.22 : 0.12);

  @override
  TaskspacePalette copyWith({
    Color? background,
    Color? surface,
    Color? subtleSurface,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? accent,
    Color? accentForeground,
    Color? positive,
    Color? negative,
    Color? info,
    Color? warning,
    Color? resolved,
    bool? isDark,
  }) => TaskspacePalette(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    subtleSurface: subtleSurface ?? this.subtleSurface,
    border: border ?? this.border,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    accent: accent ?? this.accent,
    accentForeground: accentForeground ?? this.accentForeground,
    positive: positive ?? this.positive,
    negative: negative ?? this.negative,
    info: info ?? this.info,
    warning: warning ?? this.warning,
    resolved: resolved ?? this.resolved,
    isDark: isDark ?? this.isDark,
  );

  @override
  TaskspacePalette lerp(ThemeExtension<TaskspacePalette>? other, double t) {
    if (other is! TaskspacePalette) return this;
    return TaskspacePalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      subtleSurface: Color.lerp(subtleSurface, other.subtleSurface, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentForeground: Color.lerp(
        accentForeground,
        other.accentForeground,
        t,
      )!,
      positive: Color.lerp(positive, other.positive, t)!,
      negative: Color.lerp(negative, other.negative, t)!,
      info: Color.lerp(info, other.info, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      resolved: Color.lerp(resolved, other.resolved, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension TaskspaceThemeContext on BuildContext {
  TaskspacePalette get palette =>
      Theme.of(this).extension<TaskspacePalette>() ??
      TaskspaceTheme.paletteFor(Theme.of(this).brightness);
}

class AppearanceState {
  const AppearanceState({
    this.themeMode = ThemeMode.system,
    this.customAccent,
  });

  final ThemeMode themeMode;
  final Color? customAccent;

  AppearanceState copyWith({
    ThemeMode? themeMode,
    Color? customAccent,
    bool clearAccent = false,
  }) => AppearanceState(
    themeMode: themeMode ?? this.themeMode,
    customAccent: clearAccent ? null : (customAccent ?? this.customAccent),
  );
}

class AppearanceNotifier extends Notifier<AppearanceState> {
  static const _themeModeKey = 'tasko_theme_mode';
  static const _accentKey = 'tasko_accent_color';

  @override
  AppearanceState build() {
    _restore();
    return const AppearanceState();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final modeStr = prefs.getString(_themeModeKey);
    final accentInt = prefs.getInt(_accentKey);
    final mode = switch (modeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    state = AppearanceState(
      themeMode: mode,
      customAccent: accentInt == null ? null : Color(accentInt),
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode.name);
  }

  Future<void> setAccent(Color? color) async {
    state = color == null
        ? state.copyWith(clearAccent: true)
        : state.copyWith(customAccent: color);
    final prefs = await SharedPreferences.getInstance();
    if (color == null) {
      await prefs.remove(_accentKey);
    } else {
      await prefs.setInt(_accentKey, color.toARGB32());
    }
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceNotifier, AppearanceState>(
      AppearanceNotifier.new,
    );

abstract final class TaskspaceTheme {
  static const double cardRadius = 18;
  static const double controlRadius = 14;
  static const double chipRadius = 12;
  static const double dialogRadius = 22;
  static const double sheetRadius = 24;

  static const lightAccent = Color(0xFF2F6FED);
  static const darkAccent = Color(0xFF5B8DEF);

  static const List<Color> categoryColors = [
    Color(0xFF3B82F6), // blue
    Color(0xFF10B981), // emerald
    Color(0xFFF59E0B), // amber
    Color(0xFFEC4899), // rose
    Color(0xFF8B5CF6), // violet
    Color(0xFF06B6D4), // cyan
    Color(0xFFEF4444), // coral
    Color(0xFF64748B), // slate
  ];

  static const List<Color> accentPresets = [
    Color(0xFF2F6FED), // Cobalt (default)
    Color(0xFF10B981), // Emerald
    Color(0xFF8B5CF6), // Violet
    Color(0xFFEC4899), // Rose
    Color(0xFFF59E0B), // Amber
    Color(0xFF06B6D4), // Cyan
    Color(0xFF0D9488), // Teal
    Color(0xFFEF4444), // Coral
  ];

  static Color contrastForeground(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? Colors.white
      : const Color(0xFF141820);

  static TaskspacePalette paletteFor(
    Brightness brightness, {
    Color? customAccent,
  }) {
    final isDark = brightness == Brightness.dark;
    final accent = customAccent ?? (isDark ? darkAccent : lightAccent);
    return TaskspacePalette(
      background: isDark ? const Color(0xFF0F1115) : const Color(0xFFF6F7F9),
      surface: isDark ? const Color(0xFF181B22) : const Color(0xFFFFFFFF),
      subtleSurface: isDark ? const Color(0xFF222631) : const Color(0xFFEDF0F5),
      border: isDark ? const Color(0xFF272B36) : const Color(0xFFE6E9F0),
      textPrimary: isDark ? const Color(0xFFF3F5F8) : const Color(0xFF141820),
      textSecondary: isDark ? const Color(0xFF8E96A4) : const Color(0xFF68707E),
      accent: accent,
      accentForeground: contrastForeground(accent),
      positive: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
      negative: isDark ? const Color(0xFFF87171) : const Color(0xFFE04556),
      info: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2F6FED),
      warning: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      resolved: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
      isDark: isDark,
    );
  }

  static ThemeData light({Color? customAccent}) =>
      _build(Brightness.light, customAccent: customAccent);

  static ThemeData dark({Color? customAccent}) =>
      _build(Brightness.dark, customAccent: customAccent);

  static ThemeData _build(Brightness brightness, {Color? customAccent}) {
    final p = paletteFor(brightness, customAccent: customAccent);
    final isDark = p.isDark;

    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.accentForeground,
      primaryContainer: p.tint(p.accent),
      onPrimaryContainer: p.accent,
      secondary: p.accent,
      onSecondary: p.accentForeground,
      secondaryContainer: p.subtleSurface,
      onSecondaryContainer: p.textPrimary,
      tertiary: p.resolved,
      onTertiary: contrastForeground(p.resolved),
      error: p.negative,
      onError: Colors.white,
      errorContainer: p.tint(p.negative),
      onErrorContainer: p.negative,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.subtleSurface.withValues(alpha: isDark ? 0.72 : 0.65),
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.subtleSurface,
      surfaceContainerHighest: p.subtleSurface,
      outline: p.border,
      outlineVariant: p.border,
      shadow: Colors.transparent,
      scrim: Colors.black54,
      inverseSurface: isDark ? const Color(0xFFF3F5F8) : const Color(0xFF181B22),
      onInverseSurface: isDark ? const Color(0xFF141820) : Colors.white,
      inversePrimary: p.accent,
    );

    const fontFallbacks = ['Helvetica Neue', 'Helvetica', 'Arial', 'sans-serif'];

    final textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 40,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
        height: 1.1,
        color: p.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.18,
        color: p.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: p.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: p.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: p.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: p.textSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: fontFallbacks,
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: p.textSecondary,
      ),
    );

    final subtleInputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(controlRadius),
      borderSide: BorderSide.none,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Inter',
      fontFamilyFallback: fontFallbacks,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      dividerColor: p.border,
      splashFactory: NoSplash.splashFactory,
      highlightColor: p.accent.withValues(alpha: isDark ? 0.08 : 0.05),
      hoverColor: p.textPrimary.withValues(alpha: isDark ? 0.05 : 0.03),
      textTheme: textTheme,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: fontFallbacks,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: p.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(dialogRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(sheetRadius)),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
            left: Radius.circular(sheetRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.subtleSurface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        labelStyle: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        border: subtleInputBorder,
        enabledBorder: subtleInputBorder,
        disabledBorder: subtleInputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.negative, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.negative, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.accentForeground,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          backgroundColor: Colors.transparent,
          elevation: 0,
          minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          side: BorderSide(color: p.border, width: 1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.accent,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return p.tint(p.accent);
            return p.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return p.accent;
            return p.textSecondary;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: p.border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.subtleSurface,
        selectedColor: p.tint(p.accent),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(chipRadius),
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: p.textPrimary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: p.accent,
        ),
        checkmarkColor: p.accent,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(p.accentForeground),
        side: BorderSide(color: p.textSecondary, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        splashRadius: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accentForeground;
          return p.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.subtleSurface;
        }),
        trackOutlineColor: WidgetStatePropertyAll(p.border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: p.tint(p.accent),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: p.accent, size: 21);
          }
          return IconThemeData(color: p.textSecondary, size: 21);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.accent
                : p.textSecondary,
          );
        }),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF181B22),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
