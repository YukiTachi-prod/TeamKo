import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Muted, accessible semantic color bundle (foreground text, subtle fill, 1px border).
@immutable
class SemanticTone {
  const SemanticTone({
    required this.foreground,
    required this.background,
    required this.border,
  });

  final Color foreground;
  final Color background;
  final Color border;

  static SemanticTone lerp(SemanticTone a, SemanticTone b, double t) =>
      SemanticTone(
        foreground: Color.lerp(a.foreground, b.foreground, t)!,
        background: Color.lerp(a.background, b.background, t)!,
        border: Color.lerp(a.border, b.border, t)!,
      );
}

/// Curated authoritative brand accent options from theme.md.
@immutable
class AccentPreset {
  const AccentPreset({
    required this.name,
    required this.lightColor,
    required this.darkColor,
    this.isDefault = false,
  });

  final String name;
  final Color lightColor;
  final Color darkColor;
  final bool isDefault;
}

/// Semantic and surface tokens derived from theme.md (High-Craft Neutrality).
@immutable
class TaskspacePalette extends ThemeExtension<TaskspacePalette> {
  const TaskspacePalette({
    required this.background,
    required this.surface,
    required this.subtleSurface,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentHover,
    required this.accentForeground,
    required this.positive,
    required this.negative,
    required this.info,
    required this.warning,
    required this.resolved,
    required this.successTone,
    required this.warningTone,
    required this.errorTone,
    required this.infoTone,
    required this.neutralTone,
    required this.isDark,
  });

  final Color background;
  final Color surface;
  final Color subtleSurface;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color accentHover;
  final Color accentForeground;
  final Color positive;
  final Color negative;
  final Color info;
  final Color warning;
  final Color resolved;
  final SemanticTone successTone;
  final SemanticTone warningTone;
  final SemanticTone errorTone;
  final SemanticTone infoTone;
  final SemanticTone neutralTone;
  final bool isDark;

  /// Subtle tinted fill for compact highlights (8% light / 16% dark).
  Color tint(Color color) => color.withValues(alpha: isDark ? 0.16 : 0.08);

  /// Derives a crisp muted SemanticTone for an arbitrary accent/tag color.
  SemanticTone toneFor(Color color) {
    if (color == positive || color == successTone.foreground) {
      return successTone;
    }
    if (color == warning || color == warningTone.foreground) {
      return warningTone;
    }
    if (color == negative || color == errorTone.foreground) {
      return errorTone;
    }
    if (color == info || color == infoTone.foreground) {
      return infoTone;
    }
    return SemanticTone(
      foreground: color,
      background: color.withValues(alpha: isDark ? 0.14 : 0.08),
      border: color.withValues(alpha: isDark ? 0.30 : 0.24),
    );
  }

