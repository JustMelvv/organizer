import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../platform/platform_info.dart';

/// Progressive 1..5 square button picker: selecting N illuminates all squares 1..N.
class RatingSquarePicker extends StatelessWidget {
  final int? value;
  final ValueChanged<int> onSelect;
  final bool compact;
  final double compactSize;
  final double compactGap;
  final Color? activeColor;

  const RatingSquarePicker({
    super.key,
    required this.value,
    required this.onSelect,
    this.compact = false,
    this.compactSize = 32,
    this.compactGap = 5,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = activeColor ?? c.accentPrimary;
    final selectedVal = value ?? 0;

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 1; i <= 5; i++)
            Padding(
              padding: EdgeInsets.only(right: i < 5 ? compactGap : 0),
              child: _SquareCell(
                number: i,
                selectedVal: selectedVal,
                accent: accent,
                compact: true,
                size: compactSize,
                onTap: () => onSelect(i),
              ),
            ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        for (var i = 1; i <= 5; i++) ...<Widget>[
          if (i > 1) const SizedBox(width: 8),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 54),
              child: AspectRatio(
                aspectRatio: 1,
                child: _SquareCell(
                  number: i,
                  selectedVal: selectedVal,
                  accent: accent,
                  compact: false,
                  onTap: () => onSelect(i),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SquareCell extends StatefulWidget {
  final int number;
  final int selectedVal;
  final Color accent;
  final bool compact;
  final double? size;
  final VoidCallback onTap;

  const _SquareCell({
    required this.number,
    required this.selectedVal,
    required this.accent,
    required this.compact,
    required this.onTap,
    this.size,
  });

  @override
  State<_SquareCell> createState() => _SquareCellState();
}

class _SquareCellState extends State<_SquareCell> {
  bool _focused = false;

  void _trigger() {
    if (PlatformInfo.isMobile) {
      HapticFeedback.lightImpact();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isLit = widget.selectedVal > 0 && widget.number <= widget.selectedVal;
    final isExact = widget.selectedVal == widget.number;

    final double fillAlpha = isExact
        ? (c.isLight ? 0.90 : 0.86)
        : (c.isLight
            ? (0.08 + 0.04 * widget.number).clamp(0.08, 0.24)
            : (0.10 + 0.045 * widget.number).clamp(0.10, 0.28));
    final Color bg = isLit
        ? Color.alphaBlend(
            widget.accent.withValues(alpha: fillAlpha),
            c.isLight ? c.bgCanvas : c.bgSurface1,
          )
        : c.controlSurface;
    final Color border = _focused
        ? c.accentPrimary
        : (isLit
            ? widget.accent.withValues(alpha: isExact ? 0.9 : 0.36)
            : c.borderSubtle);
    final Color textColor = isExact
        ? c.accentForeground
        : (isLit ? _bestContrastInk(bg, c.textPrimary) : c.textSecondary);

    return Semantics(
      button: true,
      selected: isExact,
      label: 'Оценка ${widget.number} из 5',
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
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
              _trigger();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _trigger,
          child: AnimatedContainer(
            duration: AppSpacing.anim(context),
            curve: AppSpacing.animCurve,
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.compact ? 8 : 10),
              border: Border.all(
                color: border,
                width: (_focused || isExact) ? 1.5 : 1,
              ),
            ),
            child: Text(
              '${widget.number}',
              style: AppTypography.tabular(
                TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: widget.compact ? 13.5 : 16.0,
                  fontWeight: isLit ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _bestContrastInk(Color bg, Color primaryText) {
  double ratio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    final hi = math.max(l1, l2);
    final lo = math.min(l1, l2);
    return (hi + 0.05) / (lo + 0.05);
  }

  return ratio(Colors.white, bg) >= ratio(primaryText, bg)
      ? Colors.white
      : primaryText;
}
