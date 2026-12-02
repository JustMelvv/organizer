import 'package:material_ui/material_ui.dart';

/// Curated Antigravity-inspired accent presets supported in settings (Purple-first).
enum AccentPreset {
  purple('purple', 'Фиолетовый', Color(0xFFA47BFF)),
  amethyst('amethyst', 'Аметист', Color(0xFFC084FC)),
  violet('violet', 'Ультрафиолет', Color(0xFF7150F5)),
  fuchsia('fuchsia', 'Фуксия', Color(0xFFE879B9)),
  crimson('crimson', 'Рубин', Color(0xFFF06A7E)),
  slateBlue('slate_blue', 'Индиго', Color(0xFF6E8BFF)),
  iceBlue('ice_blue', 'Голубой лёд', Color(0xFF52B7E8)),
  cyan('cyan', 'Циан', Color(0xFF38D9C0)),
  sage('sage', 'Шалфей', Color(0xFF3ECF8E)),
  warmSand('warm_sand', 'Тёплый песок', Color(0xFFD4A373)),
  monochrome('monochrome', 'Монохром', Color(0xFFE4E4EC));

  final String token;
  final String label;
  final Color color;

  const AccentPreset(this.token, this.label, this.color);

  static AccentPreset fromToken(String? token) {
    for (final preset in values) {
      if (preset.token == token) return preset;
    }
    return AccentPreset.purple;
  }
}

/// Muted dot colors for areas, projects, habits, and tags.
enum DotColorToken {
  slate('slate', 'Графит', Color(0xFF7B8498)),
  indigo('indigo', 'Индиго', Color(0xFF6E8BFF)),
  sky('sky', 'Небо', Color(0xFF52B7E8)),
  teal('teal', 'Бирюза', Color(0xFF45B5AA)),
  sage('sage', 'Шалфей', Color(0xFF3ECF8E)),
  amber('amber', 'Песок', Color(0xFFD4A373)),
  coral('coral', 'Коралл', Color(0xFFD97272)),
  plum('plum', 'Слива', Color(0xFFA07AD6)),
  violet('violet', 'Фиолетовый', Color(0xFFA47BFF)),
  fuchsia('fuchsia', 'Фуксия', Color(0xFFE879B9));

  final String token;
  final String label;
  final Color color;

  const DotColorToken(this.token, this.label, this.color);

  static DotColorToken fromToken(String? token) {
    for (final item in values) {
      if (item.token == token) return item;
    }
    return DotColorToken.slate;
  }
}

/// Pure Black + Graphite minimalism color system (PLAN.md §6.1).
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

  /// Subtle hover wash tuned for daylight vs pure-black canvases.
  Color get hoverFill =>
      isLight ? const Color(0xFFF6F8FB) : bgSurface3;

  /// Pressed feedback wash tuned for daylight vs dark surfaces.
  Color get pressedFill =>
      isLight ? const Color(0xFFEDF0F6) : bgSurface3;

  /// Tinted active nav/filter surface (bright soft pastel on daylight canvas).
  Color get activeFill {
    if (!isLight) {
      return Color.alphaBlend(accentPrimary.withValues(alpha: 0.14), bgSurface2);
    }
    final isMono = (accentPrimary.r - accentPrimary.g).abs() < 0.04 &&
        (accentPrimary.g - accentPrimary.b).abs() < 0.04;
    if (isMono) {
      return const Color(0xFFF3F5F8);
    }
    return Color.alphaBlend(accentPrimary.withValues(alpha: 0.085), bgCanvas);
  }

  /// Elevated card/menu surface (pure crisp white in daylight, graphite in dark).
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
    Brightness brightness = Brightness.dark,
  }) {
    if (brightness == Brightness.light) {
      const heatmapBase = Color(0xFFF3F5F9);
      final Color effectiveAccent;
      if (accent == AccentPreset.monochrome) {
        effectiveAccent = const Color(0xFF181A20);
      } else {
        // Darken light-mode accents only as far as needed to stay vibrant
        // while keeping >= 4.5:1 contrast with white (lum <= 0.170).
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

    const heatmapBase = Color(0xFF18181C);
    final accentFg = accent.color.computeLuminance() > 0.185
        ? const Color(0xFF0A0A0E)
        : const Color(0xFFFFFFFF);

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

  /// Resolves a stored color token string to one of the muted dot colors.
  Color dotColor(String? token) => DotColorToken.fromToken(token).color;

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
