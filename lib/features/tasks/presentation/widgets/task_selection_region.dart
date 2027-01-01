import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../data/db/app_database.dart';
import '../../../../platform/platform_info.dart';
import '../tasks_providers.dart';

/// Unified selection wrapper for Today, List, Table, and Kanban task items (§2).
///
/// Separates inspecting ([onOpenDetail]), bulk selecting (Ctrl/Cmd+Click,
/// Shift+Click, hover checkbox, mobile long-press), and normal child controls
/// (completion circles, inline pickers, drag grips).
class TaskSelectionRegion extends ConsumerStatefulWidget {
  final Task task;
  final Widget child;
  final VoidCallback onOpenDetail;
  final bool isSelectedVisual;
  final double borderRadius;
  final bool reserveGutterDesktop;
  final bool showMobileLeadingSlot;

  const TaskSelectionRegion({
    super.key,
    required this.task,
    required this.child,
    required this.onOpenDetail,
    this.isSelectedVisual = false,
    this.borderRadius = 8,
    this.reserveGutterDesktop = true,
    this.showMobileLeadingSlot = true,
  });

  /// Returns `true` if an ancestor [TaskSelectionRegion] is currently in active
  /// selection mode, letting child controls suppress taps or double-taps.
  static bool isSelectionActiveOf(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<_TaskSelectionScope>();
    return scope?.isSelectionActive ?? false;
  }

  @override
  ConsumerState<TaskSelectionRegion> createState() =>
      _TaskSelectionRegionState();
}

class _TaskSelectionScope extends InheritedWidget {
  final bool isSelectionActive;

  const _TaskSelectionScope({
    required this.isSelectionActive,
    required super.child,
  });

  @override
  bool updateShouldNotify(_TaskSelectionScope oldWidget) =>
      isSelectionActive != oldWidget.isSelectionActive;
}

class _TaskSelectionRegionState extends ConsumerState<TaskSelectionRegion> {
  bool _hovered = false;
  bool _focused = false;
  bool _modifierHeld = false;

  @override
  void initState() {
    super.initState();
    _modifierHeld = _readModifiers();
    HardwareKeyboard.instance.addHandler(_onHardwareKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onHardwareKeyEvent);
    super.dispose();
  }

  bool _onHardwareKeyEvent(KeyEvent event) {
    final next = _readModifiers();
    if (next != _modifierHeld && mounted) {
      setState(() => _modifierHeld = next);
    }
    return false;
  }

  bool _readModifiers() {
    final kb = HardwareKeyboard.instance;
    return kb.isControlPressed || kb.isMetaPressed || kb.isShiftPressed;
  }

  bool _isCtrlOrMeta() {
    final kb = HardwareKeyboard.instance;
    return kb.isControlPressed || kb.isMetaPressed;
  }

  bool _isShift() => HardwareKeyboard.instance.isShiftPressed;

  void _handleSelectionOrOpen({bool forceToggle = false}) {
    final controller = ref.read(taskSelectionControllerProvider.notifier);
    final selState = ref.read(taskSelectionControllerProvider);
    final task = widget.task;

    if (selState.isFrozen) return;

    // Events stay outside bulk task-only selection (§2).
    if (task.isEvent) {
      if (!selState.isActive && !forceToggle) {
        widget.onOpenDetail();
      }
      return;
    }

    if (forceToggle) {
      if (_isShift()) {
        controller.selectRange(task.id, additive: _isCtrlOrMeta());
      } else {
        controller.toggle(task.id);
      }
      return;
    }

    final ctrlOrMeta = _isCtrlOrMeta();
    final shift = _isShift();

    if (ctrlOrMeta && shift) {
      controller.selectRange(task.id, additive: true);
    } else if (shift) {
      controller.selectRange(task.id, additive: false);
    } else if (ctrlOrMeta) {
      controller.toggle(task.id);
    } else if (selState.isActive) {
      controller.toggle(task.id);
    } else {
      widget.onOpenDetail();
    }
  }

