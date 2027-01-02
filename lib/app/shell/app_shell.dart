import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/date/local_date.dart';
import '../../core/widgets/app_button.dart';
import '../../features/goals/presentation/goals_providers.dart';
import '../../features/habits/presentation/habits_providers.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/task_detail_panel.dart';
import '../../platform/updates/update_providers.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../state/ui_prefs_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'command_palette.dart';
import 'desktop_sidebar.dart';
import 'mobile_bottom_nav.dart';
import 'mobile_drawer.dart';
import 'quick_capture_dialog.dart';
import 'window_title_bar.dart';

/// Global navigator/shell actions so desktop tray/hotkey & widget deep-links
/// can open Quick Capture or navigate from outside widget trees.
class AppShellActions {
  VoidCallback? openQuickCapture;
  void Function({CaptureContext? initialContext, String? initialText})?
      openQuickCaptureWithContext;
  VoidCallback? openCommandPalette;
  ValueChanged<int>? selectBranch;
  VoidCallback? returnToLastMainBranch;
}

final appShellActionsProvider = Provider<AppShellActions>((ref) {
  return AppShellActions();
});

/// Adaptive navigation shell: collapsible sidebar on desktop (>= 840px),
/// bottom navigation + drawer on mobile (< 840px), plus `Ctrl+K` Command Palette
/// and keyboard shortcuts.
class AppShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _sidebarCollapsed = false;
  bool _mobileDrawerOpen = false;
  int _lastMainBranch = 0;
  bool _gChordPending = false;
  Timer? _gChordTimer;
  final FocusNode _shortcutFocusNode = FocusNode(
    debugLabel: 'AppShellShortcuts',
  );
  final GlobalKey<ScaffoldState> _mobileScaffoldKey = GlobalKey<ScaffoldState>(
    debugLabel: 'MobileAppScaffold',
  );
  double? _mobileSwipeDelta;
  late final AppShellActions _actions;

  @override
  void initState() {
    super.initState();
    _sidebarCollapsed = ref.read(initialUiPrefsProvider).sidebarCollapsed;
    _actions = ref.read(appShellActionsProvider);
    _actions.openQuickCapture = _openQuickCapture;
    _actions.openQuickCaptureWithContext = _openQuickCaptureWithContext;
    _actions.openCommandPalette = _openCommandPalette;
    _actions.selectBranch = _selectBranch;
    _actions.returnToLastMainBranch = () => _selectBranch(_lastMainBranch);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(appShellActiveBranchProvider.notifier)
            .setIndex(widget.navigationShell.currentIndex);
      }
    });
  }

  @override
  void dispose() {
    _gChordTimer?.cancel();
    _shortcutFocusNode.dispose();
    if (_actions.openQuickCapture == _openQuickCapture) {
      _actions.openQuickCapture = null;
      _actions.openQuickCaptureWithContext = null;
      _actions.openCommandPalette = null;
      _actions.selectBranch = null;
      _actions.returnToLastMainBranch = null;
    }
    super.dispose();
  }

  void _selectBranch(int index) {
    if (ref.read(fullWindowTaskIdProvider) != null) {
      ref.read(fullWindowTaskIdProvider.notifier).select(null);
    }
    ref.read(appShellActiveBranchProvider.notifier).setIndex(index);
    final isReselect = index == widget.navigationShell.currentIndex;
    if (index != DesktopSidebar.tasksBranchIndex) {
      final sel = ref.read(taskSelectionControllerProvider);
      if (sel.isActive && !sel.isFrozen) {
        ref.read(taskSelectionControllerProvider.notifier).clear();
      }
    }
    if (index != DesktopSidebar.settingsBranchIndex &&
        index != DesktopSidebar.archiveBranchIndex) {
      _lastMainBranch = index;
    }
    if (isReselect) {
      if (index == DesktopSidebar.tasksBranchIndex) {
        ref.read(tasksDateResetTickProvider.notifier).bump();
      } else if (index == 2) {
        ref.read(selectedWeekStartProvider.notifier).goToCurrentWeek();
      } else if (index == 4) {
        ref.read(selectedReviewAnchorProvider.notifier).resetToToday();
      }
    }
    ref.read(uiPrefsProvider.notifier).setLastBranchIndex(index);
    widget.navigationShell.goBranch(index, initialLocation: isReselect);
  }

  void _openCommandPalette() {
    if (!mounted) return;
    showCommandPalette(context, onSelectBranch: _selectBranch);
  }

  CaptureContext _defaultCaptureContext() {
    final currentBranch = widget.navigationShell.currentIndex;
    if (currentBranch == 0) {
      return CaptureContext(
        scheduledDate: LocalDate.today(),
        source: 'today',
      );
    }
    if (currentBranch == DesktopSidebar.tasksBranchIndex) {
      final scope = ref.read(taskListScopeProvider);
      switch (scope.kind) {
        case TaskScopeKind.area:
          return CaptureContext(
            areaId: scope.targetId,
            source: 'tasks_area_${scope.targetId}',
          );
        case TaskScopeKind.project:
          return CaptureContext(
            projectId: scope.targetId,
            source: 'tasks_project_${scope.targetId}',
          );
        case TaskScopeKind.upcoming:
          return CaptureContext(
            scheduledDate: LocalDate.today(),
            source: 'tasks_upcoming',
          );
        case TaskScopeKind.inbox:
          return const CaptureContext(source: 'tasks_inbox');
        case TaskScopeKind.all:
          return const CaptureContext(source: 'tasks_all');
      }
    }
    return CaptureContext(source: 'shell_$currentBranch');
  }

  void _openQuickCaptureWithContext({
    CaptureContext? initialContext,
    String? initialText,
  }) {
    if (!mounted) return;
    final selection = ref.read(taskSelectionControllerProvider);
    if (selection.isActive && !selection.isFrozen) {
      ref.read(taskSelectionControllerProvider.notifier).clear();
    }
    final ctx = initialContext ?? _defaultCaptureContext();
    openUnifiedQuickCapture(
      context,
      ref,
      initialContext: ctx,
      initialText: initialText,
    );
  }

  void _openQuickCapture() => _openQuickCaptureWithContext();

  bool _isTextInputFocused() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final hardware = HardwareKeyboard.instance;
    final ctrlOrMeta = hardware.isControlPressed || hardware.isMetaPressed;

    if (ctrlOrMeta && event.logicalKey == LogicalKeyboardKey.keyK) {
      _openCommandPalette();
      return KeyEventResult.handled;
    }
    if (ctrlOrMeta && event.logicalKey == LogicalKeyboardKey.keyN) {
      _openQuickCapture();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape &&
        ref.read(fullWindowTaskIdProvider) != null) {
      ref.read(fullWindowTaskIdProvider.notifier).select(null);
      return KeyEventResult.handled;
    }

    if (_isTextInputFocused() || ctrlOrMeta || hardware.isAltPressed) {
      return KeyEventResult.ignored;
    }

    // Two-key navigation chords: g -> t / z / h / s / g / a
    if (_gChordPending) {
      _gChordPending = false;
      _gChordTimer?.cancel();
      if (event.logicalKey == LogicalKeyboardKey.keyT) {
        _selectBranch(0);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyZ) {
        _selectBranch(1);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyH) {
        _selectBranch(2);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyS) {
        _selectBranch(3);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyG) {
        _selectBranch(4);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyA) {
        _selectBranch(DesktopSidebar.archiveBranchIndex);
        return KeyEventResult.handled;
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.keyG) {
      _gChordPending = true;
      _gChordTimer?.cancel();
      _gChordTimer = Timer(const Duration(milliseconds: 900), () {
        _gChordPending = false;
      });
      return KeyEventResult.handled;
    }

    // 1..4 switch Tasks view mode directly
    final viewMap = <LogicalKeyboardKey, TaskViewMode>{
      LogicalKeyboardKey.digit1: TaskViewMode.list,
      LogicalKeyboardKey.digit2: TaskViewMode.kanban,
      LogicalKeyboardKey.digit3: TaskViewMode.calendar,
      LogicalKeyboardKey.digit4: TaskViewMode.table,
    };
    final targetMode = viewMap[event.logicalKey];
    if (targetMode != null) {
      ref.read(taskViewModeProvider.notifier).setMode(targetMode);
      _selectBranch(1);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppSpacing.desktopBreakpoint;
    final useDesktopShell = isDesktop || WindowsDesktopService.isSupportedRuntime;
    final currentIndex = widget.navigationShell.currentIndex;
    final updateState = ref.watch(updateControllerProvider);
    final fullWindowTaskId = ref.watch(fullWindowTaskIdProvider);
    final inspectorPanelWidth =
        ref.watch(uiPrefsProvider.select((p) => p.inspectorPanelWidth));
    final isCompactDesktop = width <
        AppSpacing.sidebarWidth +
            inspectorPanelWidth +
            AppSpacing.minContentWidthWithInspector;
    final effectiveSidebarCollapsed = _sidebarCollapsed ||
        width < AppSpacing.desktopBreakpoint ||
        (fullWindowTaskId != null && isCompactDesktop);

    if (currentIndex != DesktopSidebar.settingsBranchIndex &&
        currentIndex != DesktopSidebar.archiveBranchIndex) {
      _lastMainBranch = currentIndex;
    }

    final Widget contentArea = Column(
      children: <Widget>[
        if (updateState.bannerVisible && updateState.release != null)
          _UpdateBanner(
            state: updateState,
            isDesktop: useDesktopShell,
            onUpdate: () => ref
                .read(updateControllerProvider.notifier)
                .downloadAndInstall(),
            onDismiss: () =>
                ref.read(updateControllerProvider.notifier).dismissBanner(),
          ),
        Expanded(
          child: useDesktopShell && fullWindowTaskId != null
              ? TaskDetailPanel(
                  taskId: fullWindowTaskId,
                  fullPage: true,
                  onClose: () =>
                      ref.read(fullWindowTaskIdProvider.notifier).select(null),
                )
              : widget.navigationShell,
        ),
      ],
    );

    final Widget shellBody;
    if (useDesktopShell) {
      shellBody = Scaffold(
        backgroundColor: c.bgCanvas,
        body: ColoredBox(
          color: c.bgSurface1,
          child: Column(
            children: <Widget>[
              if (WindowsDesktopService.isSupportedRuntime)
                WindowTitleBar(sidebarCollapsed: effectiveSidebarCollapsed),
              Expanded(
                child: Row(
                  children: <Widget>[
                    DesktopSidebar(
                      currentBranchIndex: currentIndex,
                      collapsed: effectiveSidebarCollapsed,
                      onSelectBranch: _selectBranch,
                      onToggleCollapse: () {
                        setState(() => _sidebarCollapsed = !_sidebarCollapsed);
                        ref
                            .read(uiPrefsProvider.notifier)
                            .setSidebarCollapsed(_sidebarCollapsed);
                      },
                      onOpenSettings: () =>
                          _selectBranch(DesktopSidebar.settingsBranchIndex),
                      onOpenArchive: () =>
                          _selectBranch(DesktopSidebar.archiveBranchIndex),
                      onOpenCommandPalette: _openCommandPalette,
                      onOpenQuickCapture: _openQuickCapture,
                    ),
                    Expanded(
                      child: ColoredBox(color: c.bgCanvas, child: contentArea),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final isSubPage = currentIndex == DesktopSidebar.settingsBranchIndex ||
          currentIndex == DesktopSidebar.archiveBranchIndex;
      final viewMode = ref.watch(taskViewModeProvider);
      final dynamicsActive = ref.watch(isDynamicsActiveProvider);
      final showQuickCaptureFab = !isSubPage &&
          !_mobileDrawerOpen &&
          fullWindowTaskId == null &&
          !dynamicsActive &&
          currentIndex == DesktopSidebar.tasksBranchIndex &&
          viewMode == TaskViewMode.calendar;
      final isHorizontalTaskBoard =
          currentIndex == DesktopSidebar.tasksBranchIndex &&
              (viewMode == TaskViewMode.kanban ||
                  viewMode == TaskViewMode.calendar);

      shellBody = PopScope(
        canPop: !isSubPage && !_mobileDrawerOpen && fullWindowTaskId == null,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_mobileDrawerOpen) {
            _mobileScaffoldKey.currentState?.closeDrawer();
            return;
          }
          if (fullWindowTaskId != null) {
            ref.read(fullWindowTaskIdProvider.notifier).select(null);
            return;
          }
          if (isSubPage) {
            _selectBranch(_lastMainBranch);
          }
        },
        child: Scaffold(
          key: _mobileScaffoldKey,
          backgroundColor: c.bgCanvas,
          onDrawerChanged: (isOpened) {
            if (_mobileDrawerOpen != isOpened) {
              setState(() => _mobileDrawerOpen = isOpened);
            }
          },
          // Keep system edge bezel small so child horizontal scrollers (tabs,
          // scope pills, area filters) always win touch drags first.
          drawerEdgeDragWidth: 24.0,
          drawer: MobileDrawer(
            onOpenSettings: () =>
                _selectBranch(DesktopSidebar.settingsBranchIndex),
            onOpenArchive: () =>
                _selectBranch(DesktopSidebar.archiveBranchIndex),
            onOpenCommandPalette: _openCommandPalette,
            onOpenQuickCapture: _openQuickCapture,
          ),
          body: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart:
                isHorizontalTaskBoard ? null : (_) => _mobileSwipeDelta = 0.0,
            onHorizontalDragUpdate: isHorizontalTaskBoard
                ? null
                : (details) {
                    if (_mobileSwipeDelta == null) return;
                    _mobileSwipeDelta = _mobileSwipeDelta! + details.delta.dx;
                    if (_mobileSwipeDelta! > 56.0) {
                      _mobileSwipeDelta = null;
                      _mobileScaffoldKey.currentState?.openDrawer();
                    } else if (_mobileSwipeDelta! < -24.0) {
                      _mobileSwipeDelta = null;
                    }
                  },
            onHorizontalDragEnd: isHorizontalTaskBoard
                ? null
                : (details) {
                    if (_mobileSwipeDelta != null &&
                        (details.primaryVelocity ?? 0) > 380) {
                      _mobileScaffoldKey.currentState?.openDrawer();
                    }
                    _mobileSwipeDelta = null;
                  },
            onHorizontalDragCancel: () => _mobileSwipeDelta = null,
            child: contentArea,
          ),
          floatingActionButton: !showQuickCaptureFab
              ? null
              : Semantics(
                  button: true,
                  label: 'Новая задача',
                  child: Tooltip(
                    message: 'Новая задача',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _openQuickCapture();
                      },
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: c.bgSurface2,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.accentPrimary.withValues(alpha: 0.65),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 24,
                          color: c.accentPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
          bottomNavigationBar: isSubPage
              ? null
              : MobileBottomNav(
                  currentBranchIndex: currentIndex,
                  onSelectBranch: _selectBranch,
                ),
        ),
      );
    }

    return Focus(
      focusNode: _shortcutFocusNode,
      onKeyEvent: _handleKeyEvent,
      child: shellBody,
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  final UpdateUiState state;
  final bool isDesktop;
  final VoidCallback onUpdate;
  final VoidCallback onDismiss;

  const _UpdateBanner({
    required this.state,
    required this.isDesktop,
    required this.onUpdate,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rel = state.release!;
    final isDownloading = state.phase == UpdateUiPhase.downloading;
    final pct = (state.progress * 100).round();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktop ? 20 : 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          c.accentPrimary.withValues(alpha: 0.12),
          c.bgSurface1,
        ),
        border: Border(
          bottom: BorderSide(
            color: c.accentPrimary.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: <Widget>[
            Icon(
              Icons.system_update_alt_rounded,
              size: 16,
              color: c.accentPrimary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isDownloading
                    ? 'Загрузка обновления v${rel.version}: $pct%'
                    : 'Доступно обновление v${rel.version}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.meta(
                  c,
                ).copyWith(color: c.textPrimary, fontWeight: FontWeight.w500),
              ),
            ),
            if (!isDownloading) ...<Widget>[
              AppButton(
                label: 'Обновить',
                variant: AppButtonVariant.primary,
                size: AppButtonSize.sm,
                onPressed: onUpdate,
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, size: 16, color: c.textMuted),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
