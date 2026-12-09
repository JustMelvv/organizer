import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Builds the Organizer ThemeData (Pure Black, Crisp Light, or Obsidian Minimal)
/// without Material 3 elevation or surface tints.
ThemeData buildAppTheme({
  AccentPreset accent = AccentPreset.monochrome,
  Brightness? brightness,
  AppThemePreset? theme,
  String? fontFamily = 'GoogleSans',
}) {
  AppTypography.setFontFamily(fontFamily);
  final resolvedTheme = theme ??
      ((brightness ?? Brightness.dark) == Brightness.light
          ? AppThemePreset.light
          : AppThemePreset.dark);
  final resolvedBrightness = resolvedTheme.brightness;
  final colors = AppColors.fromAccent(accent, theme: resolvedTheme);
  final textTheme = AppTypography.buildTextTheme(colors);
  final isLight = resolvedBrightness == Brightness.light;

  final colorScheme = isLight
      ? ColorScheme.light(
          brightness: Brightness.light,
          primary: colors.accentPrimary,
          onPrimary: colors.accentForeground,
          inversePrimary: colors.accentPrimary,
          primaryContainer: colors.selectedSurface,
          onPrimaryContainer: colors.textPrimary,
          secondary: colors.accentPrimary,
          onSecondary: colors.accentForeground,
          secondaryContainer: colors.selectedSurface,
          onSecondaryContainer: colors.textPrimary,
          error: colors.semanticDanger,
          onError: Colors.white,
          surface: colors.bgSurface1,
          onSurface: colors.textPrimary,
          onSurfaceVariant: colors.textSecondary,
          surfaceContainerLowest: colors.bgCanvas,
          surfaceContainerLow: colors.bgSurface1,
          surfaceContainer: colors.bgSurface2,
          surfaceContainerHigh: colors.bgSurface3,
          outline: colors.borderSubtle,
          outlineVariant: colors.borderStrong,
        )
      : ColorScheme.dark(
          brightness: Brightness.dark,
          primary: colors.accentPrimary,
          onPrimary: colors.accentForeground,
          inversePrimary: colors.accentPrimary,
          primaryContainer: colors.selectedSurface,
          onPrimaryContainer: colors.textPrimary,
          secondary: colors.accentPrimary,
          onSecondary: colors.accentForeground,
          secondaryContainer: colors.selectedSurface,
          onSecondaryContainer: colors.textPrimary,
          error: colors.semanticDanger,
          onError: colors.textPrimary,
          surface: colors.bgSurface1,
          onSurface: colors.textPrimary,
          onSurfaceVariant: colors.textSecondary,
          surfaceContainerLowest: colors.bgCanvas,
          surfaceContainerLow: colors.bgSurface1,
          surfaceContainer: colors.bgSurface2,
          surfaceContainerHigh: colors.bgSurface3,
          outline: colors.borderSubtle,
          outlineVariant: colors.borderStrong,
        );

  return ThemeData(
    useMaterial3: true,
    brightness: resolvedBrightness,
    fontFamily: AppTypography.fontFamily,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colors.bgCanvas,
    canvasColor: colors.bgCanvas,
    splashFactory: NoSplash.splashFactory,
    highlightColor:
        isLight ? colors.hoverFill : colors.bgSurface3.withValues(alpha: 0.4),
    hoverColor: isLight ? colors.hoverFill : colors.bgSurface3,
    focusColor: colors.accentPrimary.withValues(alpha: isLight ? 0.14 : 0.24),
    dividerColor: colors.borderSubtle,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accentPrimary,
      selectionColor: colors.accentPrimary.withValues(
        alpha: isLight ? 0.18 : 0.28,
      ),
      selectionHandleColor: colors.accentPrimary,
    ),
    textTheme: textTheme,
    iconTheme: IconThemeData(color: colors.textSecondary, size: 18),
    dividerTheme: DividerThemeData(
      color: colors.borderSubtle,
      thickness: 1,
      space: 1,
    ),
    cardTheme: CardThemeData(
      color: colors.cardSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: BorderSide(color: colors.borderSubtle, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.cardSurface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
        side: BorderSide(color: colors.borderStrong, width: 1),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: isLight ? colors.bgCanvas : colors.bgSurface1,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusModal),
        ),
        side: BorderSide(color: colors.borderSubtle, width: 1),
      ),
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: colors.bgSurface1,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: isLight ? colors.bgCanvas : colors.bgSurface2,
      contentTextStyle: AppTypography.bodyDesktop(colors).copyWith(
        color: colors.textPrimary,
      ),
      actionTextColor: colors.accentPrimary,
      disabledActionTextColor: colors.textMuted,
      closeIconColor: colors.textSecondary,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        side: BorderSide(color: colors.borderStrong, width: 1),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 350),
      verticalOffset: 14,
      decoration: BoxDecoration(
        color: isLight ? colors.bgCanvas : colors.bgSurface3,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: colors.borderStrong, width: 1),
      ),
      textStyle: AppTypography.meta(colors).copyWith(color: colors.textPrimary),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.all(6),
      radius: const Radius.circular(3),
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered)) {
          return colors.borderStrong;
        }
        return colors.borderSubtle;
      }),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) return colors.pressedFill;
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return isLight
                ? colors.hoverFill
                : colors.bgSurface3.withValues(alpha: 0.65);
          }
          return colors.bgSurface3.withValues(alpha: 0);
        }),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        foregroundColor: WidgetStateProperty.all(colors.textPrimary),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) return colors.pressedFill;
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return isLight
                ? colors.hoverFill
                : colors.bgSurface3.withValues(alpha: 0.65);
          }
          return colors.bgSurface3.withValues(alpha: 0);
        }),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        foregroundColor: WidgetStateProperty.all(colors.textPrimary),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) return colors.pressedFill;
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return isLight
                ? colors.hoverFill
                : colors.bgSurface3.withValues(alpha: 0.65);
          }
          return colors.bgSurface3.withValues(alpha: 0);
        }),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) return colors.pressedFill;
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return isLight
                ? colors.hoverFill
                : colors.bgSurface3.withValues(alpha: 0.65);
          }
          return colors.bgSurface3.withValues(alpha: 0);
        }),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.cardSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        side: BorderSide(color: colors.borderStrong, width: 1),
      ),
    ),
    extensions: <ThemeExtension<dynamic>>[colors],
  );
}
