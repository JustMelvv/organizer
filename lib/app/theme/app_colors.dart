import 'package:material_ui/material_ui.dart';

/// Interface theme presets including Pure Black/Light and Obsidian Minimal.
enum AppThemePreset {
  dark('dark', 'Тёмная', Brightness.dark),
  light('light', 'Светлая', Brightness.light),
  minimalDark('minimal_dark', 'Minimal Тёмная', Brightness.dark),
  minimalLight('minimal_light', 'Minimal Светлая', Brightness.light);

  final String token;
  final String label;
  final Brightness brightness;

  const AppThemePreset(this.token, this.label, this.brightness);

  static AppThemePreset fromToken(String? token) {
    for (final preset in values) {
      if (preset.token == token) return preset;
    }
    return AppThemePreset.dark;
  }
}

/// Curated muted accent presets supported in settings (Monochrome-first).
enum AccentPreset {
  monochrome('monochrome', 'Монохром', Color(0xFFD8D8DF)),
  purple('purple', 'Фиолетовый', Color(0xFF9578D9)),
  amethyst('amethyst', 'Аметист', Color(0xFFA985CC)),
  violet('violet', 'Ультрафиолет', Color(0xFF7868C8)),
  fuchsia('fuchsia', 'Фуксия', Color(0xFFC47AA3)),
  crimson('crimson', 'Рубин', Color(0xFFC96E7B)),
  slateBlue('slate_blue', 'Индиго', Color(0xFF6F85C8)),
  iceBlue('ice_blue', 'Голубой лёд', Color(0xFF5FA3C7)),
  cyan('cyan', 'Циан', Color(0xFF4EB3A4)),
  sage('sage', 'Шалфей', Color(0xFF52AD84)),
  warmSand('warm_sand', 'Тёплый песок', Color(0xFFBA9670));

  final String token;
  final String label;
  final Color color;

  const AccentPreset(this.token, this.label, this.color);

  static AccentPreset fromToken(String? token) {
    for (final preset in values) {
      if (preset.token == token) return preset;
    }
    return AccentPreset.monochrome;
  }
}

/// Muted dot colors for areas, projects, habits, and tags.
/// Separate [color] (marker dot) and [lightInk] / [darkInk] (accessible text).
enum DotColorToken {
  slate(
    'slate',
    'Графит',
    Color(0xFF7B8498),
    lightInk: Color(0xFF4A5263),
    darkInk: Color(0xFF9CA5B8),
  ),
  indigo(
    'indigo',
    'Индиго',
    Color(0xFF6E8BFF),
    lightInk: Color(0xFF3B52C4),
    darkInk: Color(0xFF829CFF),
  ),
  sky(
    'sky',
    'Небо',
    Color(0xFF52B7E8),
    lightInk: Color(0xFF0E6894),
  ),
  teal(
    'teal',
    'Бирюза',
    Color(0xFF45B5AA),
    lightInk: Color(0xFF116E66),
  ),
  sage(
    'sage',
    'Шалфей',
    Color(0xFF3ECF8E),
    lightInk: Color(0xFF117045),
  ),
  amber(
    'amber',
    'Песок',
    Color(0xFFD4A373),
    lightInk: Color(0xFF8A5616),
  ),
  coral(
    'coral',
    'Коралл',
    Color(0xFFD97272),
    lightInk: Color(0xFFA63232),
    darkInk: Color(0xFFE58484),
  ),
  plum(
    'plum',
    'Слива',
    Color(0xFFA07AD6),
    lightInk: Color(0xFF6B46A8),
    darkInk: Color(0xFFB594E5),
  ),
  violet(
    'violet',
    'Фиолетовый',
    Color(0xFFA47BFF),
    lightInk: Color(0xFF643BC4),
    darkInk: Color(0xFFB28EFF),
  ),
  fuchsia(
    'fuchsia',
    'Фуксия',
    Color(0xFFE879B9),
    lightInk: Color(0xFF9E2D6E),
  );

  final String token;
  final String label;
  final Color color;
  final Color lightInk;
  final Color? darkInk;

  const DotColorToken(
    this.token,
    this.label,
    this.color, {
    required this.lightInk,
    this.darkInk,
  });

  static DotColorToken fromToken(String? token) {
    for (final item in values) {
      if (item.token == token) return item;
    }
    return DotColorToken.slate;
  }
}

