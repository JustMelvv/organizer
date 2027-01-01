import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/sync/sync_providers.dart';
import '../../../habits/presentation/habits_providers.dart';
import '../../../multiwork/multiwork_models.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../data/task_repository.dart';
import '../../domain/mixed_value_model.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../views/task_view_shared.dart';
import 'task_detail_panel.dart';

/// Result returned from [showMixedOverwriteConfirmDialog].
class MixedOverwriteDecision {
  final bool confirmed;
  final bool dontShowAgain;

  const MixedOverwriteDecision({
    required this.confirmed,
    this.dontShowAgain = false,
  });
}

/// Confirmation dialog shown before staging an overwrite of a mixed bulk field (§2).
///
/// The caller MUST persist [MixedOverwriteDecision.dontShowAgain] into
/// `mixedOverwritePrefsProvider` only after the bulk batch successfully applies.
Future<MixedOverwriteDecision> showMixedOverwriteConfirmDialog(
  BuildContext context, {
  required String fieldLabel,
  required int taskCount,
  String? extraNote,
}) async {
  var dontShow = false;
  final result = await showDialog<MixedOverwriteDecision>(
    context: context,
    builder: (ctx) {
      final c = ctx.colors;
      final isMobile =
          MediaQuery.sizeOf(ctx).width < AppSpacing.desktopBreakpoint;
      return StatefulBuilder(
        builder: (dialogCtx, setState) {
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Container(
                padding: EdgeInsets.all(isMobile ? 16 : 20),
                decoration: BoxDecoration(
                  color: c.cardSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                  border: Border.all(color: c.borderStrong, width: 1),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Изменить «$fieldLabel» для ${formatTasksCountRu(taskCount)}?',
                      style: AppTypography.tabular(
                        TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                          height: 1.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      extraNote ??
                          'Текущие значения различаются и будут перезаписаны.',
                      style: isMobile
                          ? AppTypography.bodyMobile(c)
                              .copyWith(color: c.textSecondary)
                          : AppTypography.bodyDesktop(c)
                              .copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusControl),
                      onTap: () => setState(() => dontShow = !dontShow),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: <Widget>[
                            AppCheckbox(
                              value: dontShow,
                              size: 16,
                              semanticLabel: 'Больше не показывать',
                              onChanged: (v) => setState(() => dontShow = v),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Больше не показывать',
                                style: AppTypography.meta(c).copyWith(
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        AppButton(
                          label: 'Отмена',
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.sm,
                          onPressed: () => safePopModalRoute(
                            dialogCtx,
                            const MixedOverwriteDecision(confirmed: false),
                          ),
                        ),
                        AppButton(
                          label: 'Применить',
                          variant: AppButtonVariant.primary,
                          size: AppButtonSize.sm,
                          onPressed: () => safePopModalRoute(
                            dialogCtx,
                            MixedOverwriteDecision(
                              confirmed: true,
                              dontShowAgain: dontShow,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  return result ?? const MixedOverwriteDecision(confirmed: false);
}

/// Tri-state checkbox matching §2:
/// - `none`: hollow `borderStrong`, `'ни у кого'`
/// - `some`: centered horizontal minus on `selectedSurface`, `'у части'`
/// - `all`: `accentPrimary` fill + check, `'у всех'`
class MixedChoice extends StatefulWidget {
  final TriToggleState state;
  final String label;
  final String? countSuffix;
  final String? spokenValue;
  final VoidCallback? onTap;
  final String? colorToken;

  const MixedChoice({
    super.key,
    required this.state,
    required this.label,
    required this.onTap,
    this.countSuffix,
    this.spokenValue,
    this.colorToken,
  });

  @override
  State<MixedChoice> createState() => _MixedChoiceState();
}

class _MixedChoiceState extends State<MixedChoice> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = widget.onTap != null;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hitHeight = isMobile ? AppSpacing.touchTargetMobile : 32.0;

    final Color boxBg;
    final Color boxBorder;
    final Widget? glyph;
    switch (widget.state) {
      case TriToggleState.none:
        boxBg = _hovered && enabled ? c.hoverFill : Colors.transparent;
        boxBorder = _focused && enabled
            ? c.accentPrimary
            : (_hovered && enabled ? c.textPrimary : c.borderStrong);
        glyph = null;
      case TriToggleState.some:
        boxBg = c.selectedSurface;
        boxBorder = _focused && enabled ? c.accentPrimary : c.borderStrong;
        glyph = Icon(
          Icons.remove_rounded,
          size: 12,
          color: c.textPrimary,
        );
      case TriToggleState.all:
        boxBg = c.accentPrimary;
        boxBorder = _focused && enabled ? c.textPrimary : c.accentPrimary;
        glyph = Icon(
          Icons.check_rounded,
          size: 12,
          color: c.accentForeground,
        );
    }

    return Semantics(
      checked: widget.state == TriToggleState.all,
      mixed: widget.state == TriToggleState.some,
      enabled: enabled,
      label: widget.label,
      value: widget.spokenValue ?? widget.state.spokenLabel,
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
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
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
            onTap: widget.onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: hitHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    AnimatedContainer(
                      duration: AppSpacing.anim(context),
                      curve: AppSpacing.animCurve,
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: boxBg,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: boxBorder,
                          width: _focused && enabled ? 1.8 : 1.4,
                        ),
                      ),
                      child: glyph,
                    ),
                    const SizedBox(width: 8),
                    if (widget.colorToken != null) ...<Widget>[
                      ColorDot(token: widget.colorToken, size: 6),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        style: AppTypography.meta(c).copyWith(
                          color: enabled ? c.textPrimary : c.textMuted,
                        ),
                      ),
                    ),
                    if (widget.countSuffix != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Text(
                        widget.countSuffix!,
                        style: AppTypography.meta(c).copyWith(
                          color: c.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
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

/// Bulk editing surface hosted inside the exact same inspector / full-page
/// shell as `TaskDetailPanel` (§2 & §3).
class BulkTaskEditor extends ConsumerStatefulWidget {
  final List<Task> tasks;
  final VoidCallback onClose;
  final VoidCallback? onApplied;
  final bool isFullPage;

  const BulkTaskEditor({
    super.key,
    required this.tasks,
    required this.onClose,
    this.onApplied,
    this.isFullPage = false,
  });

  @override
  ConsumerState<BulkTaskEditor> createState() => _BulkTaskEditorState();
}

class _BulkTaskEditorState extends ConsumerState<BulkTaskEditor> {
  late List<Task> _frozenTasks;
  TaskBulkSnapshot? _snapshot;
  TaskBulkFieldDraft _draft = TaskBulkFieldDraft.empty;

  /// Field keys where the user checked "Больше не показывать", committed
  /// ONLY after [TaskRepository.applyBulkUpdate] succeeds.
  final Set<String> _pendingSuppressKeys = <String>{};

  bool _showTimingExtras = false;
  bool _showOrgExtras = false;
  bool _remindersExpanded = false;
  bool _recurrenceExpanded = false;
  bool _tagsExpanded = false;
  bool _applying = false;
  String? _errorMessage;
  bool _hasConflict = false;

  @override
  void initState() {
    super.initState();
    _frozenTasks = List<Task>.from(widget.tasks);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(taskSelectionControllerProvider.notifier).setFrozen(true);
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _ensureSnapshot(
    List<Tag> allTags,
    Map<String, Set<String>> tagIdsByTask,
    LocalDate today,
    int autoUrgentDays,
  ) {
    _snapshot ??= TaskBulkSnapshot.fromTasks(
      _frozenTasks,
      allTags: allTags,
      tagIdsByTask: tagIdsByTask,
      today: today,
      autoUrgentDays: autoUrgentDays,
    );
  }

  void _refreshSnapshotFromLive() {
    final allTasks = ref.read(allTasksProvider).asData?.value ?? const <Task>[];
    final byId = <String, Task>{for (final t in allTasks) t.id: t};
    final refreshed = <Task>[
      for (final old in _frozenTasks)
        if (byId.containsKey(old.id)) byId[old.id]!,
    ];
    final allTags = ref.read(tagsProvider).asData?.value ?? const <Tag>[];
    final tagIdsByTask = ref.read(tagIdsByTaskProvider);
    final autoUrgentDays =
        ref.read(appSettingsProvider).asData?.value?.autoUrgentDays ?? 2;
    setState(() {
      _frozenTasks = refreshed;
      _snapshot = TaskBulkSnapshot.fromTasks(
        refreshed,
        allTags: allTags,
        tagIdsByTask: tagIdsByTask,
        today: LocalDate.today(),
        autoUrgentDays: autoUrgentDays,
      );
      _draft = TaskBulkFieldDraft.empty;
      _pendingSuppressKeys.clear();
      _hasConflict = false;
      _errorMessage = null;
    });
    if (refreshed.isEmpty) {
      _finishClose(clearSelection: true);
    }
  }

  Future<bool> _confirmMixedOverwrite({
    required String fieldKey,
    required String fieldLabel,
    required bool isMixed,
    String? extraNote,
  }) async {
    if (!isMixed) return true;
    final prefs = ref.read(mixedOverwritePrefsProvider);
    if (prefs.contains(fieldKey) || _pendingSuppressKeys.contains(fieldKey)) {
      return true;
    }
    final decision = await showMixedOverwriteConfirmDialog(
      context,
      fieldLabel: fieldLabel,
      taskCount: _frozenTasks.length,
      extraNote: extraNote,
    );
    if (!decision.confirmed) return false;
    if (decision.dontShowAgain) {
      _pendingSuppressKeys.add(fieldKey);
    }
    return true;
  }

  Future<void> _requestClose() async {
    if (_applying) return;
    if (_draft.hasChanges) {
      final discard = await _showDirtyDismissDialog();
      if (!discard || !mounted) return;
    }
    _finishClose(clearSelection: false);
  }

  Future<bool> _showDirtyDismissDialog() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final isMobile =
            MediaQuery.sizeOf(ctx).width < AppSpacing.desktopBreakpoint;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.all(isMobile ? 12 : 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Container(
              padding: EdgeInsets.all(isMobile ? 16 : 20),
              decoration: BoxDecoration(
                color: c.cardSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                border: Border.all(color: c.borderStrong, width: 1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Закрыть без сохранения?',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Несохранённые массовые изменения будут потеряны.',
                    style: AppTypography.bodyDesktop(c)
                        .copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      AppButton(
                        label: 'Остаться',
                        variant: AppButtonVariant.secondary,
                        size: AppButtonSize.sm,
                        onPressed: () => safePopModalRoute(ctx, false),
                      ),
                      AppButton(
                        label: 'Закрыть',
                        variant: AppButtonVariant.danger,
                        size: AppButtonSize.sm,
                        onPressed: () => safePopModalRoute(ctx, true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return res ?? false;
  }

  void _finishClose({required bool clearSelection}) {
    final sel = ref.read(taskSelectionControllerProvider.notifier);
    sel.setFrozen(false);
    if (clearSelection) {
      sel.clear();
    }
    widget.onClose();
  }

  Future<void> _applyDraft() async {
    final snap = _snapshot;
    if (_applying || !_draft.hasChanges || snap == null) return;
    if (_frozenTasks.isEmpty) {
      _finishClose(clearSelection: true);
      return;
    }

    setState(() {
      _applying = true;
      _errorMessage = null;
      _hasConflict = false;
    });

    try {
      final repo = ref.read(taskRepositoryProvider);
      final singleProjId = snap.singleProjectId;
      final access = ref.read(projectAccessEvaluatorProvider(singleProjId));
      final result = await repo.applyBulkUpdate(
        tasks: _frozenTasks,
        draft: _draft,
        expectedUpdatedAtByTaskId: snap.expectedUpdatedAtByTaskId,
        accessForProject: (pid) =>
            ref.read(projectAccessEvaluatorProvider(pid)),
        actorMemberId: access.currentMemberId,
        actorNickname: access.currentNickname,
        today: LocalDate.today(),
      );

      if (!mounted) return;

      if (result.hasConflicts) {
        setState(() {
          _hasConflict = true;
          _errorMessage = 'Данные изменились. Проверьте изменения перед сохранением.';
        });
        return;
      }

      if (result.hasErrors) {
        final firstErr = result.errorsByTaskId.values.first;
        setState(() {
          _errorMessage = firstErr;
        });
        return;
      }

      // Persist "Больше не показывать" flags ONLY after successful apply (§2).
      if (_pendingSuppressKeys.isNotEmpty) {
        final notifier = ref.read(mixedOverwritePrefsProvider.notifier);
        for (final key in _pendingSuppressKeys) {
          await notifier.suppress(key);
        }
        _pendingSuppressKeys.clear();
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Обновлено задач: ${result.updatedTaskIds.length}',
            style: AppTypography.tabular(
              TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 13),
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onApplied?.call();
      _finishClose(clearSelection: true);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Не удалось применить изменения: $e');
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Widget _mixedOrValueText(
    AppColors c, {
    required bool isMixed,
    required bool isDirty,
    required String text,
    bool muted = false,
  }) {
    if (isMixed && !isDirty) {
      return Text(
        'Разные значения',
        style: AppTypography.meta(c).copyWith(
          fontStyle: FontStyle.italic,
          color: c.textMuted,
        ),
      );
    }
    return Text(
      text,
      style: AppTypography.meta(c).copyWith(
        color: isDirty
            ? c.accentPrimary
            : (muted ? c.textSecondary : c.textPrimary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final sections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final tagIdsByTask = ref.watch(tagIdsByTaskProvider);
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final autoUrgentDays =
        ref.watch(appSettingsProvider).asData?.value?.autoUrgentDays ?? 2;
    final today = LocalDate.today();

    _ensureSnapshot(tags, tagIdsByTask, today, autoUrgentDays);
    final snap = _snapshot!;

    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;

    // Effective project ID (considering staged project change).
    final String? effectiveProjectId;
    final bool projectIsMixed;
    if (_draft.projectId.isSet) {
      effectiveProjectId = _draft.projectId.value;
      projectIsMixed = false;
    } else if (_draft.projectId.isClear) {
      effectiveProjectId = null;
      projectIsMixed = false;
    } else {
      effectiveProjectId = snap.singleProjectId;
      projectIsMixed = snap.projectId.isMixed;
    }

    final effectiveProject = effectiveProjectId != null
        ? projects.where((p) => p.id == effectiveProjectId).firstOrNull
        : null;
    final projectSections = effectiveProjectId == null
        ? const <Section>[]
        : sections.where((s) => s.projectId == effectiveProjectId).toList();

    // Check Multiwork homogeneity: render Команда only when ALL selected tasks
    // belong to the same Multiwork project (§2 & §3).
    final allSameMultiwork =
        !projectIsMixed && effectiveProject != null && effectiveProject.isMultiwork;
    final access = ref.watch(
      projectAccessEvaluatorProvider(allSameMultiwork ? effectiveProject.id : null),
    );
    final members = allSameMultiwork
        ? (ref.watch(projectMembersProvider(effectiveProject.id)).asData?.value ??
            const <ProjectMemberModel>[])
        : const <ProjectMemberModel>[];
    final activeMembers = members.where((m) => !m.isRemoved).toList();

    // Check edit permission across all frozen tasks.
    final canEditAll = _frozenTasks.every(
      (t) => ref.watch(projectAccessEvaluatorProvider(t.projectId)).canEdit,
    );
    final canAssignAll = allSameMultiwork && access.canAssign;

    String resolveMember(String? id) {
      if (id == null || id.isEmpty) return 'Не назначен';
      return members.where((m) => m.id == id).firstOrNull?.displayName ??
          'Бывший участник';
    }

    // --- Header ---
    final header = Container(
      constraints: BoxConstraints(minHeight: isMobile ? 56 : 48),
      padding: EdgeInsets.symmetric(
        horizontal: widget.isFullPage ? 24 : 16,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              'Редактирование · ${formatTasksCountRu(_frozenTasks.length)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.tabular(
                AppTypography.sectionTitle(c).copyWith(
                  color: c.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Закрыть',
            backgroundColor: Colors.transparent,
            borderColor: Colors.transparent,
            onPressed: _requestClose,
          ),
        ],
      ),
    );

    // --- Group 1: Сроки ---
    final schedDate = _draft.scheduledDate.isSet
        ? _draft.scheduledDate.value
        : (_draft.scheduledDate.isClear ? null : snap.scheduledDate.value);
    final schedTime = _draft.scheduledTime.isSet
        ? _draft.scheduledTime.value
        : (_draft.scheduledTime.isClear ? null : snap.scheduledTime.value);
    final deadDate = _draft.deadline.isSet
        ? _draft.deadline.value
        : (_draft.deadline.isClear ? null : snap.deadline.value);

    final statusDisplay = _draft.status.isSet
        ? _draft.status.value!.label
        : snap.status.displayLabel((s) => s.label);

    final remindersDirty = _draft.reminderOffsets.isDirty;
    final String remindersLabel;
    if (_draft.reminderOffsets.isClear) {
      remindersLabel = 'По умолчанию';
    } else if (_draft.reminderOffsets.isSet) {
      final list = _draft.reminderOffsets.value;
      remindersLabel = list == null
          ? 'По умолчанию'
          : TaskReminderHelper.formatSummary(list);
    } else if (snap.reminderOffsets.isMixed) {
      remindersLabel = 'Разные значения';
    } else {
      final list = snap.reminderOffsets.value;
      remindersLabel = list == null
          ? 'По умолчанию'
          : TaskReminderHelper.formatSummary(list);
    }

    final effectiveRecurrence = _draft.recurrenceJson.isSet
        ? RecurrenceRule.tryParse(_draft.recurrenceJson.value)
        : (_draft.recurrenceJson.isClear
            ? null
            : RecurrenceRule.tryParse(snap.recurrenceJson.value));

    final showRemindersRow =
        _remindersExpanded || _showTimingExtras || remindersDirty || snap.reminderOffsets.isMixed;
    final showRecurrenceRow =
        _recurrenceExpanded || _showTimingExtras || _draft.recurrenceJson.isDirty || snap.recurrenceJson.isMixed;

    final timingDisclosure = (!showRemindersRow || !showRecurrenceRow)
        ? 'Напоминания и повтор'
        : (_showTimingExtras ? 'Скрыть пустые' : null);

    final timingGroup = PropertyGroupModel(
      id: 'bulk_timing',
      title: 'Сроки',
      extraDisclosureLabel: timingDisclosure,
      showExtra: _showTimingExtras,
      onToggleExtra: timingDisclosure == null
          ? null
          : () => setState(() => _showTimingExtras = !_showTimingExtras),
      fields: <PropertyField>[
        PropertyField(
          keyId: 'status',
          label: 'Статус',
          icon: Icons.radio_button_checked_rounded,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: AppPopupMenuButton<TaskStatus>(
            enabled: canEditAll,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (s) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'status',
                fieldLabel: 'Статус',
                isMixed: snap.status.isMixed && !_draft.status.isDirty,
              );
              if (!ok) return;
              setState(() {
                _draft = _draft.copyWith(status: BulkFieldPatch.set(s));
              });
            },
            itemBuilder: (_) => <PopupMenuEntry<TaskStatus>>[
              for (final s in TaskStatus.values)
                PopupMenuItem<TaskStatus>(
                  value: s,
                  child: Text(s.label, style: AppTypography.bodyDesktop(c)),
                ),
            ],
            child: _mixedOrValueText(
              c,
              isMixed: snap.status.isMixed,
              isDirty: _draft.status.isDirty,
              text: statusDisplay,
            ),
          ),
        ),
        PropertyField(
          keyId: 'scheduledDate',
          label: 'План',
          icon: Icons.event_rounded,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: _BulkDateMenu(
            date: schedDate,
            today: today,
            isMixed: snap.scheduledDate.isMixed && !_draft.scheduledDate.isDirty,
            isDirty: _draft.scheduledDate.isDirty,
            enabled: canEditAll,
            onChoose: (choice) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'scheduledDate',
                fieldLabel: 'План',
                isMixed:
                    snap.scheduledDate.isMixed && !_draft.scheduledDate.isDirty,
              );
              if (!ok || !mounted) return;
              if (choice == 'today') {
                setState(
                  () => _draft = _draft.copyWith(
                    scheduledDate: BulkFieldPatch.set(today),
                  ),
                );
              } else if (choice == 'tomorrow') {
                setState(
                  () => _draft = _draft.copyWith(
                    scheduledDate: BulkFieldPatch.set(today.addDays(1)),
                  ),
                );
              } else if (choice == 'clear') {
                setState(
                  () => _draft = _draft.copyWith(
                    scheduledDate: const BulkFieldPatch.clear(),
                  ),
                );
              } else if (choice == 'pick') {
                final picked = await TaskViewHelpers.pickLocalDate(
                  this.context,
                  initialDate: schedDate ?? today,
                );
                if (picked != null && mounted) {
                  setState(
                    () => _draft = _draft.copyWith(
                      scheduledDate: BulkFieldPatch.set(picked),
                    ),
                  );
                }
              }
            },
          ),
        ),
        PropertyField(
          keyId: 'scheduledTime',
          label: 'Время',
          icon: Icons.access_time_rounded,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: AppPopupMenuButton<String>(
            enabled: canEditAll,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (choice) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'scheduledTime',
                fieldLabel: 'Время',
                isMixed:
                    snap.scheduledTime.isMixed && !_draft.scheduledTime.isDirty,
              );
              if (!ok || !mounted) return;
              if (choice == 'clear') {
                setState(
                  () => _draft = _draft.copyWith(
                    scheduledTime: const BulkFieldPatch.clear(),
                  ),
                );
              } else if (choice == 'pick') {
                final picked = await TaskViewHelpers.pickTimeString(
                  this.context,
                  initialTime: schedTime,
                );
                if (picked != null && mounted) {
                  setState(
                    () => _draft = _draft.copyWith(
                      scheduledTime: BulkFieldPatch.set(picked),
                    ),
                  );
                }
              } else {
                setState(
                  () => _draft = _draft.copyWith(
                    scheduledTime: BulkFieldPatch.set(choice),
                  ),
                );
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              for (final preset in const <String>[
                '09:00',
                '12:00',
                '15:00',
                '18:00',
              ])
                PopupMenuItem<String>(
                  value: preset,
                  child: Text(
                    preset,
                    style: AppTypography.tabular(AppTypography.bodyDesktop(c)),
                  ),
                ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'pick',
                child: Text(
                  'Выбрать время…',
                  style: AppTypography.bodyDesktop(c),
                ),
              ),
              PopupMenuItem<String>(
                value: 'clear',
                child: Text(
                  'Очистить',
                  style: AppTypography.bodyDesktop(c)
                      .copyWith(color: c.semanticDanger),
                ),
              ),
            ],
            child: _mixedOrValueText(
              c,
              isMixed: snap.scheduledTime.isMixed,
              isDirty: _draft.scheduledTime.isDirty,
              text: schedTime ?? '—',
              muted: schedTime == null,
            ),
          ),
        ),
        PropertyField(
          keyId: 'deadline',
          label: 'Дедлайн',
          icon: Icons.timer_rounded,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: _BulkDateMenu(
            date: deadDate,
            today: today,
            isMixed: snap.deadline.isMixed && !_draft.deadline.isDirty,
            isDirty: _draft.deadline.isDirty,
            enabled: canEditAll,
            onChoose: (choice) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'deadline',
                fieldLabel: 'Дедлайн',
                isMixed: snap.deadline.isMixed && !_draft.deadline.isDirty,
              );
              if (!ok || !mounted) return;
              if (choice == 'today') {
                setState(
                  () => _draft = _draft.copyWith(
                    deadline: BulkFieldPatch.set(today),
                  ),
                );
              } else if (choice == 'tomorrow') {
                setState(
                  () => _draft = _draft.copyWith(
                    deadline: BulkFieldPatch.set(today.addDays(1)),
                  ),
                );
              } else if (choice == 'clear') {
                setState(
                  () => _draft = _draft.copyWith(
                    deadline: const BulkFieldPatch.clear(),
                  ),
                );
              } else if (choice == 'pick') {
                final picked = await TaskViewHelpers.pickLocalDate(
                  this.context,
                  initialDate: deadDate ?? today,
                );
                if (picked != null && mounted) {
                  setState(
                    () => _draft = _draft.copyWith(
                      deadline: BulkFieldPatch.set(picked),
                    ),
                  );
                }
              }
            },
          ),
        ),
        PropertyField(
          keyId: 'reminders',
          label: 'Напоминания',
          icon: Icons.notifications_none_rounded,
          visible: showRemindersRow,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          expanded: _remindersExpanded,
          onTap: canEditAll
              ? () => setState(() => _remindersExpanded = !_remindersExpanded)
              : null,
          value: _mixedOrValueText(
            c,
            isMixed: snap.reminderOffsets.isMixed,
            isDirty: remindersDirty,
            text: remindersLabel,
          ),
          editor: Padding(
            padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                PropertyChoiceChip(
                  label: 'По умолчанию',
                  selected: _draft.reminderOffsets.isClear,
                  onTap: () async {
                    final ok = await _confirmMixedOverwrite(
                      fieldKey: 'reminderOffsetsJson',
                      fieldLabel: 'Напоминания',
                      isMixed: snap.reminderOffsets.isMixed && !remindersDirty,
                    );
                    if (!ok) return;
                    setState(
                      () => _draft = _draft.copyWith(
                        reminderOffsets: const BulkFieldPatch.clear(),
                      ),
                    );
                  },
                ),
                PropertyChoiceChip(
                  label: 'Выкл',
                  selected: _draft.reminderOffsets.isSet &&
                      (_draft.reminderOffsets.value?.isEmpty ?? false),
                  onTap: () async {
                    final ok = await _confirmMixedOverwrite(
                      fieldKey: 'reminderOffsetsJson',
                      fieldLabel: 'Напоминания',
                      isMixed: snap.reminderOffsets.isMixed && !remindersDirty,
                    );
                    if (!ok) return;
                    setState(
                      () => _draft = _draft.copyWith(
                        reminderOffsets: const BulkFieldPatch.set(<int>[]),
                      ),
                    );
                  },
                ),
                for (final offset in TaskReminderHelper.presets)
                  PropertyChoiceChip(
                    label: TaskReminderHelper.formatOffsetLabel(offset),
                    selected: _draft.reminderOffsets.isSet &&
                        (_draft.reminderOffsets.value?.contains(offset) ?? false),
                    onTap: () async {
                      final ok = await _confirmMixedOverwrite(
                        fieldKey: 'reminderOffsetsJson',
                        fieldLabel: 'Напоминания',
                        isMixed: snap.reminderOffsets.isMixed && !remindersDirty,
                      );
                      if (!ok) return;
                      final current = Set<int>.from(
                        _draft.reminderOffsets.isSet
                            ? (_draft.reminderOffsets.value ?? const <int>[])
                            : const <int>[],
                      );
                      if (!current.add(offset)) current.remove(offset);
                      final sorted = current.toList()..sort();
                      setState(
                        () => _draft = _draft.copyWith(
                          reminderOffsets: BulkFieldPatch.set(sorted),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        PropertyField(
          keyId: 'recurrence',
          label: 'Повтор',
          icon: Icons.repeat_rounded,
          visible: showRecurrenceRow,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          expanded: _recurrenceExpanded,
          onTap: canEditAll
              ? () =>
                  setState(() => _recurrenceExpanded = !_recurrenceExpanded)
              : null,
          value: _mixedOrValueText(
            c,
            isMixed: snap.recurrenceJson.isMixed,
            isDirty: _draft.recurrenceJson.isDirty,
            text: effectiveRecurrence?.formatRussian() ?? 'Нет',
            muted: effectiveRecurrence == null,
          ),
          editor: Padding(
            padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final option in <(String, RecurrenceRule?)>[
                  ('Нет', null),
                  (
                    'Ежедневно',
                    const RecurrenceRule(
                      mode: RecurrenceMode.calendar,
                      unit: RecurrenceUnit.daily,
                    ),
                  ),
                  (
                    'Еженедельно',
                    RecurrenceRule(
                      mode: RecurrenceMode.calendar,
                      unit: RecurrenceUnit.weekly,
                      weekdays: <int>[today.weekday],
                    ),
                  ),
                  (
                    'Ежемесячно',
                    RecurrenceRule(
                      mode: RecurrenceMode.calendar,
                      unit: RecurrenceUnit.monthly,
                      dayOfMonth: today.day,
                    ),
                  ),
                  (
                    'Ежегодно',
                    const RecurrenceRule(
                      mode: RecurrenceMode.calendar,
                      unit: RecurrenceUnit.yearly,
                    ),
                  ),
                ])
                  PropertyChoiceChip(
                    label: option.$1,
                    selected: option.$2 == null
                        ? _draft.recurrenceJson.isClear
                        : _draft.recurrenceJson.value ==
                            option.$2!.toJsonString(),
                    onTap: () async {
                      final ok = await _confirmMixedOverwrite(
                        fieldKey: 'recurrenceJson',
                        fieldLabel: 'Повтор',
                        isMixed: snap.recurrenceJson.isMixed &&
                            !_draft.recurrenceJson.isDirty,
                      );
                      if (!ok) return;
                      setState(
                        () => _draft = _draft.copyWith(
                          recurrenceJson: option.$2 == null
                              ? const BulkFieldPatch.clear()
                              : BulkFieldPatch.set(option.$2!.toJsonString()),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    // --- Group 2: Организация ---
    final effectiveSectionId = _draft.sectionId.isSet
        ? _draft.sectionId.value
        : (_draft.sectionId.isClear ? null : snap.sectionId.value);
    final effectiveSection = effectiveSectionId != null
        ? projectSections.where((s) => s.id == effectiveSectionId).firstOrNull
        : null;

    final effectiveAreaId = _draft.areaId.isSet
        ? _draft.areaId.value
        : (_draft.areaId.isClear ? null : snap.areaId.value);
    final effectiveArea = effectiveAreaId != null
        ? areas.where((a) => a.id == effectiveAreaId).firstOrNull
        : null;

    final effectiveHabitId = _draft.linkedHabitId.isSet
        ? _draft.linkedHabitId.value
        : (_draft.linkedHabitId.isClear ? null : snap.linkedHabitId.value);
    final effectiveHabit = effectiveHabitId != null
        ? habits.where((h) => h.id == effectiveHabitId).firstOrNull
        : null;

    // Effective tri-states for priority flags.
    final importantState = _draft.isImportant.isSet
        ? (_draft.isImportant.value! ? TriToggleState.all : TriToggleState.none)
        : snap.importantTriState;
    final urgentState = _draft.isUrgent.isSet
        ? (_draft.isUrgent.value! ? TriToggleState.all : TriToggleState.none)
        : snap.urgentTriState;

    final showHabitRow = _showOrgExtras ||
        _draft.linkedHabitId.isDirty ||
        snap.linkedHabitId.isMixed ||
        effectiveHabit != null;

    final orgGroup = PropertyGroupModel(
      id: 'bulk_org',
      title: 'Организация',
      extraDisclosureLabel: !showHabitRow
          ? 'Связанная привычка'
          : (_showOrgExtras ? 'Скрыть пустые' : null),
      showExtra: _showOrgExtras,
      onToggleExtra: () => setState(() => _showOrgExtras = !_showOrgExtras),
      fields: <PropertyField>[
        PropertyField(
          keyId: 'project',
          label: 'Проект',
          icon: Icons.folder_outlined,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: AppPopupMenuButton<String>(
            enabled: canEditAll,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) async {
              final hasCollateralSection =
                  snap.sectionId.isMixed || snap.sectionId.value != null;
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'projectId',
                fieldLabel: 'Проект',
                isMixed: snap.projectId.isMixed && !_draft.projectId.isDirty,
                extraNote: hasCollateralSection
                    ? 'Текущие значения проекта и секции будут обновлены.'
                    : null,
              );
              if (!ok) return;
              setState(() {
                if (val == 'none') {
                  _draft = _draft.copyWith(
                    projectId: const BulkFieldPatch.clear(),
                    sectionId: const BulkFieldPatch.clear(),
                  );
                } else {
                  _draft = _draft.copyWith(
                    projectId: BulkFieldPatch.set(val),
                    sectionId: const BulkFieldPatch.clear(),
                  );
                }
              });
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'none',
                child: Text('Без проекта', style: AppTypography.bodyDesktop(c)),
              ),
              for (final pr in projects)
                PopupMenuItem<String>(
                  value: pr.id,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ColorDot(token: pr.colorToken, size: 6),
                      const SizedBox(width: 8),
                      Text(pr.name, style: AppTypography.bodyDesktop(c)),
                    ],
                  ),
                ),
            ],
            child: _mixedOrValueText(
              c,
              isMixed: projectIsMixed,
              isDirty: _draft.projectId.isDirty,
              text: effectiveProject?.name ?? 'Без проекта',
              muted: effectiveProject == null,
            ),
          ),
        ),
        PropertyField(
          keyId: 'section',
          label: 'Секция',
          icon: Icons.view_stream_outlined,
          readOnly: !canEditAll || effectiveProject == null || projectIsMixed,
          showChevron:
              canEditAll && effectiveProject != null && !projectIsMixed,
          value: (effectiveProject == null || projectIsMixed)
              ? Text(
                  'Сначала выберите один проект',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                )
              : AppPopupMenuButton<String>(
                  enabled: canEditAll,
                  color: c.cardSurface,
                  padding: EdgeInsets.zero,
                  onSelected: (val) async {
                    final ok = await _confirmMixedOverwrite(
                      fieldKey: 'sectionId',
                      fieldLabel: 'Секция',
                      isMixed:
                          snap.sectionId.isMixed && !_draft.sectionId.isDirty,
                    );
                    if (!ok) return;
                    setState(() {
                      _draft = _draft.copyWith(
                        sectionId: val == 'none'
                            ? const BulkFieldPatch.clear()
                            : BulkFieldPatch.set(val),
                      );
                    });
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'none',
                      child: Text(
                        'Без секции',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ),
                    for (final sec in projectSections)
                      PopupMenuItem<String>(
                        value: sec.id,
                        child: Text(
                          sec.name,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                  ],
                  child: _mixedOrValueText(
                    c,
                    isMixed: snap.sectionId.isMixed && !_draft.projectId.isDirty,
                    isDirty: _draft.sectionId.isDirty,
                    text: effectiveSection?.name ?? 'Без секции',
                    muted: effectiveSection == null,
                  ),
                ),
        ),
        PropertyField(
          keyId: 'area',
          label: 'Сфера',
          icon: Icons.workspaces_outlined,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: AppPopupMenuButton<String>(
            enabled: canEditAll,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'areaId',
                fieldLabel: 'Сфера',
                isMixed: snap.areaId.isMixed && !_draft.areaId.isDirty,
              );
              if (!ok) return;
              setState(() {
                _draft = _draft.copyWith(
                  areaId: val == 'none'
                      ? const BulkFieldPatch.clear()
                      : BulkFieldPatch.set(val),
                );
              });
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'none',
                child: Text('Без сферы', style: AppTypography.bodyDesktop(c)),
              ),
              for (final a in areas)
                PopupMenuItem<String>(
                  value: a.id,
                  child: Text(a.name, style: AppTypography.bodyDesktop(c)),
                ),
            ],
            child: _mixedOrValueText(
              c,
              isMixed: snap.areaId.isMixed,
              isDirty: _draft.areaId.isDirty,
              text: effectiveArea?.name ?? 'Без сферы',
              muted: effectiveArea == null,
            ),
          ),
        ),
        PropertyField(
          keyId: 'priority',
          label: 'Приоритет',
          icon: Icons.flag_outlined,
          readOnly: !canEditAll,
          value: Wrap(
            spacing: 12,
            runSpacing: 4,
            children: <Widget>[
              MixedChoice(
                state: importantState,
                label: 'Важно',
                onTap: canEditAll
                    ? () {
                        final next = importantState.nextOnTap == TriToggleState.all;
                        setState(
                          () => _draft = _draft.copyWith(
                            isImportant: BulkFieldPatch.set(next),
                          ),
                        );
                      }
                    : null,
              ),
              MixedChoice(
                state: urgentState,
                label: 'Срочно',
                onTap: canEditAll
                    ? () {
                        final next = urgentState.nextOnTap == TriToggleState.all;
                        setState(
                          () => _draft = _draft.copyWith(
                            isUrgent: BulkFieldPatch.set(next),
                          ),
                        );
                      }
                    : null,
              ),
            ],
          ),
        ),
        PropertyField(
          keyId: 'tags',
          label: 'Теги',
          icon: Icons.tag_rounded,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          expanded: _tagsExpanded,
          onTap: canEditAll
              ? () => setState(() => _tagsExpanded = !_tagsExpanded)
              : null,
          value: _draft.tagDeltas.isNotEmpty
              ? Text(
                  'Изменено: ${_draft.tagDeltas.length}',
                  style: AppTypography.meta(c).copyWith(color: c.accentPrimary),
                )
              : (snap.hasAnyTagDifferences
                  ? Text(
                      'Несколько',
                      style: AppTypography.meta(c).copyWith(
                        fontStyle: FontStyle.italic,
                        color: c.textMuted,
                      ),
                    )
                  : Text(
                      snap.tags
                          .where((t) => t.state == TriToggleState.all)
                          .map((t) => '#${t.name}')
                          .join(' ')
                          .ifEmpty('—'),
                      style: AppTypography.meta(c).copyWith(
                        color: c.textSecondary,
                      ),
                    )),
          editor: Padding(
            padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
            child: snap.tags.isEmpty
                ? Text(
                    'Нет тегов',
                    style: AppTypography.meta(c).copyWith(color: c.textMuted),
                  )
                : Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final ts in snap.tags)
                        _buildTagTriChoice(ts, canEditAll),
                    ],
                  ),
          ),
        ),
        PropertyField(
          keyId: 'linkedHabit',
          label: 'Связанная привычка',
          icon: Icons.loop_rounded,
          visible: showHabitRow,
          readOnly: !canEditAll,
          showChevron: canEditAll,
          value: AppPopupMenuButton<String>(
            enabled: canEditAll,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) async {
              final ok = await _confirmMixedOverwrite(
                fieldKey: 'linkedHabitId',
                fieldLabel: 'Связанная привычка',
                isMixed: snap.linkedHabitId.isMixed &&
                    !_draft.linkedHabitId.isDirty,
              );
              if (!ok) return;
              setState(() {
                _draft = _draft.copyWith(
                  linkedHabitId: val == 'none'
                      ? const BulkFieldPatch.clear()
                      : BulkFieldPatch.set(val),
                );
              });
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'none',
                child: Text('Не связана', style: AppTypography.bodyDesktop(c)),
              ),
              for (final h in habits)
                PopupMenuItem<String>(
                  value: h.id,
                  child: Text(h.name, style: AppTypography.bodyDesktop(c)),
                ),
            ],
            child: _mixedOrValueText(
              c,
              isMixed: snap.linkedHabitId.isMixed,
              isDirty: _draft.linkedHabitId.isDirty,
              text: effectiveHabit?.name ?? 'Не связана',
              muted: effectiveHabit == null,
            ),
          ),
        ),
      ],
    );

    // --- Group 3: Команда (only when all belong to the same Multiwork project) ---
    final effectiveAssigneeId = _draft.assigneeMemberId.isSet
        ? _draft.assigneeMemberId.value
        : (_draft.assigneeMemberId.isClear
            ? null
            : snap.assigneeMemberId.value);
    final teamGroup = allSameMultiwork
        ? PropertyGroupModel(
            id: 'bulk_team',
            title: 'Команда',
            fields: <PropertyField>[
              PropertyField(
                keyId: 'assignee',
                label: 'Исполнитель',
                icon: Icons.person_outline_rounded,
                readOnly: !canAssignAll,
                disabledReason:
                    canAssignAll ? null : 'Нет права «Назначает исполнителя»',
                showChevron: canAssignAll,
                value: AppPopupMenuButton<String>(
                  enabled: canAssignAll,
                  color: c.cardSurface,
                  padding: EdgeInsets.zero,
                  onSelected: (val) async {
                    final ok = await _confirmMixedOverwrite(
                      fieldKey: 'assigneeMemberId',
                      fieldLabel: 'Исполнитель',
                      isMixed: snap.assigneeMemberId.isMixed &&
                          !_draft.assigneeMemberId.isDirty,
                    );
                    if (!ok) return;
                    setState(() {
                      _draft = _draft.copyWith(
                        assigneeMemberId: val == 'none'
                            ? const BulkFieldPatch.clear()
                            : BulkFieldPatch.set(val),
                      );
                    });
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'none',
                      child: Text(
                        'Не назначен',
                        style: AppTypography.bodyDesktop(c),
                      ),
                    ),
                    for (final m in activeMembers)
                      PopupMenuItem<String>(
                        value: m.id,
                        child: Text(
                          m.nickname,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                  ],
                  child: _mixedOrValueText(
                    c,
                    isMixed: snap.assigneeMemberId.isMixed,
                    isDirty: _draft.assigneeMemberId.isDirty,
                    text: resolveMember(effectiveAssigneeId),
                    muted: effectiveAssigneeId == null,
                  ),
                ),
              ),
              PropertyField(
                keyId: 'creator',
                label: 'Создатель',
                icon: Icons.edit_note_rounded,
                readOnly: true,
                value: Text(
                  snap.creatorMemberId.displayLabel(
                    (id) => resolveMember(id),
                  ),
                  style: AppTypography.meta(c).copyWith(
                    color: c.textMuted,
                    fontStyle: snap.creatorMemberId.isMixed
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
              ),
              PropertyField(
                keyId: 'completedBy',
                label: 'Кто выполнил',
                icon: Icons.verified_outlined,
                visible: snap.allClosed,
                readOnly: true,
                value: Text(
                  snap.completedByMemberId.displayLabel(
                    (id) => resolveMember(id),
                  ),
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ],
          )
        : null;

    // --- Group 4: Метаданные ---
    final metadataGroup = PropertyGroupModel(
      id: 'bulk_meta',
      title: 'Метаданные',
      fields: const <PropertyField>[],
      customFooter: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: <Widget>[
          Text(
            'Создано: ${snap.createdAt.displayLabel(formatTimestampRu)}',
            style: AppTypography.meta(c).copyWith(
              color: c.textMuted,
              fontStyle: snap.createdAt.isMixed
                  ? FontStyle.italic
                  : FontStyle.normal,
            ),
          ),
          if (snap.allClosed)
            Text(
              'Выполнено: ${snap.completedAt.displayLabel(formatTimestampRu)}',
              style: AppTypography.meta(c).copyWith(
                color: c.textMuted,
                fontStyle: snap.completedAt.isMixed
                    ? FontStyle.italic
                    : FontStyle.normal,
              ),
            ),
        ],
      ),
    );

    final groups = <PropertyGroupModel>[
      timingGroup,
      orgGroup,
      ?teamGroup,
      metadataGroup,
    ];

    final footer = Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            label: 'Отмена',
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.sm,
            onPressed: _applying ? null : _requestClose,
          ),
          const SizedBox(width: 8),
          AppButton(
            label: _applying ? 'Применяем…' : 'Применить',
            variant: AppButtonVariant.primary,
            size: AppButtonSize.sm,
            onPressed: (!_draft.hasChanges || _applying) ? null : _applyDraft,
          ),
        ],
      ),
    );

    final body = ListView(
      padding: EdgeInsets.fromLTRB(
        widget.isFullPage ? 24 : 16,
        16,
        widget.isFullPage ? 24 : 16,
        24,
      ),
      children: <Widget>[
        if (_errorMessage != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: c.semanticDanger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              border: Border.all(
                color: c.semanticDanger.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: c.semanticDanger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: AppTypography.meta(c).copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_hasConflict) ...<Widget>[
                  const SizedBox(height: 8),
                  AppButton(
                    label: 'Проверить изменения',
                    variant: AppButtonVariant.secondary,
                    size: AppButtonSize.sm,
                    onPressed: _refreshSnapshotFromLive,
                  ),
                ],
              ],
            ),
          ),
        ],
        TaskPropertyGroups(
          groups: groups,
          multiColumn: widget.isFullPage,
        ),
      ],
    );

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter, control: true):
            _ApplyBulkIntent(),
        SingleActivator(LogicalKeyboardKey.enter, meta: true):
            _ApplyBulkIntent(),
        SingleActivator(LogicalKeyboardKey.escape): _DismissBulkIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _ApplyBulkIntent: CallbackAction<_ApplyBulkIntent>(
            onInvoke: (_) {
              if (_draft.hasChanges && !_applying) _applyDraft();
              return null;
            },
          ),
          _DismissBulkIntent: CallbackAction<_DismissBulkIntent>(
            onInvoke: (_) {
              _requestClose();
              return null;
            },
          ),
        },
        child: FocusScope(
          child: PopScope(
            canPop: !_draft.hasChanges,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _requestClose();
            },
            child: TaskDetailScaffold(
              header: header,
              body: body,
              footer: footer,
              fullPage: widget.isFullPage,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTagTriChoice(MixedTagState ts, bool canEditAll) {
    final delta = _draft.tagDeltas[ts.tagId];
    final effectiveState = delta == null
        ? ts.state
        : (delta ? TriToggleState.all : TriToggleState.none);
    final countSuffix = delta == null && ts.state == TriToggleState.some
        ? '${ts.selectedCount}/${ts.totalCount}'
        : null;

    return MixedChoice(
      state: effectiveState,
      label: '#${ts.name}',
      colorToken: ts.colorToken,
      countSuffix: countSuffix,
      spokenValue: delta == null ? ts.spokenSummary : effectiveState.spokenLabel,
      onTap: canEditAll
          ? () async {
              final next = effectiveState.nextOnTap;
              final nextAttach = next == TriToggleState.all;
              if (delta == null && ts.state == TriToggleState.some) {
                final ok = await _confirmMixedOverwrite(
                  fieldKey: 'tags',
                  fieldLabel: 'Тег #${ts.name}',
                  isMixed: true,
                );
                if (!ok) return;
              }
              final nextDeltas = Map<String, bool>.from(_draft.tagDeltas);
              final originalAll = ts.state == TriToggleState.all;
              final originalNone = ts.state == TriToggleState.none;
              if ((nextAttach && originalAll) || (!nextAttach && originalNone)) {
                nextDeltas.remove(ts.tagId);
              } else {
                nextDeltas[ts.tagId] = nextAttach;
              }
              setState(() => _draft = _draft.copyWith(tagDeltas: nextDeltas));
            }
          : null,
    );
  }
}

class _ApplyBulkIntent extends Intent {
  const _ApplyBulkIntent();
}

class _DismissBulkIntent extends Intent {
  const _DismissBulkIntent();
}

class _BulkDateMenu extends StatelessWidget {
  final LocalDate? date;
  final LocalDate today;
  final bool isMixed;
  final bool isDirty;
  final bool enabled;
  final ValueChanged<String> onChoose;

  const _BulkDateMenu({
    required this.date,
    required this.today,
    required this.isMixed,
    required this.isDirty,
    required this.enabled,
    required this.onChoose,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppPopupMenuButton<String>(
      enabled: enabled,
      color: c.cardSurface,
      padding: EdgeInsets.zero,
      onSelected: onChoose,
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'today',
          child: Text('Сегодня', style: AppTypography.bodyDesktop(c)),
        ),
        PopupMenuItem<String>(
          value: 'tomorrow',
          child: Text('Завтра', style: AppTypography.bodyDesktop(c)),
        ),
        PopupMenuItem<String>(
          value: 'pick',
          child: Text('Выбрать дату…', style: AppTypography.bodyDesktop(c)),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'clear',
          child: Text(
            'Очистить',
            style: AppTypography.bodyDesktop(c)
                .copyWith(color: c.semanticDanger),
          ),
        ),
      ],
      child: isMixed
          ? Text(
              'Разные значения',
              style: AppTypography.meta(c).copyWith(
                fontStyle: FontStyle.italic,
                color: c.textMuted,
              ),
            )
          : Text(
              date == null
                  ? '—'
                  : date!.formatRelativeRussian(relativeTo: today),
              style: AppTypography.meta(c).copyWith(
                color: isDirty
                    ? c.accentPrimary
                    : (date != null ? c.textPrimary : c.textSecondary),
              ),
            ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
