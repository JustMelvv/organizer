import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import 'color_dot.dart';

/// Shared anchored menu. Frequent actions open immediately, without the stock
/// growing/staggered popup animation or selected-item vertical repositioning.
class AppPopupMenuButton<T> extends StatelessWidget {
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final String? tooltip;
  final Color? color;
  final Widget? child;
  final Widget? icon;
  final bool enabled;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;

  const AppPopupMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.tooltip,
    this.color,
    this.child,
    this.icon,
    this.enabled = true,
    this.padding = const EdgeInsets.all(8),
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedRadius =
        borderRadius ?? BorderRadius.circular(AppSpacing.radiusControl);
    return Material(
      type: MaterialType.transparency,
      borderRadius: resolvedRadius,
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<T>(
        itemBuilder: itemBuilder,
        onSelected: onSelected,
        tooltip: tooltip ?? '',
        color: color ?? context.colors.cardSurface,
        enabled: enabled,
        padding: padding,
        borderRadius: resolvedRadius,
        useRootNavigator: true,
        position: PopupMenuPosition.under,
        offset: const Offset(0, 4),
        popUpAnimationStyle: AnimationStyle.noAnimation,
        icon: icon,
        child: child,
      ),
    );
  }
}

/// Safely dismisses only the modal route owning [context], never popping an
/// underlying root GoRouter shell route even during concurrent exit/auto-close.
void safePopModalRoute<T>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  final nav = Navigator.of(context);
  if (route.isCurrent) {
    if (nav.canPop()) {
      nav.pop<T>(result);
    }
  } else {
    nav.removeRoute(route);
  }
}

/// Accessible icon-only button with hover, keyboard focus ring, tooltip, and
/// mobile-safe 44x44 touch target.
class AppIconButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double? size;
  final double? iconSize;
  final Color? iconColor;
  final Color? backgroundColor;
  final Color? borderColor;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size,
    this.iconSize,
    this.iconColor,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  State<AppIconButton> createState() => _AppIconButtonState();
}

class _AppIconButtonState extends State<AppIconButton> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onPressed != null;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final boxSize =
        widget.size ?? (isMobile ? AppSpacing.touchTargetMobile : 32.0);
    final glyphSize = widget.iconSize ?? (isMobile ? 20.0 : 17.0);

    final bg = widget.backgroundColor ??
        (_pressed && enabled
            ? c.selectedSurface
            : (_hovered && enabled
                ? (c.isLight ? c.bgSurface2 : c.bgSurface3)
                : (c.isLight ? c.bgCanvas : c.bgSurface2)));
    final border = _focused && enabled
        ? c.accentPrimary
        : (widget.borderColor ??
            ((_hovered || _pressed) && enabled
                ? c.borderStrong
                : c.borderSubtle));
    final fg = enabled
        ? (widget.iconColor ?? (_hovered ? c.textPrimary : c.textSecondary))
        : c.textMuted.withValues(alpha: 0.45);

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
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
              onTapDown:
                  enabled ? (_) => setState(() => _pressed = true) : null,
              onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
              onTapCancel: () {
                if (_pressed) setState(() => _pressed = false);
              },
              onTap: widget.onPressed,
              child: AnimatedContainer(
                duration: AppSpacing.anim(context),
                curve: AppSpacing.animCurve,
                width: boxSize,
                height: boxSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: enabled ? bg : bg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                  border: Border.all(
                    color: border,
                    width: _focused && enabled ? 1.5 : 1,
                  ),
                ),
                child: Icon(widget.icon, size: glyphSize, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified selectable filter/setting pill with hover, keyboard focus ring,
/// semantic selection state, and optional color dot.
class AppChoiceChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? dotColor;
  final String? dotToken;
  final bool centered;
  final bool compact;
  final Color? activeBorderColor;

  const AppChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
    this.dotToken,
    this.centered = false,
    this.compact = false,
    this.activeBorderColor,
  });

  @override
  State<AppChoiceChip> createState() => _AppChoiceChipState();
}