  void _handleLongPress() {
    final selState = ref.read(taskSelectionControllerProvider);
    if (selState.isFrozen || widget.task.isEvent) return;
    final controller = ref.read(taskSelectionControllerProvider.notifier);
    if (!selState.isActive) {
      HapticFeedback.lightImpact();
      controller.selectOnly(widget.task.id);
    } else {
      HapticFeedback.lightImpact();
      controller.toggle(widget.task.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final selState = ref.watch(taskSelectionControllerProvider);
    final isSelectionActive = selState.isActive;
    final isRowSelected =
        !widget.task.isEvent && selState.isSelected(widget.task.id);
    final isMobileLayout =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final isTouch = PlatformInfo.isMobile || isMobileLayout;

    final showDesktopMarker = !isTouch &&
        !widget.task.isEvent &&
        (_hovered || _focused || isSelectionActive || isRowSelected);
    final showMobileSlot =
        isTouch && isSelectionActive && widget.showMobileLeadingSlot;

    // Visual surface separation (§2):
    // - Bulk-selected: activeFill + 1px accentPrimary (or 2px textPrimary focus ring)
    // - Inspected-only: selectedSurface + borderStrong (no checkbox fill)
    final Color bg;
    final Border? border;
    if (isRowSelected) {
      bg = c.activeFill;
      border = Border.all(
        color: _focused ? c.textPrimary : c.accentPrimary,
        width: _focused ? 2 : 1,
      );
    } else if (widget.isSelectedVisual && !isSelectionActive) {
      bg = c.selectedSurface;
      border = Border.all(
        color: _focused ? c.accentPrimary : c.borderStrong,
        width: _focused ? 1.5 : 1,
      );
    } else {
      bg = Colors.transparent;
      border = _focused
          ? Border.all(color: c.accentPrimary, width: 1.5)
          : null;
    }

    final shouldAbsorbChild =
        !widget.task.isEvent &&
        (isSelectionActive || (!isTouch && _modifierHeld));

    Widget contentRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (!isTouch && (widget.reserveGutterDesktop || showDesktopMarker))
          SizedBox(
            width: 32,
            height: 32,
            child: showDesktopMarker
                ? _SelectionCheckBox(
                    selected: isRowSelected,
                    onTap: () => _handleSelectionOrOpen(forceToggle: true),
                    tooltip: isRowSelected
                        ? 'Снять выбор с «${widget.task.title}»'
                        : 'Выбрать «${widget.task.title}»',
                  )
                : null,
          ),
        if (showMobileSlot)
          SizedBox(
            width: AppSpacing.touchTargetMobile,
            height: AppSpacing.touchTargetMobile,
            child: widget.task.isEvent
                ? null
                : _SelectionCheckBox(
                    selected: isRowSelected,
                    onTap: () => _handleSelectionOrOpen(forceToggle: true),
                    tooltip: isRowSelected
                        ? 'Снять выбор с «${widget.task.title}»'
                        : 'Выбрать «${widget.task.title}»',
                  ),
          ),
        Expanded(
          child: AbsorbPointer(
            absorbing: shouldAbsorbChild,
            child: widget.child,
          ),
        ),
      ],
    );

    // Ensure selected text defaults to high-contrast textPrimary (§2 contrast guard).
    if (isRowSelected) {
      contentRow = DefaultTextStyle.merge(
        style: TextStyle(color: c.textPrimary),
        child: contentRow,
      );
    }

    final radius = BorderRadius.circular(widget.borderRadius);

    return _TaskSelectionScope(
      isSelectionActive: isSelectionActive,
      child: Semantics(
        selected: isRowSelected || widget.isSelectedVisual,
        checked: isSelectionActive && !widget.task.isEvent
            ? isRowSelected
            : null,
        customSemanticsActions: widget.task.isEvent || selState.isFrozen
            ? null
            : <CustomSemanticsAction, VoidCallback>{
                CustomSemanticsAction(
                  label: isRowSelected ? 'Снять выбор' : 'Выбрать',
                ): () => ref
                    .read(taskSelectionControllerProvider.notifier)
                    .toggle(widget.task.id),
              },
        child: MouseRegion(
          onEnter: (_) {
            if (!_hovered) setState(() => _hovered = true);
          },
          onExit: (_) {
            if (_hovered) setState(() => _hovered = false);
          },
          child: FocusableActionDetector(
            onShowFocusHighlight: (v) {
              if (_focused != v) {
                setState(() => _focused = v);
                if (v) {
                  ref
                      .read(taskSelectionControllerProvider.notifier)
                      .setFocus(widget.task.id);
                }
              }
            },
            shortcuts: <ShortcutActivator, Intent>{
              const SingleActivator(LogicalKeyboardKey.space, control: true):
                  const _ToggleSelectIntent(),
              const SingleActivator(LogicalKeyboardKey.space, meta: true):
                  const _ToggleSelectIntent(),
            },
            actions: <Type, Action<Intent>>{
              _ToggleSelectIntent: CallbackAction<_ToggleSelectIntent>(
                onInvoke: (_) {
                  if (!widget.task.isEvent) {
                    _handleSelectionOrOpen(forceToggle: true);
                  }
                  return null;
                },
              ),
            },
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: (_) {
                final mod = _readModifiers();
                if (mod != _modifierHeld && mounted) {
                  setState(() => _modifierHeld = mod);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: shouldAbsorbChild ? () => _handleSelectionOrOpen() : null,
                onLongPress:
                    isTouch && !widget.task.isEvent ? _handleLongPress : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: radius,
                    border: border,
                  ),
                  child: contentRow,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleSelectIntent extends Intent {
  const _ToggleSelectIntent();
}

class _SelectionCheckBox extends StatefulWidget {
  final bool selected;
  final VoidCallback onTap;
  final String tooltip;

  const _SelectionCheckBox({
    required this.selected,
    required this.onTap,
    required this.tooltip,
  });

  @override
  State<_SelectionCheckBox> createState() => _SelectionCheckBoxState();
}

class _SelectionCheckBoxState extends State<_SelectionCheckBox> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      checked: widget.selected,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: Center(
              child: AnimatedContainer(
                duration: AppSpacing.anim(context),
                curve: AppSpacing.animCurve,
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: widget.selected
                      ? c.accentPrimary
                      : (_hovered ? c.hoverFill : Colors.transparent),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: widget.selected
                        ? c.accentPrimary
                        : (_hovered ? c.textPrimary : c.borderStrong),
                    width: 1.4,
                  ),
                ),
                child: widget.selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: c.accentForeground,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
