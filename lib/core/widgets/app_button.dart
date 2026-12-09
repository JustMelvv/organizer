import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, ghost, danger }

enum AppButtonSize { sm, md }

/// Minimalist flat button with 10px radius, 1px hairline border, keyboard focus
/// ring, screen-reader semantics, and no colored glow.
class AppButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool expanded;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.secondary,
    this.size = AppButtonSize.md,
    this.expanded = false,
  });

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;
    final activeHover = _hovered && enabled;
    final activePress = _pressed && enabled;

    final (Color bg, Color fg, Color border) = switch (widget.variant) {
      AppButtonVariant.primary => (
          activePress
              ? (c.isLight
                  ? Color.alphaBlend(
                      const Color(0xFF000000).withValues(alpha: 0.16),
                      c.accentPrimary,
                    )
                  : c.accentPrimary.withValues(alpha: 0.80))
              : (activeHover
                  ? (c.isLight
                      ? Color.alphaBlend(
                          const Color(0xFF000000).withValues(alpha: 0.08),
                          c.accentPrimary,
                        )
                      : c.accentPrimary.withValues(alpha: 0.90))
                  : c.accentPrimary),
          c.accentForeground,
          _focused && enabled
              ? c.textPrimary
              : c.accentPrimary.withValues(alpha: 0),
        ),
      AppButtonVariant.secondary => (
          activePress
              ? c.selectedSurface
              : (activeHover
                  ? (c.isLight ? c.bgSurface2 : c.bgSurface3)
                  : (c.isLight ? c.bgCanvas : c.bgSurface2)),
          c.textPrimary,
          _focused && enabled
              ? c.accentPrimary
              : ((activeHover || activePress)
                  ? c.borderStrong
                  : (c.isLight ? c.borderStrong : c.borderSubtle)),
        ),
      AppButtonVariant.ghost => (
          activePress
              ? c.selectedSurface
              : (activeHover ? c.hoverFill : c.hoverFill.withValues(alpha: 0)),
          (activeHover || activePress) ? c.textPrimary : c.textSecondary,
          _focused && enabled
              ? c.accentPrimary
              : c.borderSubtle.withValues(alpha: 0),
        ),
      AppButtonVariant.danger => (
          activePress
              ? c.semanticDanger.withValues(alpha: c.isLight ? 0.18 : 0.22)
              : (activeHover
                  ? c.semanticDanger.withValues(alpha: c.isLight ? 0.12 : 0.16)
                  : c.semanticDanger.withValues(alpha: c.isLight ? 0.07 : 0.10)),
          c.semanticDanger,
          _focused && enabled
              ? c.semanticDanger
              : c.semanticDanger.withValues(alpha: 0.35),
        ),
    };

    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final padding = widget.size == AppButtonSize.sm
        ? EdgeInsets.symmetric(
            horizontal: isMobile
                ? (widget.variant == AppButtonVariant.primary ? 14 : 12)
                : 12,
          )
        : EdgeInsets.symmetric(horizontal: isMobile ? 16 : 14);
    final height = widget.size == AppButtonSize.sm
        ? (isMobile
            ? AppSpacing.controlHeightSmMobile
            : AppSpacing.controlHeightSm)
        : (isMobile
            ? AppSpacing.controlHeightMdMobile
            : AppSpacing.controlHeightMd);

    final fontSize = widget.size == AppButtonSize.sm
        ? (isMobile ? 13.0 : 12.0)
        : (isMobile ? 14.5 : 13.5);
    final iconSize = widget.size == AppButtonSize.sm
        ? (isMobile ? 16.0 : 14.0)
        : (isMobile ? 18.0 : 16.0);

    final content = AnimatedContainer(
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      constraints: BoxConstraints(minHeight: height),
      padding: padding.add(const EdgeInsets.symmetric(vertical: 4)),
      decoration: BoxDecoration(
        color: enabled ? bg : bg.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(
          color: border,
          width: border.a == 0 ? 0 : (_focused && enabled ? 1.5 : 1),
        ),
      ),
      child: Row(
        mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (widget.icon != null) ...<Widget>[
            Icon(
              widget.icon,
              size: iconSize,
              color: enabled ? fg : fg.withValues(alpha: 0.45),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabular(
                TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  color: enabled ? fg : fg.withValues(alpha: 0.45),
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          enabled: enabled,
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
                widget.onPressed?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: () {
              if (_pressed) setState(() => _pressed = false);
            },
            onTap: widget.onPressed,
            child: content,
          ),
        ),
      ),
    );
  }
}
