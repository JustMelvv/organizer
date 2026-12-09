import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// Surface elevation tiers mapped strictly to Pure Black + Graphite tokens.
enum AppSurfaceLevel {
  canvas,
  surface1,
  surface2,
  surface3,
}

/// Minimalist container with a crisp 1px border and zero drop shadows.
class AppSurface extends StatefulWidget {
  final Widget child;
  final AppSurfaceLevel level;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? hoverColor;

  const AppSurface({
    super.key,
    required this.child,
    this.level = AppSurfaceLevel.surface2,
    this.padding,
    this.borderRadius = AppSpacing.radiusCard,
    this.onTap,
    this.borderColor,
    this.hoverColor,
  });

  @override
  State<AppSurface> createState() => _AppSurfaceState();
}

class _AppSurfaceState extends State<AppSurface> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  Color _resolveBackground(AppColors c) {
    if (_pressed && widget.onTap != null) {
      return c.selectedSurface;
    }
    if (_hovered && widget.onTap != null) {
      return widget.hoverColor ?? (c.isLight ? c.bgSurface2 : c.bgSurface3);
    }
    return switch (widget.level) {
      AppSurfaceLevel.canvas => c.bgCanvas,
      AppSurfaceLevel.surface1 => c.bgSurface1,
      AppSurfaceLevel.surface2 => c.isLight ? c.bgCanvas : c.bgSurface2,
      AppSurfaceLevel.surface3 => c.bgSurface3,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final interactive = widget.onTap != null;
    final border = _focused && interactive
        ? c.accentPrimary
        : (_hovered && interactive
            ? c.borderStrong
            : (widget.borderColor ?? c.borderSubtle));
    final radius = BorderRadius.circular(widget.borderRadius);

    final container = AnimatedContainer(
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: _resolveBackground(c),
        borderRadius: radius,
        border: Border.all(
          color: border,
          width: _focused && interactive ? 1.5 : 1,
        ),
      ),
      child: widget.child,
    );

    if (!interactive) {
      return container;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: FocusableActionDetector(
        onShowFocusHighlight: (v) {
          if (_focused != v) setState(() => _focused = v);
        },
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () {
            if (_pressed) setState(() => _pressed = false);
          },
          onTap: widget.onTap,
          child: container,
        ),
      ),
    );
  }
}