  @override
  TaskspacePalette copyWith({
    Color? background,
    Color? surface,
    Color? subtleSurface,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? accentHover,
    Color? accentForeground,
    Color? positive,
    Color? negative,
    Color? info,
    Color? warning,
    Color? resolved,
    SemanticTone? successTone,
    SemanticTone? warningTone,
    SemanticTone? errorTone,
    SemanticTone? infoTone,
    SemanticTone? neutralTone,
    bool? isDark,
  }) => TaskspacePalette(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    subtleSurface: subtleSurface ?? this.subtleSurface,
    border: border ?? this.border,
    borderStrong: borderStrong ?? this.borderStrong,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    accent: accent ?? this.accent,
    accentHover: accentHover ?? this.accentHover,
    accentForeground: accentForeground ?? this.accentForeground,
    positive: positive ?? this.positive,
    negative: negative ?? this.negative,
    info: info ?? this.info,
    warning: warning ?? this.warning,
    resolved: resolved ?? this.resolved,
    successTone: successTone ?? this.successTone,
    warningTone: warningTone ?? this.warningTone,
    errorTone: errorTone ?? this.errorTone,
    infoTone: infoTone ?? this.infoTone,
    neutralTone: neutralTone ?? this.neutralTone,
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
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentHover: Color.lerp(accentHover, other.accentHover, t)!,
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
      successTone: SemanticTone.lerp(successTone, other.successTone, t),
      warningTone: SemanticTone.lerp(warningTone, other.warningTone, t),
      errorTone: SemanticTone.lerp(errorTone, other.errorTone, t),
      infoTone: SemanticTone.lerp(infoTone, other.infoTone, t),
      neutralTone: SemanticTone.lerp(neutralTone, other.neutralTone, t),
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
  // Disciplined geometry from theme.md (sharper = more serious).
  static const double badgeRadius = 4;
  static const double controlRadius = 6;
  static const double chipRadius = 4;
  static const double cardRadius = 8;
  static const double dialogRadius = 10;
  static const double sheetRadius = 10;

  static const double maxContainerWidth = 1280;

  // Option A (Classic Trust — default): Obsidian Black / Zinc-50 in dark.
  static const lightAccent = Color(0xFF18181B);
  static const darkAccent = Color(0xFFFAFAFA);

  // Authoritative brand accents from theme.md Section 2.
  static const List<AccentPreset> accentOptions = [
    AccentPreset(
      name: 'Obsidian',
      lightColor: Color(0xFF18181B),
      darkColor: Color(0xFFFAFAFA),
      isDefault: true,
    ),
    AccentPreset(
      name: 'Institutional Blue',
      lightColor: Color(0xFF0F4C81),
      darkColor: Color(0xFF3B82F6),
    ),
    AccentPreset(
      name: 'Editorial Emerald',
      lightColor: Color(0xFF065F46),
      darkColor: Color(0xFF10B981),
    ),
  ];

  static List<Color> get accentPresets =>
      accentOptions.map((o) => o.lightColor).toList(growable: false);

  // Restrained, editorial category tones for tags (avoiding neon/cliché hues).
  static const List<Color> categoryColors = [
    Color(0xFF0F4C81), // institutional blue
    Color(0xFF065F46), // editorial emerald
    Color(0xFFB45309), // muted amber
    Color(0xFF9F1239), // deep rose
    Color(0xFF475569), // slate
    Color(0xFF0F766E), // deep teal
    Color(0xFFB91C1C), // muted crimson
    Color(0xFF52525B), // zinc
  ];

  static const List<String> sansFallbacks = [
    'Plus Jakarta Sans',
    'Geist Sans',
    'Helvetica Neue',
    'Helvetica',
    'Arial',
    'sans-serif',
  ];

  static const List<String> monoFallbacks = [
    'Geist Mono',
    'ui-monospace',
    'SFMono-Regular',
    'Menlo',
    'Consolas',
    'monospace',
  ];

  static TextStyle eyebrowStyle(BuildContext context, {Color? color}) {
    final p = context.palette;
    return TextStyle(
      fontFamily: 'JetBrains Mono',
      fontFamilyFallback: monoFallbacks,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.72,
      height: 1.2,
      color: color ?? p.textMuted,
    );
  }

  static TextStyle monoStyle(
    BuildContext context, {
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
  }) {
    final p = context.palette;
    return TextStyle(
      fontFamily: 'JetBrains Mono',
      fontFamilyFallback: monoFallbacks,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? p.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static Color contrastForeground(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF09090B);

  static Color _resolveAccent(Brightness brightness, Color? customAccent) {
    final isDark = brightness == Brightness.dark;
    if (customAccent == null) return isDark ? darkAccent : lightAccent;
    for (final option in accentOptions) {
      if (option.lightColor.toARGB32() == customAccent.toARGB32()) {
        return isDark ? option.darkColor : option.lightColor;
      }
    }
    return customAccent;
  }

  static Color _hoverFor(Color accent, bool isDark) {
    if (accent.toARGB32() == const Color(0xFF18181B).toARGB32()) {
      return const Color(0xFF27272A);
    }
    if (accent.toARGB32() == const Color(0xFF0F4C81).toARGB32()) {
      return const Color(0xFF0A355C);
    }
    if (accent.toARGB32() == const Color(0xFF065F46).toARGB32()) {
      return const Color(0xFF044432);
    }
    if (accent.toARGB32() == const Color(0xFFFAFAFA).toARGB32()) {
      return const Color(0xFFE4E4E7);
    }
    return Color.lerp(accent, isDark ? Colors.white : Colors.black, 0.14)!;
  }

  static TaskspacePalette paletteFor(
    Brightness brightness, {
    Color? customAccent,
  }) {
    final isDark = brightness == Brightness.dark;
    final accent = _resolveAccent(brightness, customAccent);
    final accentHover = _hoverFor(accent, isDark);

    final successTone = isDark
        ? const SemanticTone(
            foreground: Color(0xFF4ADE80),
            background: Color(0xFF052E16),
            border: Color(0xFF14532D),
          )
        : const SemanticTone(
            foreground: Color(0xFF15803D),
            background: Color(0xFFF0FDF4),
            border: Color(0xFFBBF7D0),
          );

    final warningTone = isDark
        ? const SemanticTone(
            foreground: Color(0xFFFBBF24),
            background: Color(0xFF451A03),
            border: Color(0xFF78350F),
          )
        : const SemanticTone(
            foreground: Color(0xFFB45309),
            background: Color(0xFFFFFBEB),
            border: Color(0xFFFDE68A),
          );

    final errorTone = isDark
        ? const SemanticTone(
            foreground: Color(0xFFF87171),
            background: Color(0xFF450A0A),
            border: Color(0xFF7F1D1D),
          )
        : const SemanticTone(
            foreground: Color(0xFFB91C1C),
            background: Color(0xFFFEF2F2),
            border: Color(0xFFFECACA),
          );

    final infoTone = isDark
        ? const SemanticTone(
            foreground: Color(0xFF60A5FA),
            background: Color(0xFF172554),
            border: Color(0xFF1E3A8A),
          )
        : const SemanticTone(
            foreground: Color(0xFF0F4C81),
            background: Color(0xFFEFF6FF),
            border: Color(0xFFBFDBFE),
          );

    final neutralTone = isDark
        ? const SemanticTone(
            foreground: Color(0xFFA1A1AA),
            background: Color(0xFF18181B),
            border: Color(0xFF27272A),
          )
        : const SemanticTone(
            foreground: Color(0xFF52525B),
            background: Color(0xFFF4F4F5),
            border: Color(0xFFE4E4E7),
          );

    return TaskspacePalette(
      background: isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA),
      surface: isDark ? const Color(0xFF121215) : const Color(0xFFFFFFFF),
      subtleSurface: isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5),
      border: isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
      borderStrong: isDark ? const Color(0xFF3F3F46) : const Color(0xFFD4D4D8),
      textPrimary: isDark ? const Color(0xFFFAFAFA) : const Color(0xFF09090B),
      textSecondary: isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B),
      textMuted: const Color(0xFF71717A),
      accent: accent,
      accentHover: accentHover,
      accentForeground: contrastForeground(accent),
      positive: successTone.foreground,
      negative: errorTone.foreground,
      info: infoTone.foreground,
      warning: warningTone.foreground,
      resolved: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E),
      successTone: successTone,
      warningTone: warningTone,
      errorTone: errorTone,
      infoTone: infoTone,
      neutralTone: neutralTone,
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
      primaryContainer: p.subtleSurface,
      onPrimaryContainer: p.textPrimary,
      secondary: p.textSecondary,
      onSecondary: p.surface,
      secondaryContainer: p.subtleSurface,
      onSecondaryContainer: p.textPrimary,
      tertiary: p.resolved,
      onTertiary: contrastForeground(p.resolved),
      error: p.negative,
      onError: Colors.white,
      errorContainer: p.errorTone.background,
      onErrorContainer: p.errorTone.foreground,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.subtleSurface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.subtleSurface,
      surfaceContainerHighest: p.subtleSurface,
      outline: p.borderStrong,
      outlineVariant: p.border,
      shadow: Colors.transparent,
      scrim: Colors.black54,
      inverseSurface: isDark
          ? const Color(0xFFFAFAFA)
          : const Color(0xFF18181B),
      onInverseSurface: isDark
          ? const Color(0xFF09090B)
          : const Color(0xFFFAFAFA),
      inversePrimary: p.accent,
    );