/// Pure Black / Crisp Light / Obsidian Minimal color system.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Brightness brightness;
  final Color bgCanvas;
  final Color bgSurface1;
  final Color bgSurface2;
  final Color bgSurface3;
  final Color borderSubtle;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accentPrimary;
  final Color accentForeground;
  final Color semanticSuccess;
  final Color semanticWarning;
  final Color semanticDanger;
  final Color semanticImportant;
  final Color heatmapEmptyBorder;
  final List<Color> heatmapLevels;

  bool get isLight => brightness == Brightness.light;

  /// Subtle hover wash tuned for daylight, minimal, and dark canvases.
  Color get hoverFill => isLight ? bgSurface2 : bgSurface3;

  /// Pressed feedback wash tuned for daylight, minimal, and dark surfaces.
  Color get pressedFill => isLight ? bgSurface3 : bgSurface3;

  /// Calm active nav/filter surface with restrained accent tint.
  Color get activeFill {
    if (!isLight) {
      return Color.alphaBlend(accentPrimary.withValues(alpha: 0.08), bgSurface3);
    }
    final isMono = (accentPrimary.r - accentPrimary.g).abs() < 0.04 &&
        (accentPrimary.g - accentPrimary.b).abs() < 0.04;
    if (isMono) {
      return bgSurface3;
    }
    return Color.alphaBlend(accentPrimary.withValues(alpha: 0.055), bgSurface2);
  }

  /// Elevated card/menu surface (crisp canvas in daylight, elevated surface in dark).
  Color get cardSurface => isLight ? bgCanvas : bgSurface2;

  /// Default surface for buttons, chips, and inputs.
  Color get controlSurface => isLight ? bgCanvas : bgSurface2;

  /// Selected surface for pills, segmented controls, and active tabs.
  Color get selectedSurface => isLight ? activeFill : bgSurface3;

  /// Light surface for compact counters, tags, and subtle badges.
  Color get subtleBadgeSurface => isLight ? bgSurface2 : bgSurface3;

  const AppColors({
    required this.brightness,
    required this.bgCanvas,
    required this.bgSurface1,
    required this.bgSurface2,
    required this.bgSurface3,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentPrimary,
    required this.accentForeground,
    required this.semanticSuccess,
    required this.semanticWarning,
    required this.semanticDanger,
    required this.semanticImportant,
    required this.heatmapEmptyBorder,
    required this.heatmapLevels,
  });

  factory AppColors.fromAccent(
    AccentPreset accent, {
    Brightness? brightness,
    AppThemePreset? theme,
  }) {
    final resolvedTheme = theme ??
        ((brightness ?? Brightness.dark) == Brightness.light
            ? AppThemePreset.light
            : AppThemePreset.dark);

    if (resolvedTheme.brightness == Brightness.light) {
      final isMinimal = resolvedTheme == AppThemePreset.minimalLight;
      final heatmapBase =
          isMinimal ? const Color(0xFFF2F2EE) : const Color(0xFFF3F5F9);
      final Color effectiveAccent;
      if (accent == AccentPreset.monochrome) {
        effectiveAccent = const Color(0xFF22242A);
      } else {
        // Darken light-mode accents only as far as needed to stay legible
        // with >= 4.5:1 contrast against white (lum <= 0.170).
        Color candidate = accent.color;
        if (candidate.computeLuminance() > 0.170) {
          for (var t = 0.04; t <= 0.80; t += 0.04) {
            final darkened = Color.lerp(candidate, const Color(0xFF0B0E18), t)!;
            if (darkened.computeLuminance() <= 0.170) {
              candidate = darkened;
              break;
            }
          }
        }
        effectiveAccent = candidate;
      }
      final accentFg = effectiveAccent.computeLuminance() > 0.36
          ? const Color(0xFF0E1016)
          : const Color(0xFFFFFFFF);

      if (isMinimal) {
        return AppColors(
          brightness: Brightness.light,
          bgCanvas: const Color(0xFFFCFCFA),
          bgSurface1: const Color(0xFFF6F6F4),
          bgSurface2: const Color(0xFFF2F2EE),
          bgSurface3: const Color(0xFFEAEAE5),
          borderSubtle: const Color(0xFFE5E5E0),
          borderStrong: const Color(0xFFCECEC7),
          textPrimary: const Color(0xFF1A1A1A),
          textSecondary: const Color(0xFF4A4A48),
          textMuted: const Color(0xFF5A5A55),
          accentPrimary: effectiveAccent,
          accentForeground: accentFg,
          semanticSuccess: const Color(0xFF0E774B),
          semanticWarning: const Color(0xFF965604),
          semanticDanger: const Color(0xFFC22727),
          semanticImportant: const Color(0xFF965604),
          heatmapEmptyBorder: const Color(0xFFDEDED8),
          heatmapLevels: <Color>[
            heatmapBase,
            Color.lerp(heatmapBase, effectiveAccent, 0.26)!,
            Color.lerp(heatmapBase, effectiveAccent, 0.50)!,
            Color.lerp(heatmapBase, effectiveAccent, 0.75)!,
            effectiveAccent,
          ],
        );
      }

      return AppColors(
        brightness: Brightness.light,
        bgCanvas: const Color(0xFFFFFFFF),
        bgSurface1: const Color(0xFFFFFFFF),
        bgSurface2: const Color(0xFFFAFBFD),
        bgSurface3: const Color(0xFFF3F5F9),
        borderSubtle: const Color(0xFFE7EAF2),
        borderStrong: const Color(0xFFD0D6E2),
        textPrimary: const Color(0xFF111318),
        textSecondary: const Color(0xFF424957),
        // >= 5.6:1 contrast even on bgSurface3 (#F3F5F9) and >= 6.1:1 on white
        textMuted: const Color(0xFF5A6273),
        accentPrimary: effectiveAccent,
        accentForeground: accentFg,
        semanticSuccess: const Color(0xFF0E774B),
        semanticWarning: const Color(0xFF965604),
        semanticDanger: const Color(0xFFC22727),
        semanticImportant: const Color(0xFF965604),
        heatmapEmptyBorder: const Color(0xFFDCE1EC),
        heatmapLevels: <Color>[
          heatmapBase,
          Color.lerp(heatmapBase, effectiveAccent, 0.26)!,
          Color.lerp(heatmapBase, effectiveAccent, 0.50)!,
          Color.lerp(heatmapBase, effectiveAccent, 0.75)!,
          effectiveAccent,
        ],
      );
    }

    final isMinimalDark = resolvedTheme == AppThemePreset.minimalDark;
    final heatmapBase =
        isMinimalDark ? const Color(0xFF262626) : const Color(0xFF18181C);
    final accentFg = accent.color.computeLuminance() > 0.185
        ? const Color(0xFF0A0A0E)
        : const Color(0xFFFFFFFF);

    if (isMinimalDark) {
      return AppColors(
        brightness: Brightness.dark,
        bgCanvas: const Color(0xFF1E1E1E),
        bgSurface1: const Color(0xFF181818),
        bgSurface2: const Color(0xFF262626),
        bgSurface3: const Color(0xFF303030),
        borderSubtle: const Color(0xFF2E2E2E),
        borderStrong: const Color(0xFF3F3F3F),
        textPrimary: const Color(0xFFDADADA),
        textSecondary: const Color(0xFFA8A8A8),
        textMuted: const Color(0xFF9A9A9A),
        accentPrimary: accent.color,
        accentForeground: accentFg,
        semanticSuccess: const Color(0xFF44B985),
        semanticWarning: const Color(0xFFD9A441),
        semanticDanger: const Color(0xFFDF6D6D),
        semanticImportant: const Color(0xFFD9A441),
        heatmapEmptyBorder: const Color(0xFF333333),
        heatmapLevels: <Color>[
          heatmapBase,
          Color.lerp(heatmapBase, accent.color, 0.26)!,
          Color.lerp(heatmapBase, accent.color, 0.50)!,
          Color.lerp(heatmapBase, accent.color, 0.75)!,
          accent.color,
        ],
      );
    }

    return AppColors(
      brightness: Brightness.dark,
      bgCanvas: const Color(0xFF000000),
      bgSurface1: const Color(0xFF111114),
      bgSurface2: const Color(0xFF18181C),
      bgSurface3: const Color(0xFF222228),
      borderSubtle: const Color(0xFF26262E),
      borderStrong: const Color(0xFF3A3A46),
      textPrimary: const Color(0xFFF4F4F7),
      textSecondary: const Color(0xFFA2A2AF),
      // >= 4.7:1 contrast on bgSurface3 (#222228) and >= 5.2:1 on bgSurface2 (#18181C)
      textMuted: const Color(0xFF8C8C9A),
      accentPrimary: accent.color,
      accentForeground: accentFg,
      semanticSuccess: const Color(0xFF3ECF8E),
      semanticWarning: const Color(0xFFE5A93C),
      semanticDanger: const Color(0xFFE66767),
      semanticImportant: const Color(0xFFE5A93C),
      heatmapEmptyBorder: const Color(0xFF26262E),
      heatmapLevels: <Color>[
        heatmapBase,
        Color.lerp(heatmapBase, accent.color, 0.26)!,
        Color.lerp(heatmapBase, accent.color, 0.50)!,
        Color.lerp(heatmapBase, accent.color, 0.75)!,
        accent.color,
      ],
    );
  }

  /// Resolves a stored color token string to its marker/dot color.
  Color dotColor(String? token) => DotColorToken.fromToken(token).color;

  /// Resolves a stored color token string to a WCAG AA accessible text color.
  Color dotTextColor(String? token) {
    final resolved = DotColorToken.fromToken(token);
    if (isLight) return resolved.lightInk;
    return resolved.darkInk ?? resolved.color;
  }

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? bgCanvas,
    Color? bgSurface1,
    Color? bgSurface2,
    Color? bgSurface3,
    Color? borderSubtle,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentPrimary,
    Color? accentForeground,
    Color? semanticSuccess,
    Color? semanticWarning,
    Color? semanticDanger,
    Color? semanticImportant,
    Color? heatmapEmptyBorder,
    List<Color>? heatmapLevels,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      bgCanvas: bgCanvas ?? this.bgCanvas,
      bgSurface1: bgSurface1 ?? this.bgSurface1,
      bgSurface2: bgSurface2 ?? this.bgSurface2,
      bgSurface3: bgSurface3 ?? this.bgSurface3,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accentPrimary: accentPrimary ?? this.accentPrimary,
      accentForeground: accentForeground ?? this.accentForeground,
      semanticSuccess: semanticSuccess ?? this.semanticSuccess,
      semanticWarning: semanticWarning ?? this.semanticWarning,
      semanticDanger: semanticDanger ?? this.semanticDanger,
      semanticImportant: semanticImportant ?? this.semanticImportant,
      heatmapEmptyBorder: heatmapEmptyBorder ?? this.heatmapEmptyBorder,
      heatmapLevels: heatmapLevels ?? this.heatmapLevels,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    final lerpedLevels = List<Color>.generate(
      heatmapLevels.length,
      (i) => Color.lerp(
            heatmapLevels[i],
            other.heatmapLevels[i],
            t,
          ) ??
          heatmapLevels[i],
      growable: false,
    );
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      bgCanvas: Color.lerp(bgCanvas, other.bgCanvas, t) ?? bgCanvas,
      bgSurface1: Color.lerp(bgSurface1, other.bgSurface1, t) ?? bgSurface1,
      bgSurface2: Color.lerp(bgSurface2, other.bgSurface2, t) ?? bgSurface2,
      bgSurface3: Color.lerp(bgSurface3, other.bgSurface3, t) ?? bgSurface3,
      borderSubtle:
          Color.lerp(borderSubtle, other.borderSubtle, t) ?? borderSubtle,
      borderStrong:
          Color.lerp(borderStrong, other.borderStrong, t) ?? borderStrong,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      accentPrimary:
          Color.lerp(accentPrimary, other.accentPrimary, t) ?? accentPrimary,
      accentForeground: Color.lerp(accentForeground, other.accentForeground, t) ??
          accentForeground,
      semanticSuccess: Color.lerp(semanticSuccess, other.semanticSuccess, t) ??
          semanticSuccess,
      semanticWarning: Color.lerp(semanticWarning, other.semanticWarning, t) ??
          semanticWarning,
      semanticDanger:
          Color.lerp(semanticDanger, other.semanticDanger, t) ?? semanticDanger,
      semanticImportant:
          Color.lerp(semanticImportant, other.semanticImportant, t) ??
              semanticImportant,
      heatmapEmptyBorder:
          Color.lerp(heatmapEmptyBorder, other.heatmapEmptyBorder, t) ??
              heatmapEmptyBorder,
      heatmapLevels: lerpedLevels,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