class _AppChoiceChipState extends State<AppChoiceChip> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onTap != null;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final height = widget.compact
        ? (isMobile ? 34.0 : 28.0)
        : (isMobile
            ? AppSpacing.controlHeightSmMobile
            : AppSpacing.controlHeightSm);

    final bg = _pressed && enabled
        ? c.selectedSurface
        : (widget.selected
            ? c.selectedSurface
            : (_hovered && enabled
                ? (c.isLight ? c.hoverFill : c.bgSurface2)
                : c.controlSurface));
    final border = _focused && enabled
        ? c.accentPrimary
        : (widget.selected
            ? (widget.activeBorderColor ?? c.borderStrong)
            : ((_hovered || _pressed) && enabled
                ? c.borderStrong
                : c.borderSubtle));
    final resolvedDot = widget.dotColor ??
        (widget.dotToken != null ? c.dotColor(widget.dotToken) : null);

    return Semantics(
      button: true,
      selected: widget.selected,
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
                widget.onTap?.call();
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
            onTap: widget.onTap,
            child: Opacity(
              opacity: enabled ? 1.0 : 0.42,
              child: AnimatedContainer(
                duration: AppSpacing.anim(context),
                curve: AppSpacing.animCurve,
                constraints: BoxConstraints(minHeight: height),
                padding: EdgeInsets.symmetric(
                  horizontal: widget.compact ? 8 : 12,
                  vertical: 4,
                ),
                alignment: widget.centered ? Alignment.center : null,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(
                    widget.compact ? 6 : AppSpacing.radiusControl,
                  ),
                  border: Border.all(
                    color: border,
                    width: _focused && enabled ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize:
                      widget.centered ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: widget.centered
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  children: <Widget>[
                    if (resolvedDot != null) ...<Widget>[
                      ColorDot(color: resolvedDot, size: 6),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        textAlign: widget.centered ? TextAlign.center : null,
                        style: AppTypography.meta(c).copyWith(
                          fontSize: widget.compact ? 11.5 : 12.0,
                          color:
                              widget.selected ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified segmented tab/mode switcher with consistent height, keyboard focus,
/// and semantic selection state.
class AppSegmentedControl<T> extends StatelessWidget {
  final List<({T value, String label})> items;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool expanded;

  const AppSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final height = isMobile
        ? AppSpacing.controlHeightSmMobile
        : AppSpacing.controlHeightSm;

    return Container(
      constraints: BoxConstraints(minHeight: height),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: c.isLight ? c.bgSurface2 : c.bgSurface1,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: <Widget>[
          for (final item in items)
            if (expanded)
              Expanded(
                child: _SegmentItem(
                  label: item.label,
                  selected: item.value == selected,
                  minHeight: height - 6,
                  onTap: () => onChanged(item.value),
                ),
              )
            else
              _SegmentItem(
                label: item.label,
                selected: item.value == selected,
                minHeight: height - 6,
                onTap: () => onChanged(item.value),
              ),
        ],
      ),
    );
  }
}

class _SegmentItem extends StatefulWidget {
  final String label;
  final bool selected;
  final double minHeight;
  final VoidCallback onTap;

  const _SegmentItem({
    required this.label,
    required this.selected,
    required this.minHeight,
    required this.onTap,
  });

  @override
  State<_SegmentItem> createState() => _SegmentItemState();
}

class _SegmentItemState extends State<_SegmentItem> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isCompact = MediaQuery.sizeOf(context).width < 600;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) {
          if (_hovered != v) setState(() => _hovered = v);
        },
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
              widget.onTap();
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
          child: AnimatedContainer(
            duration: AppSpacing.anim(context),
            curve: AppSpacing.animCurve,
            constraints: BoxConstraints(minHeight: widget.minHeight),
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 8 : 12,
              vertical: 4,
            ),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _pressed
                  ? c.selectedSurface
                  : (widget.selected
                      ? (c.isLight ? c.bgCanvas : c.bgSurface3)
                      : (_hovered
                          ? (c.isLight ? c.bgSurface1 : c.bgSurface2)
                          : c.bgSurface3.withValues(alpha: 0))),
              borderRadius: BorderRadius.circular(7),
              border: _focused
                  ? Border.all(color: c.accentPrimary, width: 1.5)
                  : (widget.selected && c.isLight
                      ? Border.all(color: c.borderSubtle, width: 1)
                      : null),
            ),
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.meta(c).copyWith(
                color: widget.selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified KPI / metric summary card used in Health analytics, Habits analytics,
/// and Reviews.
class AppMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String? sub;
  final Color? valueColor;
  final Widget? leading;
  final EdgeInsetsGeometry padding;

  const AppMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.sub,
    this.valueColor,
    this.leading,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.cardSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: c.borderSubtle, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.meta(c),
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.tabular(
                    AppTypography.screenTitle(c).copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: valueColor ?? c.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              sub!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.meta(c)
                  .copyWith(fontSize: 11.5, color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Compact dropdown filter trigger that collapses multi-chip filter bars into
/// a single quiet control while keeping 1-click selection.
class AppFilterMenuButton<T> extends StatelessWidget {
  final String label;
  final Color? dotColor;
  final bool active;
  final List<({T value, String label, Color? dotColor, bool selected})> items;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  const AppFilterMenuButton({
    super.key,
    required this.label,
    required this.items,
    required this.onSelected,
    this.dotColor,
    this.active = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final height = isMobile
        ? AppSpacing.controlHeightSmMobile
        : AppSpacing.controlHeightSm;

    return Semantics(
      button: true,
      label: tooltip ?? label,
      child: AppPopupMenuButton<int>(
        tooltip: tooltip ?? label,
        color: c.cardSurface,
        onSelected: (index) {
          if (index >= 0 && index < items.length) {
            onSelected(items[index].value);
          }
        },
        itemBuilder: (_) => <PopupMenuEntry<int>>[
          for (var i = 0; i < items.length; i++)
            PopupMenuItem<int>(
              value: i,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (items[i].dotColor != null) ...<Widget>[
                    ColorDot(color: items[i].dotColor!, size: 7),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      items[i].label,
                      style: AppTypography.bodyDesktop(c).copyWith(
                        fontWeight: items[i].selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (items[i].selected) ...<Widget>[
                    const SizedBox(width: 10),
                    Icon(Icons.check_rounded, size: 16, color: c.accentPrimary),
                  ],
                ],
              ),
            ),
        ],
        child: Ink(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 10),
          decoration: BoxDecoration(
            color: active
                ? (c.isLight ? c.activeFill : c.bgSurface2)
                : (c.isLight ? c.bgCanvas : c.bgSurface1),
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(
              color: active ? c.borderStrong : c.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (dotColor != null) ...<Widget>[
                ColorDot(color: dotColor!, size: 6),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(c).copyWith(
                  fontSize: 12,
                  color: active ? c.textPrimary : c.textSecondary,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: c.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fires [onTap] immediately with zero double-tap timeout lag, while still
/// triggering [onDoubleTap] when a second tap arrives within 360ms.
class InstantDoubleTapDetector extends StatefulWidget {
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;
  final HitTestBehavior behavior;
  final Widget child;

  const InstantDoubleTapDetector({
    super.key,
    required this.onTap,
    this.onDoubleTap,
    this.behavior = HitTestBehavior.opaque,
    required this.child,
  });

  @override
  State<InstantDoubleTapDetector> createState() =>
      _InstantDoubleTapDetectorState();
}

class _InstantDoubleTapDetectorState extends State<InstantDoubleTapDetector> {
  DateTime? _lastTapAt;

  void _handleTap() {
    final onDouble = widget.onDoubleTap;
    if (onDouble == null) {
      widget.onTap();
      return;
    }
    final now = DateTime.now();
    final prev = _lastTapAt;
    if (prev != null &&
        now.difference(prev) <= const Duration(milliseconds: 360)) {
      _lastTapAt = null;
      onDouble();
      return;
    }
    _lastTapAt = now;
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTap: _handleTap,
      child: widget.child,
    );
  }
}