    final textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 40,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.2,
        height: 1.1,
        color: p.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.56,
        height: 1.2,
        color: p.textPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.18,
        height: 1.35,
        color: p.textPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        height: 1.35,
        color: p.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: p.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.6,
        color: p.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
        color: p.textPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: p.textSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
        color: p.textPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: p.textSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: 'Inter',
        fontFamilyFallback: sansFallbacks,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: p.textMuted,
      ),
    );

    final restingInputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(controlRadius),
      borderSide: BorderSide(color: p.borderStrong, width: 1),
    );

    final disabledInputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(controlRadius),
      borderSide: BorderSide(color: p.border, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Inter',
      fontFamilyFallback: sansFallbacks,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      dividerColor: p.border,
      splashFactory: NoSplash.splashFactory,
      highlightColor: p.textPrimary.withValues(alpha: isDark ? 0.06 : 0.04),
      hoverColor: p.subtleSurface,
      textTheme: textTheme,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.background.withValues(alpha: 0.88),
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: sansFallbacks,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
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
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: p.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(sheetRadius),
          ),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.horizontal(
            right: Radius.circular(sheetRadius),
          ),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 40),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.textMuted),
        labelStyle: textTheme.bodySmall?.copyWith(color: p.textSecondary),
        floatingLabelStyle: textTheme.labelMedium?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        helperStyle: textTheme.labelSmall?.copyWith(color: p.textMuted),
        errorStyle: textTheme.labelSmall?.copyWith(color: p.negative),
        border: restingInputBorder,
        enabledBorder: restingInputBorder,
        disabledBorder: disabledInputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.textPrimary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.negative, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: BorderSide(color: p.negative, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return p.accent.withValues(alpha: 0.45);
            }
            if (states.contains(WidgetState.hovered)) {
              return p.accentHover;
            }
            return p.accent;
          }),
          foregroundColor: WidgetStatePropertyAll(p.accentForeground),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BorderSide(color: p.accent.withValues(alpha: 0.45));
            }
            return BorderSide(color: p.accent, width: 1);
          }),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          animationDuration: const Duration(milliseconds: 150),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return p.subtleSurface;
            }
            return p.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return p.textMuted;
            }
            return p.textPrimary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered)) {
              return BorderSide(color: p.borderStrong, width: 1);
            }
            return BorderSide(color: p.border, width: 1);
          }),
          elevation: const WidgetStatePropertyAll(0),
          minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          animationDuration: const Duration(milliseconds: 150),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return p.subtleSurface;
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return p.textMuted;
            }
            if (states.contains(WidgetState.hovered)) {
              return p.textPrimary;
            }
            return p.textSecondary;
          }),
          minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
          ),
          animationDuration: const Duration(milliseconds: 150),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.textSecondary,
          hoverColor: p.subtleSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return p.accent;
            if (states.contains(WidgetState.hovered)) return p.subtleSurface;
            return p.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return p.accentForeground;
            }
            if (states.contains(WidgetState.disabled)) return p.textMuted;
            return p.textSecondary;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: p.border, width: 1)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(controlRadius),
            ),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
          elevation: const WidgetStatePropertyAll(0),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.subtleSurface,
        side: BorderSide(color: p.border, width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(chipRadius),
        ),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: p.textSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        checkmarkColor: p.textPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return Colors.transparent;
        }),
        checkColor: WidgetStatePropertyAll(p.accentForeground),
        side: BorderSide(color: p.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        splashRadius: 0,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accentForeground;
          return p.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return p.accent;
          return p.subtleSurface;
        }),
        trackOutlineColor: WidgetStatePropertyAll(p.borderStrong),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: p.subtleSurface,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: p.textPrimary, size: 20);
          }
          return IconThemeData(color: p.textMuted, size: 20);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.textPrimary
                : p.textMuted,
          );
        }),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: p.border, width: 1),
        ),
        textStyle: textTheme.bodyMedium,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(cardRadius),
              side: BorderSide(color: p.border),
            ),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFFFAFAFA)
            : const Color(0xFF18181B),
        contentTextStyle: TextStyle(
          color: isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA),
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(controlRadius),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(p.subtleSurface),
        headingTextStyle: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontFamilyFallback: monoFallbacks,
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.65,
          color: p.textSecondary,
        ),
        dataTextStyle: textTheme.bodyMedium,
        dividerThickness: 1,
        horizontalMargin: 16,
        columnSpacing: 20,
      ),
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
