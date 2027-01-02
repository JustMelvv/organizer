import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/ui_prefs_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Wraps a right-hand side inspector panel (e.g. `TaskDetailPanel`) with a
/// smooth vertical drag-to-resize handle on its left edge.
///
/// - Dragging left widens the panel; dragging right narrows it.
/// - Width is clamped to `[minWidth, min(maxWidth, availableWidth - minContentWidth)]`
///   so the main workspace never collapses or overflows.
/// - Double-clicking the handle resets width to [defaultWidth].
/// - Persists the chosen width to [uiPrefsProvider] on drag end / reset.
class ResizableInspectorPanel extends ConsumerStatefulWidget {
  static const Key handleKey = ValueKey<String>('inspector_resize_handle');
  static const double handleHitWidth = 8.0;

  final double availableWidth;
  final Widget child;
  final double minWidth;
  final double maxWidth;
  final double defaultWidth;
  final double minContentWidth;

  const ResizableInspectorPanel({
    super.key,
    required this.availableWidth,
    required this.child,
    this.minWidth = UiPrefsState.minInspectorPanelWidth,
    this.maxWidth = UiPrefsState.maxInspectorPanelWidth,
    this.defaultWidth = UiPrefsState.defaultInspectorPanelWidth,
    this.minContentWidth = AppSpacing.minContentWidthWithInspector,
  });

  /// Computes the safe rendered width for the side inspector given the
  /// user's preferred width and the parent layout's available width.
  static double computeEffectiveWidth({
    required double preferredWidth,
    required double availableWidth,
    double minWidth = UiPrefsState.minInspectorPanelWidth,
    double maxWidth = UiPrefsState.maxInspectorPanelWidth,
    double minContentWidth = AppSpacing.minContentWidthWithInspector,
  }) {
    final safePreferred = preferredWidth.isFinite
        ? preferredWidth
        : UiPrefsState.defaultInspectorPanelWidth;
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return safePreferred.clamp(minWidth, maxWidth).toDouble();
    }
    final maxByViewport = math.min(maxWidth, availableWidth - minContentWidth);
    if (maxByViewport <= 0) {
      return math.min(minWidth, availableWidth).clamp(0.0, availableWidth).toDouble();
    }
    if (maxByViewport < minWidth) {
      return maxByViewport;
    }
    return safePreferred.clamp(minWidth, maxByViewport).toDouble();
  }

  @override
  ConsumerState<ResizableInspectorPanel> createState() =>
      _ResizableInspectorPanelState();
}

class _ResizableInspectorPanelState
    extends ConsumerState<ResizableInspectorPanel> {
  bool _isHovered = false;
  bool _isDragging = false;
  double? _dragWidth;

  void _handleDragStart(DragStartDetails details, double currentWidth) {
    setState(() {
      _isDragging = true;
      _dragWidth = currentWidth;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details, double currentWidth) {
    final base = _dragWidth ?? currentWidth;
    final next = ResizableInspectorPanel.computeEffectiveWidth(
      preferredWidth: base - details.delta.dx,
      availableWidth: widget.availableWidth,
      minWidth: widget.minWidth,
      maxWidth: widget.maxWidth,
      minContentWidth: widget.minContentWidth,
    );
    if (_dragWidth == next) return;
    setState(() => _dragWidth = next);
  }

  void _commitDrag() {
    final finalWidth = _dragWidth;
    setState(() {
      _isDragging = false;
      _dragWidth = null;
    });
    if (finalWidth != null) {
      ref.read(uiPrefsProvider.notifier).setInspectorPanelWidth(finalWidth);
    }
  }

  void _resetWidth() {
    setState(() {
      _isDragging = false;
      _dragWidth = null;
    });
    ref
        .read(uiPrefsProvider.notifier)
        .setInspectorPanelWidth(widget.defaultWidth);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final persistedWidth = ref.watch(
      uiPrefsProvider.select((p) => p.inspectorPanelWidth),
    );
    final effectiveWidth = ResizableInspectorPanel.computeEffectiveWidth(
      preferredWidth: _dragWidth ?? persistedWidth,
      availableWidth: widget.availableWidth,
      minWidth: widget.minWidth,
      maxWidth: widget.maxWidth,
      minContentWidth: widget.minContentWidth,
    );
    final isActive = _isHovered || _isDragging;

    return SizedBox(
      width: effectiveWidth,
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          widget.child,
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: ResizableInspectorPanel.handleHitWidth,
            child: Semantics(
              label: 'Изменить ширину панели задачи',
              hint: 'Перетащите для изменения ширины, двойной клик сбрасывает',
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeLeftRight,
                onEnter: (_) => setState(() => _isHovered = true),
                onExit: (_) => setState(() => _isHovered = false),
                child: GestureDetector(
                  key: ResizableInspectorPanel.handleKey,
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onHorizontalDragStart: (d) =>
                      _handleDragStart(d, effectiveWidth),
                  onHorizontalDragUpdate: (d) =>
                      _handleDragUpdate(d, effectiveWidth),
                  onHorizontalDragEnd: (_) => _commitDrag(),
                  onHorizontalDragCancel: _commitDrag,
                  onDoubleTap: _resetWidth,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: AppSpacing.anim(context),
                      curve: AppSpacing.animCurve,
                      width: isActive ? 2.0 : 1.0,
                      height: double.infinity,
                      color: isActive
                          ? c.accentPrimary.withValues(
                              alpha: _isDragging ? 0.9 : 0.5,
                            )
                          : Colors.transparent,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
