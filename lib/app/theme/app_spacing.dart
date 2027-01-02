import 'package:material_ui/material_ui.dart';

/// Layout dimensions, corner radii, and animation curves (PLAN.md §6.2 & §7.1).
abstract final class AppSpacing {
  // Radii
  static const double radiusControl = 8.0;
  static const double radiusCard = 12.0;
  static const double radiusModal = 14.0;
  static const double radiusHeatmap = 4.0;

  // Spacing scale
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;

  // Uniform control heights
  static const double controlHeightSm = 32.0;
  static const double controlHeightMd = 36.0;
  static const double controlHeightSmMobile = touchTargetMobile;
  static const double controlHeightMdMobile = touchTargetMobile;
  static const double inputHeightMdMobile = touchTargetMobile;
  static const double touchTargetMobile = 48.0;

  // Consistent screen horizontal gutters (4/8dp scale)
  static const double pagePaddingDesktop = xl; // 24.0
  static const double pagePaddingMobile = lg; // 16.0

  static double pagePadding(bool isDesktop) =>
      isDesktop ? pagePaddingDesktop : pagePaddingMobile;

  // Responsive shell dimensions
  static const double desktopBreakpoint = 840.0;
  static const double sidebarWidth = 236.0;
  static const double sidebarCollapsedWidth = 56.0;
  static const double detailPanelWidth = 380.0;
  static const double minContentWidthWithInspector = 560.0;

  static bool canShowSideInspector(
    double availableWidth, {
    double panelWidth = detailPanelWidth,
  }) =>
      availableWidth - panelWidth >= minContentWidthWithInspector;

  // Motion
  static const Duration animFast = Duration(milliseconds: 120);
  static const Duration animStandard = Duration(milliseconds: 150);
  static const Curve animCurve = Curves.easeOutCubic;

  /// Respects OS reduced-motion preferences (`MediaQuery.disableAnimationsOf`).
  static Duration anim(BuildContext context, [Duration duration = animFast]) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  }
}
