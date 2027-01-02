import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../platform/platform_info.dart';

/// Crisp 18x18 checkbox (square for tasks, circular option for habits) with
/// keyboard focus, screen-reader semantics, and expanded mobile touch target.
class AppCheckbox extends StatefulWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool circular;
  final Color? activeColor;
  final double size;
  final String? semanticLabel;
  final bool expandTarget;

  const AppCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.circular = false,
    this.activeColor,
    this.size = 18,
    this.semanticLabel,
    this.expandTarget = false,
  });

  @override
  State<AppCheckbox> createState() => _AppCheckboxState();
}

class _AppCheckboxState extends State<AppCheckbox> {
  bool _hovered = false;
  bool _focused = false;

  void _handleTap() {
    final cb = widget.onChanged;
    if (cb == null) return;
    if (PlatformInfo.isMobile) {
      HapticFeedback.lightImpact();
    }
    cb(!widget.value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onChanged != null;
    final fill = widget.activeColor ?? c.accentPrimary;
    final borderRadius = BorderRadius.circular(
      widget.circular ? widget.size / 2 : 5,
    );
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;

    return Semantics(
      checked: widget.value,
      enabled: enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor:
            enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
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
              _handleTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _handleTap : null,
          child: Padding(
            padding: EdgeInsets.all(isMobile
                ? (widget.expandTarget ? (AppSpacing.touchTargetMobile - widget.size).clamp(0, 48) / 2 : 6)
                : 2),
            child: AnimatedContainer(
              duration: AppSpacing.anim(
                context,
                const Duration(milliseconds: 150),
              ),
              curve: AppSpacing.animCurve,
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: widget.value ? fill : fill.withValues(alpha: 0),
                borderRadius: borderRadius,
                border: Border.all(
                  color: _focused && enabled
                      ? c.accentPrimary
                      : (widget.value
                          ? fill
                           : (_hovered ? c.textSecondary : c.textMuted)),
                  width: _focused && enabled ? 1.8 : 1.4,
                ),
              ),
              child: widget.value
                  ? Icon(
                      Icons.check_rounded,
                      size: widget.size - 5,
                      color: c.accentForeground,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
