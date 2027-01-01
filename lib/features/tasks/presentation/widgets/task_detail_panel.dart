import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/ordering/fractional_index.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../../data/sync/sync_providers.dart';
import '../../../habits/presentation/habits_providers.dart';
import '../../../multiwork/multiwork_models.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import '../views/task_view_shared.dart';
import 'project_area_dialogs.dart';

/// Localized Russian timestamp formatter (`DD MMM YYYY, HH:mm`) for Metadata (§3).
///
/// Returns `'—'` when [epochMs] is null — never substitutes `updatedAt` or now.
String formatTimestampRu(int? epochMs) {
  if (epochMs == null) return '—';
  final dt = DateTime.fromMillisecondsSinceEpoch(epochMs).toLocal();
  final date = LocalDate.fromDateTime(dt);
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${date.formatShortRussian()} ${dt.year}, $hh:$mm';
}

/// Shared scaffold for `TaskDetailPanel` and `BulkTaskEditor` (§3).
class TaskDetailScaffold extends StatelessWidget {
  final Widget header;
  final Widget body;
  final Widget? footer;
  final bool fullPage;

  const TaskDetailScaffold({
    super.key,
    required this.header,
    required this.body,
    this.footer,
    this.fullPage = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: fullPage ? c.bgCanvas : c.bgSurface1,
        border: fullPage
            ? null
            : Border(left: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          header,
          Divider(color: c.borderSubtle, height: 1),
          Expanded(child: body),
          if (footer != null) ...<Widget>[
            Divider(color: c.borderSubtle, height: 1),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// Explicit typed descriptor for a single row inside [TaskPropertyGroups] (§3).
class PropertyField {
  final String keyId;
  final String label;
  final IconData icon;
  final Widget value;
  final Widget? editor;
  final bool readOnly;
  final bool visible;
  final String? error;
  final String? disabledReason;
  final bool fullSpan;
  final VoidCallback? onTap;
  final String? semanticValue;
  final bool showChevron;
  final bool expanded;

  const PropertyField({
    required this.keyId,
    required this.label,
    required this.icon,
    required this.value,
    this.editor,
    this.readOnly = false,
    this.visible = true,
    this.error,
    this.disabledReason,
    this.fullSpan = false,
    this.onTap,
    this.semanticValue,
    this.showChevron = false,
    this.expanded = false,
  });
}

/// Explicit group model rendered inside [TaskPropertyGroups].
class PropertyGroupModel {
  final String id;
  final String title;
  final List<PropertyField> fields;
  final String? extraDisclosureLabel;
  final bool showExtra;
  final VoidCallback? onToggleExtra;
  final Widget? customFooter;

  const PropertyGroupModel({
    required this.id,
    required this.title,
    required this.fields,
    this.extraDisclosureLabel,
    this.showExtra = false,
    this.onToggleExtra,
    this.customFooter,
  });
}

/// Renders grouped task properties on a single continuous surface with zero
/// card-per-group frames (§3). Supports both 380px inspector and 1/2/3-column
/// full-page responsive grids.
class TaskPropertyGroups extends StatelessWidget {
  final List<PropertyGroupModel> groups;
  final bool multiColumn;

  const TaskPropertyGroups({
    super.key,
    required this.groups,
    this.multiColumn = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final visibleGroups = groups
        .where(
          (g) =>
              g.fields.any((f) => f.visible) ||
              g.customFooter != null ||
              g.extraDisclosureLabel != null,
        )
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var gi = 0; gi < visibleGroups.length; gi++) ...<Widget>[
          if (gi > 0) ...<Widget>[
            const SizedBox(height: 12),
            Divider(color: c.borderSubtle, height: 1),
            const SizedBox(height: 12),
          ],
          _PropertyGroupSection(
            group: visibleGroups[gi],
            multiColumn: multiColumn,
          ),
        ],
      ],
    );
  }
}

class _PropertyGroupSection extends StatelessWidget {
  final PropertyGroupModel group;
  final bool multiColumn;

  const _PropertyGroupSection({
    required this.group,
    required this.multiColumn,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final visibleFields =
        group.fields.where((f) => f.visible).toList(growable: false);

    Widget buildFields() {
      if (!multiColumn) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final field in visibleFields)
              _PropertyFieldBlock(field: field, groupTitle: group.title),
          ],
        );
      }

      return LayoutBuilder(
        builder: (ctx, constraints) {
          final maxW = constraints.maxWidth;
          final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
          final adjustedW = maxW / math.max(1.0, textScale);
          final columns = adjustedW >= 1076
              ? 3
              : (adjustedW >= 712 ? 2 : 1);
          const colGap = 16.0;
          final colWidth =
              (maxW - colGap * (columns - 1)) / columns;

          // Group fields into rows while keeping expanded editors full-run
          // immediately beneath their owning field.
          final items = <Widget>[];
          var i = 0;
          while (i < visibleFields.length) {
            final first = visibleFields[i];
            if (first.fullSpan || columns == 1) {
              items.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _PropertyFieldBlock(
                    field: first,
                    groupTitle: group.title,
                  ),
                ),
              );
              i++;
              continue;
            }

            final chunk = <PropertyField>[];
            while (i < visibleFields.length && chunk.length < columns) {
              final f = visibleFields[i];
              if (f.fullSpan) break;
              chunk.add(f);
              i++;
              if (f.editor != null && f.expanded) break;
            }

            items.add(
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Wrap(
                  spacing: colGap,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.start,
                  children: <Widget>[
                    for (final f in chunk)
                      SizedBox(
                        width: colWidth,
                        child: _PropertyFieldBlock(
                          field: f,
                          groupTitle: group.title,
                          showEditorInline: false,
                        ),
                      ),
                  ],
                ),
              ),
            );

            for (final f in chunk) {
              if (f.editor != null && f.expanded) {
                items.add(
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: f.editor!,
                  ),
                );
              }
            }
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: items,
          );
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          group.title,
          style: AppTypography.sectionTitle(c),
        ),
        const SizedBox(height: 8),
        if (visibleFields.isNotEmpty) buildFields(),
        if (group.customFooter != null) group.customFooter!,
        if (group.extraDisclosureLabel != null &&
            group.onToggleExtra != null) ...<Widget>[
          const SizedBox(height: 2),
          Align(
            alignment: Alignment.centerLeft,
            child: PropertyDisclosureButton(
              label: group.extraDisclosureLabel!,
              expanded: group.showExtra,
              onTap: group.onToggleExtra!,
            ),
          ),
        ],
      ],
    );
  }
}

class _PropertyFieldBlock extends StatefulWidget {
  final PropertyField field;
  final String groupTitle;
  final bool showEditorInline;

  const _PropertyFieldBlock({
    required this.field,
    required this.groupTitle,
    this.showEditorInline = true,
  });

  @override
  State<_PropertyFieldBlock> createState() => _PropertyFieldBlockState();
}

class _PropertyFieldBlockState extends State<_PropertyFieldBlock> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final field = widget.field;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final actionable = !field.readOnly && field.onTap != null;
    final minH = isMobile ? AppSpacing.touchTargetMobile : 36.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          container: true,
          label: field.semanticValue != null
              ? '${widget.groupTitle}, ${field.label}, ${field.semanticValue}'
              : '${widget.groupTitle}, ${field.label}',
          child: MouseRegion(
            cursor: actionable
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: (_) {
              if (actionable && !_hovered) setState(() => _hovered = true);
            },
            onExit: (_) {
              if (_hovered) setState(() => _hovered = false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: actionable ? field.onTap : null,
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final stacked = constraints.maxWidth < 332;
                  final labelRow = Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        field.icon,
                        size: 16,
                        color: field.readOnly
                            ? c.textMuted.withValues(alpha: 0.7)
                            : c.textMuted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          field.label,
                          style: AppTypography.meta(c).copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  );

                  final trailingControls = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (field.disabledReason != null)
                        Tooltip(
                          message: field.disabledReason!,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: c.textMuted,
                            ),
                          ),
                        )
                      else if (field.showChevron)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Icon(
                            field.expanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: c.textMuted,
                          ),
                        ),
                    ],
                  );

                  return AnimatedContainer(
                    duration: AppSpacing.anim(context),
                    curve: AppSpacing.animCurve,
                    constraints: BoxConstraints(minHeight: minH),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _hovered && actionable
                          ? c.hoverFill
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusControl,
                      ),
                    ),
                    child: stacked
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              labelRow,
                              const SizedBox(height: 4),
                              Row(
                                children: <Widget>[
                                  Expanded(child: field.value),
                                  trailingControls,
                                ],
                              ),
                            ],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              SizedBox(width: 136, child: labelRow),
                              const SizedBox(width: 8),
                              Expanded(child: field.value),
                              trailingControls,
                            ],
                          ),
                  );
                },
              ),
            ),
          ),
        ),
        if (field.error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 2, 8, 4),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: c.semanticDanger,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    field.error!,
                    style: AppTypography.meta(c)
                        .copyWith(color: c.semanticDanger),
                  ),
                ),
              ],
            ),
          ),
        if (widget.showEditorInline && field.editor != null && field.expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: field.editor!,
          ),
      ],
    );
  }
}

/// Quiet disclosure button for optional empty fields inside a group (§3).
class PropertyDisclosureButton extends StatefulWidget {
  final String label;
  final bool expanded;
  final VoidCallback onTap;

  const PropertyDisclosureButton({
    super.key,
    required this.label,
    required this.expanded,
    required this.onTap,
  });

  @override
  State<PropertyDisclosureButton> createState() =>
      _PropertyDisclosureButtonState();
}

class _PropertyDisclosureButtonState extends State<PropertyDisclosureButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final displayLabel =
        widget.label.replaceFirst(RegExp(r'^[+−-]\s*'), '').trimLeft();
    return Semantics(
      button: true,
      expanded: widget.expanded,
      label: displayLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            constraints: BoxConstraints(
              minHeight: isMobile ? AppSpacing.touchTargetMobile : 32,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: _hovered ? c.hoverFill : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  widget.expanded
                      ? Icons.remove_rounded
                      : Icons.add_rounded,
                  size: 14,
                  color: c.textMuted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    displayLabel,
                    softWrap: true,
                    style: AppTypography.meta(c).copyWith(
                      color: _hovered ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared mini choice chip for property inline editors (reminders, recurrence, tags).
class PropertyChoiceChip extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool selected;
  final VoidCallback? onTap;

  const PropertyChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(
              minHeight: isMobile ? AppSpacing.controlHeightSmMobile : 28,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? c.selectedSurface : c.controlSurface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selected ? c.accentPrimary : c.borderSubtle,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (colorToken != null) ...<Widget>[
                  ColorDot(token: colorToken, size: 6),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11.5,
                    color: selected ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [TaskDetailPanel] in a full-screen Obsidian-style editorial view
/// (Title -> Grouped Properties -> Subtasks -> Full-page Markdown editor).
Future<void> openTaskDetailObsidian(
  BuildContext context, {
  required String taskId,
}) {
  final c = context.colors;
  var popped = false;
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (ctx) => Scaffold(
        backgroundColor: c.bgCanvas,
        body: SafeArea(
          child: TaskDetailPanel(
            taskId: taskId,
            fullPage: true,
            onClose: () {
              if (popped) return;
              popped = true;
              if (ctx.mounted && Navigator.of(ctx).canPop()) {
                Navigator.of(ctx).pop();
              }
            },
          ),
        ),
      ),
    ),
  );
}

/// Opens [TaskDetailPanel] in a bottom sheet on narrow viewports (< 840px).
Future<void> showTaskDetailBottomSheet(
  BuildContext context, {
  required String taskId,
}) {
  final c = context.colors;
  bool popped = false;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: c.isLight ? c.bgCanvas : c.bgSurface1,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, controller) => TaskDetailPanel(
        taskId: taskId,
        scrollController: controller,
        onClose: () {
          if (popped) return;
          popped = true;
          if (ctx.mounted && Navigator.of(ctx).canPop()) {
            Navigator.of(ctx).pop();
          }
        },
      ),
    ),
  );
}

/// Obsidian-style task & event inspector panel built on [TaskDetailScaffold]
/// and [TaskPropertyGroups] (§3).
class TaskDetailPanel extends ConsumerStatefulWidget {
  final String taskId;
  final VoidCallback onClose;
  final ScrollController? scrollController;
  final bool fullPage;
  final VoidCallback? onExpand;

  const TaskDetailPanel({
    super.key,
    required this.taskId,
    required this.onClose,
    this.scrollController,
    this.fullPage = false,
    this.onExpand,
  });

  @override
  ConsumerState<TaskDetailPanel> createState() => _TaskDetailPanelState();
}

class _TaskDetailPanelState extends ConsumerState<TaskDetailPanel> {
  final _titleController = TextEditingController();
  final _titleFocusNode = FocusNode();
  final _descController = TextEditingController();
  final _descFocusNode = FocusNode();
  final _subtaskController = TextEditingController();
  final _newTagController = TextEditingController();
  final _customReminderController = TextEditingController();

  bool _previewMarkdown = false;
  bool _propertiesExpanded = true;
  bool _recurrenceExpanded = false;
  bool _remindersExpanded = false;
  bool _tagsExpanded = false;
  bool _showTimingExtras = false;
  bool _showOrgExtras = false;
  bool _submittingSubtask = false;
  String? _subtaskError;
  int _customReminderUnitFactor = 1440;
  bool _autoClosed = false;
  String? _loadedTaskId;
  String _lastSyncedTitle = '';
  String _lastSyncedDesc = '';
  int _descRevision = 0;
  String? _descSaveError;
  Timer? _descSaveTimer;
  String? _pendingDescTaskId;

  @override
  void initState() {
    super.initState();
    _descFocusNode.addListener(() {
      if (!_descFocusNode.hasFocus) {
        unawaited(_flushDescriptionSave());
      }
    });
  }

  @override
  void didUpdateWidget(covariant TaskDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) {
      unawaited(_flushDescriptionSave());
      _descFocusNode.unfocus();
      _autoClosed = false;
      _recurrenceExpanded = false;
      _remindersExpanded = false;
      _tagsExpanded = false;
      _showTimingExtras = false;
      _showOrgExtras = false;
      _subtaskError = null;
      _descSaveError = null;
    }
  }

  @override
  void dispose() {
    unawaited(_flushDescriptionSave());
    _descSaveTimer?.cancel();
    _titleController.dispose();
    _titleFocusNode.dispose();
    _descController.dispose();
    _descFocusNode.dispose();
    _subtaskController.dispose();
    _newTagController.dispose();
    _customReminderController.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(Task task) {
    if (_loadedTaskId != task.id) {
      final desc = task.descriptionMd ?? '';
      _loadedTaskId = task.id;
      _titleController.text = task.title;
      _descController.text = desc;
      _lastSyncedTitle = task.title;
      _lastSyncedDesc = desc;
      _previewMarkdown = desc.trim().isNotEmpty;
      return;
    }
    if (task.title != _lastSyncedTitle &&
        _titleController.text == _lastSyncedTitle) {
      _titleController.text = task.title;
      _lastSyncedTitle = task.title;
    }
    final incomingDesc = task.descriptionMd ?? '';
    if (incomingDesc != _lastSyncedDesc &&
        _descController.text == _lastSyncedDesc) {
      _descController.text = incomingDesc;
      _lastSyncedDesc = incomingDesc;
    }
  }

  Future<void> _saveTitle(Task task, MultiworkAccessEvaluator access) async {
    if (!access.canEdit) return;
    final next = _titleController.text.trim();
    if (next.isEmpty || next == task.title) return;
    _lastSyncedTitle = next;
    await ref.read(taskRepositoryProvider).patchTask(
      task.id,
      <String, Object?>{'title': next},
      actorMemberId: access.currentMemberId,
      actorNickname: access.currentNickname,
    );
  }

  void _scheduleDescriptionSave(Task task, MultiworkAccessEvaluator access) {
    if (!access.canEdit) return;
    _pendingDescTaskId = task.id;
    _descRevision++;
    if (_descSaveError != null && mounted) {
      setState(() => _descSaveError = null);
    }
    _descSaveTimer?.cancel();
    _descSaveTimer = Timer(const Duration(milliseconds: 400), () {
      unawaited(_flushDescriptionSave());
    });
  }

  Future<void> _flushDescriptionSave() async {
    _descSaveTimer?.cancel();
    _descSaveTimer = null;
    final taskId = _pendingDescTaskId;
    if (taskId == null) return;
    _pendingDescTaskId = null;

    final rev = _descRevision;
    final raw = _descController.text;
    final next = raw.trim().isEmpty ? null : raw;
    final nextNormalized = next ?? '';
    if (nextNormalized == _lastSyncedDesc && _descSaveError == null) return;
    try {
      await ref.read(taskRepositoryProvider).patchTask(
        taskId,
        <String, Object?>{'descriptionMd': next},
      );
      if (_loadedTaskId == taskId) {
        _lastSyncedDesc = nextNormalized;
      }
      if (mounted && _descSaveError != null && _loadedTaskId == taskId) {
        setState(() => _descSaveError = null);
      }
      if (rev != _descRevision && _loadedTaskId == taskId) {
        _pendingDescTaskId = taskId;
        _descSaveTimer?.cancel();
        _descSaveTimer = Timer(const Duration(milliseconds: 300), () {
          unawaited(_flushDescriptionSave());
        });
      }
    } catch (_) {
      if (_loadedTaskId == taskId) {
        _pendingDescTaskId = taskId;
        if (mounted) {
          setState(() => _descSaveError = 'Не удалось сохранить');
        }
      }
    }
  }

  Future<void> _saveDescription(Task task, MultiworkAccessEvaluator access) async {
    if (!access.canEdit) return;
    _pendingDescTaskId = task.id;
    await _flushDescriptionSave();
  }

  Future<void> _pickDate(
    Task task,
    MultiworkAccessEvaluator access, {
    required String field,
    required LocalDate? current,
  }) async {
    if (!access.canEdit) return;
    final picked = await TaskViewHelpers.pickLocalDate(
      context,
      initialDate: current ?? LocalDate.today(),
    );
    if (picked == null) return;
    await ref.read(taskRepositoryProvider).patchTask(
      task.id,
      <String, Object?>{
        field: picked.toIsoString(),
        if (field == 'deadline') 'suppressAutoUrgent': false,
      },
      actorMemberId: access.currentMemberId,
      actorNickname: access.currentNickname,
    );
  }

  Future<void> _pickTime(Task task, MultiworkAccessEvaluator access) async {
    if (!access.canEdit) return;
    final picked = await TaskViewHelpers.pickTimeString(
      context,
      initialTime: task.scheduledTime,
    );
    if (picked == null) return;
    await ref.read(taskRepositoryProvider).patchTask(
      task.id,
      <String, Object?>{'scheduledTime': picked},
      actorMemberId: access.currentMemberId,
      actorNickname: access.currentNickname,
    );
  }

  RecurrenceRule _buildMonthlyRule({
    required Task task,
    required RecurrenceDateAnchor anchor,
    int? explicitDayOfMonth,
    int? explicitDeadlineDay,
  }) {
    final sched = LocalDate.tryParse(task.scheduledDate);
    final dead = LocalDate.tryParse(task.deadline);
    final monthOffset = (sched != null && dead != null)
        ? ((dead.year - sched.year) * 12 + (dead.month - sched.month))
        : null;
    return RecurrenceRule(
      mode: RecurrenceMode.calendar,
      unit: RecurrenceUnit.monthly,
      dayOfMonth: explicitDayOfMonth ?? sched?.day,
      deadlineDayOfMonth: explicitDeadlineDay ?? dead?.day,
      deadlineMonthOffset: monthOffset,
      dateAnchor: anchor,
    );
  }

  String _resolveMemberName(
    String? memberId,
    List<ProjectMemberModel> members,
  ) {
    if (memberId == null || memberId.isEmpty) return '—';
    final member = members.where((m) => m.id == memberId).firstOrNull;
    if (member != null) return member.displayName;
    return 'Бывший участник';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tasksAsync = ref.watch(allTasksProvider);
    final tasks = tasksAsync.asData?.value ?? const <Task>[];
    final task = tasks.where((t) => t.id == widget.taskId).firstOrNull;

    if (task == null) {
      // Distinguish initial stream loading from confirmed deletion (§3).
      if (tasksAsync.hasValue && !_autoClosed) {
        _autoClosed = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onClose();
        });
      }
      return const SizedBox.shrink();
    }

    _syncControllersIfNeeded(task);

    final repo = ref.read(taskRepositoryProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final sections =
        ref.watch(allSectionsProvider).asData?.value ?? const <Section>[];
    final tags = ref.watch(tagsProvider).asData?.value ?? const <Tag>[];
    final allTaskTags =
        ref.watch(allTaskTagsProvider).asData?.value ?? const <TaskTag>[];
    final allSubtasks =
        ref.watch(allSubtasksProvider).asData?.value ?? const <Subtask>[];
    final habits = ref.watch(habitsProvider).asData?.value ?? const <Habit>[];
    final linkedHabit = task.linkedHabitId != null
        ? habits.where((h) => h.id == task.linkedHabitId).firstOrNull
        : null;
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final autoUrgentDays = settings?.autoUrgentDays ?? 2;
    final defaultReminderOffsets = TaskReminderHelper.parseDefaultOffsets(
      settings?.defaultTaskRemindersJson,
    );
    final taskCustomReminders = TaskReminderHelper.parseOffsets(
      task.reminderOffsetsJson,
    );
    final effectiveReminders = taskCustomReminders ?? defaultReminderOffsets;

    final today = LocalDate.today();
    final taskStatus = TaskStatus.fromValue(task.status);
    final autoUrgent = TaskUrgencyHelper.isAutoUrgent(
      task,
      today,
      thresholdDays: autoUrgentDays,
    );
    final attachedTagIds = allTaskTags
        .where((tt) => tt.taskId == task.id)
        .map((tt) => tt.tagId)
        .toSet();
    final taskSubtasks =
        allSubtasks.where((s) => s.taskId == task.id).toList();
    final projectSections = task.projectId == null
        ? const <Section>[]
        : sections.where((s) => s.projectId == task.projectId).toList();

    final scheduled = LocalDate.tryParse(task.scheduledDate);
    final deadline = LocalDate.tryParse(task.deadline);
    final recurrence = RecurrenceRule.tryParse(task.recurrenceJson);
    final project = task.projectId != null
        ? projects.where((p) => p.id == task.projectId).firstOrNull
        : null;
    final area = task.areaId != null
        ? areas.where((a) => a.id == task.areaId).firstOrNull
        : null;
    final section = task.sectionId != null
        ? projectSections.where((s) => s.id == task.sectionId).firstOrNull
        : null;

    final isMultiwork = project?.isMultiwork ?? false;
    final access = ref.watch(projectAccessEvaluatorProvider(task.projectId));
    final members = isMultiwork
        ? (ref.watch(projectMembersProvider(project!.id)).asData?.value ??
            const <ProjectMemberModel>[])
        : const <ProjectMemberModel>[];
    final activeMembers = members.where((m) => !m.isRemoved).toList();
    final canEdit = access.canEdit;
    final canAssign = access.canAssign;
    final canDelete = access.canDelete;
    const editDenial = 'Нет права «Редактирует»';
    const assignDenial = 'Нет права «Назначает исполнителя»';

    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final isMobile = !isDesktop;

    void patchTask(Map<String, Object?> fields) {
      if (!canEdit) return;
      repo.patchTask(
        task.id,
        fields,
        actorMemberId: access.currentMemberId,
        actorNickname: access.currentNickname,
      );
    }

    // --- Header ---
    final header = Container(
      constraints: BoxConstraints(minHeight: isMobile ? 56 : 48),
      padding: EdgeInsets.symmetric(
        horizontal: widget.fullPage ? (isDesktop ? 24 : 8) : 12,
      ),
      child: Row(
        children: <Widget>[
          if (widget.fullPage) ...<Widget>[
            AppIconButton(
              tooltip: isDesktop ? 'Свернуть панель' : 'Назад',
              icon: isDesktop
                  ? Icons.close_fullscreen_rounded
                  : Icons.arrow_back_rounded,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              onPressed: () async {
                await _saveTitle(task, access);
                await _saveDescription(task, access);
                if (mounted) widget.onClose();
              },
            ),
            const SizedBox(width: 4),
          ],
          if (task.isEvent)
            Icon(Icons.event_rounded, size: 17, color: c.accentPrimary)
          else
            AppCheckbox(
              value: taskStatus.isClosed,
              semanticLabel:
                  taskStatus.isClosed ? 'Вернуть в работу' : 'Выполнить задачу',
              onChanged: canEdit
                  ? (_) => repo.toggleTaskCompletion(
                        task,
                        today: today,
                        actorMemberId: access.currentMemberId,
                        actorNickname: access.currentNickname,
                      )
                  : null,
            ),
          const SizedBox(width: 8),
          if (task.isEvent)
            Text(
              'Событие',
              style: AppTypography.meta(c).copyWith(
                color: c.accentPrimary,
                fontWeight: FontWeight.w500,
              ),
            )
          else
            Tooltip(
              message: canEdit ? 'Статус задачи' : editDenial,
              child: AppPopupMenuButton<TaskStatus>(
                enabled: canEdit,
                color: c.cardSurface,
                borderRadius: BorderRadius.circular(6),
                onSelected: (s) {
                  if (s == taskStatus) return;
                  if (s == TaskStatus.done) {
                    repo.toggleTaskCompletion(
                      task,
                      today: today,
                      actorMemberId: access.currentMemberId,
                      actorNickname: access.currentNickname,
                    );
                  } else {
                    patchTask(<String, Object?>{
                      'status': s.value,
                      'completedAt': s.isClosed
                          ? DateTime.now().millisecondsSinceEpoch
                          : null,
                      'completedByMemberId':
                          s.isClosed ? access.currentMemberId : null,
                    });
                  }
                },
                itemBuilder: (_) => <PopupMenuEntry<TaskStatus>>[
                  for (final s in TaskStatus.values)
                    PopupMenuItem<TaskStatus>(
                      value: s,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SizedBox(
                            width: 18,
                            child: s == taskStatus
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: c.accentPrimary,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 6),
                          Text(s.label, style: AppTypography.bodyDesktop(c)),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.controlSurface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: c.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        taskStatus.label,
                        style: AppTypography.meta(c).copyWith(
                          color: canEdit ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        canEdit
                            ? Icons.keyboard_arrow_down_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: c.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const Spacer(),
          if (!widget.fullPage && (isDesktop || widget.onExpand != null))
            AppIconButton(
              tooltip: 'Открыть во всё окно',
              icon: Icons.open_in_full_rounded,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              onPressed: () async {
                await _saveTitle(task, access);
                await _saveDescription(task, access);
                if (!mounted) return;
                if (widget.onExpand != null) {
                  widget.onExpand!();
                } else {
                  ref.read(fullWindowTaskIdProvider.notifier).select(task.id);
                }
              },
            ),
          AppPopupMenuButton<String>(
            color: c.cardSurface,
            tooltip: 'Ещё',
            onSelected: (action) async {
              if (action == 'toggle_event' && canEdit) {
                patchTask(<String, Object?>{
                  'isEvent': !task.isEvent,
                  if (!task.isEvent &&
                      task.scheduledDate == null &&
                      task.deadline != null) ...<String, Object?>{
                    'scheduledDate': task.deadline,
                    'deadline': null,
                  },
                  if (!task.isEvent) 'suppressAutoUrgent': false,
                });
              } else if (action == 'delete' && canDelete) {
                final confirmed = await showConfirmDeleteDialog(
                  context,
                  title: task.isEvent
                      ? 'Удалить событие «${task.title}»?'
                      : 'Удалить задачу «${task.title}»?',
                  message: 'Это действие можно отменить в корзине.',
                );
                if (!confirmed || !mounted) return;
                _autoClosed = true;
                await repo.deleteTask(
                  task.id,
                  actorMemberId: access.currentMemberId,
                  actorNickname: access.currentNickname,
                );
                if (mounted) {
                  widget.onClose();
                }
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'toggle_event',
                enabled: canEdit,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      task.isEvent
                          ? Icons.check_box_outlined
                          : Icons.event_outlined,
                      size: 16,
                      color: canEdit ? c.textSecondary : c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      task.isEvent ? 'Сделать задачей' : 'Сделать событием',
                      style: AppTypography.bodyDesktop(c).copyWith(
                        color: canEdit ? c.textPrimary : c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: 'delete',
                enabled: canDelete,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      canDelete
                          ? Icons.delete_outline_rounded
                          : Icons.lock_outline_rounded,
                      size: 16,
                      color: canDelete ? c.semanticDanger : c.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      canDelete ? 'Удалить' : 'Нет права «Удаляет»',
                      style: AppTypography.bodyDesktop(c).copyWith(
                        color: canDelete ? c.semanticDanger : c.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: Semantics(
              button: true,
              label: 'Ещё',
              child: SizedBox(
                width: isMobile ? AppSpacing.touchTargetMobile : 32,
                height: isMobile ? AppSpacing.touchTargetMobile : 32,
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: isMobile ? 20 : 17,
                  color: c.textSecondary,
                ),
              ),
            ),
          ),
          if (!widget.fullPage)
            AppIconButton(
              tooltip: 'Закрыть',
              icon: Icons.close_rounded,
              backgroundColor: Colors.transparent,
              borderColor: Colors.transparent,
              onPressed: () async {
                await _saveTitle(task, access);
                await _saveDescription(task, access);
                if (mounted) widget.onClose();
              },
            ),
        ],
      ),
    );

    // --- Group 1: Сроки ---
    final hasCustomReminders = taskCustomReminders != null;
    final hasRecurrence = recurrence != null;
    final hiddenTimingLabels = <String>[
      if (!hasCustomReminders && !_remindersExpanded && !_showTimingExtras)
        'напоминания',
      if (!hasRecurrence && !_recurrenceExpanded && !_showTimingExtras)
        'повтор',
    ];
    final timingDisclosure = hiddenTimingLabels.isNotEmpty
        ? hiddenTimingLabels.map((l) => l == hiddenTimingLabels.first ? '${l[0].toUpperCase()}${l.substring(1)}' : l).join(' и ')
        : (_showTimingExtras && (!hasCustomReminders || !hasRecurrence)
            ? 'Скрыть пустые'
            : null);

    final deadlineExpired = !task.isEvent &&
        deadline != null &&
        deadline <= today &&
        !taskStatus.isClosed;

    final timingGroup = PropertyGroupModel(
      id: 'timing',
      title: 'Сроки',
      extraDisclosureLabel: timingDisclosure,
      showExtra: _showTimingExtras,
      onToggleExtra: timingDisclosure == null
          ? null
          : () => setState(() => _showTimingExtras = !_showTimingExtras),
      fields: <PropertyField>[
        PropertyField(
          keyId: 'scheduledDate',
          label: task.isEvent ? 'Дата' : 'План',
          icon: Icons.event_rounded,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue: scheduled?.formatRelativeRussian(relativeTo: today) ??
              'Не задано',
          value: _DateInlineValue(
            date: scheduled,
            today: today,
            enabled: canEdit,
            emptyLabel: '—',
            onPick: () => _pickDate(
              task,
              access,
              field: 'scheduledDate',
              current: scheduled,
            ),
            onToday: () => patchTask(<String, Object?>{
              'scheduledDate': today.toIsoString(),
            }),
            onTomorrow: () => patchTask(<String, Object?>{
              'scheduledDate': today.addDays(1).toIsoString(),
            }),
            onClear: scheduled == null
                ? null
                : () => patchTask(const <String, Object?>{
                      'scheduledDate': null,
                    }),
          ),
        ),
        PropertyField(
          keyId: 'scheduledTime',
          label: 'Время',
          icon: Icons.access_time_rounded,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue: task.scheduledTime ?? 'Не задано',
          value: AppPopupMenuButton<String>(
            enabled: canEdit,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (choice) {
              if (choice == 'pick') {
                _pickTime(task, access);
              } else if (choice == 'clear') {
                patchTask(const <String, Object?>{'scheduledTime': null});
              } else {
                patchTask(<String, Object?>{'scheduledTime': choice});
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
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        task.scheduledTime == preset
                            ? Icons.check_rounded
                            : Icons.access_time_rounded,
                        size: 15,
                        color: task.scheduledTime == preset
                            ? c.accentPrimary
                            : c.textMuted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preset,
                        style: AppTypography.tabular(
                          AppTypography.bodyDesktop(c),
                        ),
                      ),
                    ],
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
              if (task.scheduledTime != null)
                PopupMenuItem<String>(
                  value: 'clear',
                  child: Text(
                    'Очистить',
                    style: AppTypography.bodyDesktop(c)
                        .copyWith(color: c.semanticDanger),
                  ),
                ),
            ],
            child: Text(
              task.scheduledTime ?? '—',
              style: AppTypography.meta(c).copyWith(
                color: task.scheduledTime != null
                    ? c.textPrimary
                    : c.textSecondary,
              ),
            ),
          ),
        ),
        PropertyField(
          keyId: 'deadline',
          label: 'Дедлайн',
          icon: Icons.timer_rounded,
          visible: !task.isEvent,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue:
              deadline?.formatRelativeRussian(relativeTo: today) ?? 'Не задано',
          value: _DateInlineValue(
            date: deadline,
            today: today,
            enabled: canEdit,
            emptyLabel: '—',
            accentColor: deadlineExpired ? c.semanticDanger : null,
            leadingIcon: deadlineExpired ? Icons.flag_rounded : null,
            onPick: () => _pickDate(
              task,
              access,
              field: 'deadline',
              current: deadline,
            ),
            onToday: () => patchTask(<String, Object?>{
              'deadline': today.toIsoString(),
              'suppressAutoUrgent': false,
            }),
            onTomorrow: () => patchTask(<String, Object?>{
              'deadline': today.addDays(1).toIsoString(),
              'suppressAutoUrgent': false,
            }),
            onClear: deadline == null
                ? null
                : () => patchTask(const <String, Object?>{
                      'deadline': null,
                      'suppressAutoUrgent': false,
                    }),
          ),
        ),
        PropertyField(
          keyId: 'reminders',
          label: 'Напоминания',
          icon: Icons.notifications_none_rounded,
          visible:
              hasCustomReminders || _remindersExpanded || _showTimingExtras,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          expanded: _remindersExpanded,
          onTap: canEdit
              ? () => setState(() => _remindersExpanded = !_remindersExpanded)
              : null,
          semanticValue: taskCustomReminders == null
              ? 'По умолчанию: ${TaskReminderHelper.formatSummary(defaultReminderOffsets)}'
              : TaskReminderHelper.formatSummary(effectiveReminders),
          value: Text(
            taskCustomReminders == null
                ? 'По умолчанию: ${TaskReminderHelper.formatSummary(defaultReminderOffsets)}'
                : TaskReminderHelper.formatSummary(effectiveReminders),
            style: AppTypography.meta(c).copyWith(
              color: effectiveReminders.isNotEmpty
                  ? c.textPrimary
                  : c.textMuted,
            ),
          ),
          editor: _buildRemindersEditor(
            c,
            task: task,
            taskCustomReminders: taskCustomReminders,
            effectiveReminders: effectiveReminders,
            scheduled: scheduled,
            deadline: deadline,
            patchTask: patchTask,
          ),
        ),
        PropertyField(
          keyId: 'recurrence',
          label: 'Повтор',
          icon: Icons.repeat_rounded,
          visible: hasRecurrence || _recurrenceExpanded || _showTimingExtras,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          expanded: _recurrenceExpanded,
          onTap: canEdit
              ? () =>
                  setState(() => _recurrenceExpanded = !_recurrenceExpanded)
              : null,
          semanticValue: recurrence?.formatRussian() ?? 'Нет',
          value: Text(
            recurrence?.formatRussian() ?? 'Нет',
            style: AppTypography.meta(c).copyWith(
              color: recurrence != null ? c.textPrimary : c.textSecondary,
            ),
          ),
          editor: _buildRecurrenceEditor(
            c,
            task: task,
            recurrence: recurrence,
            scheduled: scheduled,
            deadline: deadline,
            today: today,
            patchTask: patchTask,
          ),
        ),
      ],
    );

    // --- Group 2: Организация ---
    final hasHabit = !task.isEvent && linkedHabit != null;
    final hasTags = attachedTagIds.isNotEmpty;
    final hiddenOrgLabels = <String>[
      if (!task.isEvent && !hasHabit && !_showOrgExtras) 'связанная привычка',
      if (!hasTags && !_tagsExpanded && !_showOrgExtras) 'теги',
    ];
    final orgDisclosure = hiddenOrgLabels.isNotEmpty
        ? hiddenOrgLabels.map((l) => l == hiddenOrgLabels.first ? '${l[0].toUpperCase()}${l.substring(1)}' : l).join(' и ')
        : (_showOrgExtras && ((!task.isEvent && !hasHabit) || !hasTags)
            ? 'Скрыть пустые'
            : null);

    final orgGroup = PropertyGroupModel(
      id: 'organization',
      title: 'Организация',
      extraDisclosureLabel: orgDisclosure,
      showExtra: _showOrgExtras,
      onToggleExtra: orgDisclosure == null
          ? null
          : () => setState(() => _showOrgExtras = !_showOrgExtras),
      fields: <PropertyField>[
        PropertyField(
          keyId: 'project',
          label: 'Проект',
          icon: Icons.folder_outlined,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue: project?.name ?? 'Без проекта',
          value: AppPopupMenuButton<String>(
            enabled: canEdit,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) {
              if (val == 'none') {
                patchTask(const <String, Object?>{
                  'projectId': null,
                  'sectionId': null,
                });
              } else {
                final pr = projects.where((p) => p.id == val).firstOrNull;
                patchTask(<String, Object?>{
                  'projectId': val,
                  'sectionId': null,
                  if (pr?.areaId != null) 'areaId': pr!.areaId,
                });
              }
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
                      Flexible(
                        child: Text(
                          pr.name,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                      if (pr.isMultiwork) ...<Widget>[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.group_outlined,
                          size: 13,
                          color: c.textMuted,
                        ),
                      ],
                    ],
                  ),
                ),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (project != null) ...<Widget>[
                  ColorDot(token: project.colorToken, size: 6),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    project?.name ?? 'Без проекта',
                    style: AppTypography.meta(c).copyWith(
                      color: project != null ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        PropertyField(
          keyId: 'section',
          label: 'Секция',
          icon: Icons.view_stream_outlined,
          visible: project != null,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit && project != null,
          semanticValue: section?.name ?? 'Без секции',
          value: project == null
              ? Text(
                  'Сначала выберите проект',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                )
              : AppPopupMenuButton<String>(
                  enabled: canEdit,
                  color: c.cardSurface,
                  padding: EdgeInsets.zero,
                  onSelected: (val) async {
                    if (val == 'create_section') {
                      await showCreateSectionDialog(
                        context,
                        onSubmit: (name) async {
                          final secId = await repo.createSection(
                            projectId: project.id,
                            name: name,
                          );
                          patchTask(<String, Object?>{'sectionId': secId});
                        },
                      );
                    } else {
                      patchTask(<String, Object?>{
                        'sectionId': val == 'none' ? null : val,
                      });
                    }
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
                    if (access.canManageSections) ...<PopupMenuEntry<String>>[
                      const PopupMenuDivider(),
                      PopupMenuItem<String>(
                        value: 'create_section',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.add_rounded,
                              size: 15,
                              color: c.accentPrimary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Создать секцию',
                              style: AppTypography.bodyDesktop(c),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  child: Text(
                    section?.name ?? 'Без секции',
                    style: AppTypography.meta(c).copyWith(
                      color: section != null ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
        ),
        PropertyField(
          keyId: 'area',
          label: 'Сфера',
          icon: Icons.workspaces_outlined,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue: area?.name ?? 'Без сферы',
          value: AppPopupMenuButton<String>(
            enabled: canEdit,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) => patchTask(<String, Object?>{
              'areaId': val == 'none' ? null : val,
            }),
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
            child: Text(
              area?.name ?? 'Без сферы',
              style: AppTypography.meta(c).copyWith(
                color: area != null ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
        ),
        PropertyField(
          keyId: 'priority',
          label: 'Приоритет',
          icon: Icons.flag_outlined,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          value: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _FlagToggleChip(
                icon: Icons.flag_rounded,
                label: 'Важно',
                active: task.isImportant,
                activeColor: c.semanticImportant,
                onTap: canEdit
                    ? () => patchTask(<String, Object?>{
                          'isImportant': !task.isImportant,
                        })
                    : null,
              ),
              if (!task.isEvent)
                _FlagToggleChip(
                  icon: Icons.bolt_rounded,
                  label: autoUrgent && !task.isUrgent
                      ? 'Срочно (авто)'
                      : 'Срочно',
                  active: task.isUrgent || autoUrgent,
                  activeColor: c.semanticDanger,
                  onTap: canEdit
                      ? () {
                          if (task.isUrgent) {
                            patchTask(<String, Object?>{
                              'isUrgent': false,
                              if (autoUrgent) 'suppressAutoUrgent': true,
                            });
                          } else if (autoUrgent) {
                            patchTask(const <String, Object?>{
                              'suppressAutoUrgent': true,
                            });
                          } else {
                            patchTask(const <String, Object?>{
                              'isUrgent': true,
                            });
                          }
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
          visible: hasTags || _tagsExpanded || _showOrgExtras,
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          expanded: _tagsExpanded,
          onTap: canEdit
              ? () => setState(() => _tagsExpanded = !_tagsExpanded)
              : null,
          value: attachedTagIds.isEmpty
              ? Text(
                  '—',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: <Widget>[
                    for (final t in tags.where(
                      (tg) => attachedTagIds.contains(tg.id),
                    ))
                      Text(
                        '#${t.name}',
                        style: AppTypography.meta(c).copyWith(
                          color: c.dotTextColor(t.colorToken),
                        ),
                      ),
                  ],
                ),
          editor: _buildTagsEditor(
            c,
            task: task,
            tags: tags,
            attachedTagIds: attachedTagIds,
            repo: repo,
          ),
        ),
        PropertyField(
          keyId: 'linkedHabit',
          label: 'Связанная привычка',
          icon: Icons.loop_rounded,
          visible: !task.isEvent && (hasHabit || _showOrgExtras),
          readOnly: !canEdit,
          disabledReason: canEdit ? null : editDenial,
          showChevron: canEdit,
          semanticValue: linkedHabit?.name ?? 'Не связана',
          value: AppPopupMenuButton<String>(
            enabled: canEdit,
            color: c.cardSurface,
            padding: EdgeInsets.zero,
            onSelected: (val) => patchTask(<String, Object?>{
              'linkedHabitId': val == 'none' ? null : val,
            }),
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'none',
                child: Text('Не связана', style: AppTypography.bodyDesktop(c)),
              ),
              for (final h in habits)
                PopupMenuItem<String>(
                  value: h.id,
                  child: Row(
                    children: <Widget>[
                      ColorDot(token: h.colorToken, size: 6),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          h.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyDesktop(c),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (linkedHabit != null) ...<Widget>[
                      ColorDot(token: linkedHabit.colorToken, size: 6),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        linkedHabit?.name ?? 'Не связана',
                        style: AppTypography.meta(c).copyWith(
                          color: linkedHabit != null
                              ? c.textPrimary
                              : c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (linkedHabit != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Выполнение задачи отметит привычку',
                      style: AppTypography.meta(c).copyWith(
                        fontSize: 11,
                        color: c.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    // --- Group 3: Команда (Multiwork only) ---
    final teamGroup = isMultiwork
        ? PropertyGroupModel(
            id: 'team',
            title: 'Команда',
            fields: <PropertyField>[
              PropertyField(
                keyId: 'assignee',
                label: 'Исполнитель',
                icon: Icons.person_outline_rounded,
                readOnly: !canAssign,
                disabledReason: canAssign ? null : assignDenial,
                showChevron: canAssign,
                semanticValue: task.assigneeMemberId == null
                    ? 'Не назначен'
                    : _resolveMemberName(task.assigneeMemberId, members),
                value: AppPopupMenuButton<String>(
                  enabled: canAssign,
                  color: c.cardSurface,
                  padding: EdgeInsets.zero,
                  onSelected: (val) => repo.patchTask(
                    task.id,
                    <String, Object?>{
                      'assigneeMemberId': val == 'none' ? null : val,
                    },
                    actorMemberId: access.currentMemberId,
                    actorNickname: access.currentNickname,
                  ),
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
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            SizedBox(
                              width: 16,
                              child: task.assigneeMemberId == m.id
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: c.accentPrimary,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              m.id == access.currentMemberId
                                  ? '${m.nickname} (вы)'
                                  : m.nickname,
                              style: AppTypography.bodyDesktop(c),
                            ),
                          ],
                        ),
                      ),
                  ],
                  child: Text(
                    task.assigneeMemberId == null
                        ? 'Не назначен'
                        : _resolveMemberName(task.assigneeMemberId, members),
                    style: AppTypography.meta(c).copyWith(
                      color: task.assigneeMemberId != null
                          ? c.textPrimary
                          : c.textSecondary,
                    ),
                  ),
                ),
              ),
              PropertyField(
                keyId: 'creator',
                label: 'Создатель',
                icon: Icons.edit_note_rounded,
                readOnly: true,
                value: Text(
                  _resolveMemberName(task.creatorMemberId, members),
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
              PropertyField(
                keyId: 'completedBy',
                label: 'Кто выполнил',
                icon: Icons.verified_outlined,
                visible: taskStatus.isClosed,
                readOnly: true,
                value: Text(
                  task.completedByMemberId == null
                      ? '—'
                      : _resolveMemberName(task.completedByMemberId, members),
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ],
          )
        : null;

    // --- Group 4: Метаданные (always shown quietly) ---
    final metadataGroup = PropertyGroupModel(
      id: 'metadata',
      title: 'Метаданные',
      fields: const <PropertyField>[],
      customFooter: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: <Widget>[
          Text(
            'Создано: ${formatTimestampRu(task.createdAt)}',
            style: AppTypography.meta(c).copyWith(color: c.textMuted),
          ),
          if (taskStatus.isClosed)
            Text(
              taskStatus == TaskStatus.cancelled
                  ? 'Отменено: ${formatTimestampRu(task.completedAt)}'
                  : 'Выполнено: ${formatTimestampRu(task.completedAt)}',
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
        ],
      ),
    );

    final allGroups = <PropertyGroupModel>[
      timingGroup,
      orgGroup,
      ?teamGroup,
      metadataGroup,
    ];

    final propertiesSummaryParts = <String>[
      if (scheduled != null) scheduled.formatRelativeRussian(relativeTo: today),
      if (!task.isEvent && deadline != null)
        'До ${deadline.formatShortRussian()}',
      if (project != null) project.name,
      if (project == null && area != null) area.name,
      if (attachedTagIds.isNotEmpty) '#${attachedTagIds.length}',
    ];

    final titleField = TextField(
      controller: _titleController,
      focusNode: _titleFocusNode,
      readOnly: !canEdit,
      maxLines: null,
      style: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: widget.fullPage ? (isDesktop ? 26 : 22) : 18,
        fontWeight: widget.fullPage ? FontWeight.w600 : FontWeight.w500,
        letterSpacing: widget.fullPage ? -0.5 : -0.3,
        height: widget.fullPage ? 1.25 : 1.3,
        color: c.textPrimary,
      ),
      decoration: InputDecoration(
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
        hintText: task.isEvent ? 'Название события' : 'Название задачи',
        hintStyle: TextStyle(color: c.textMuted),
        suffixIcon: !canEdit
            ? Tooltip(
                message: editDenial,
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: c.textMuted,
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      ),
      onEditingComplete: () => _saveTitle(task, access),
      onTapOutside: (_) => _saveTitle(task, access),
    );

    final subtasksBlock = !task.isEvent
        ? _buildSubtasksSection(c, task, taskSubtasks, repo, canEdit, editDenial)
        : const <Widget>[];

    final markdownStyleSheet = MarkdownStyleSheet(
      p: AppTypography.bodyDesktop(c).copyWith(
        fontSize: widget.fullPage ? 15 : 13.5,
        height: widget.fullPage ? 1.6 : 1.45,
      ),
      h1: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
        height: 1.3,
      ),
      h2: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
        height: 1.35,
      ),
      h3: TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        color: c.textPrimary,
      ),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: c.accentPrimary, width: 2.5),
        ),
      ),
      blockquotePadding: const EdgeInsets.only(left: 12),
      a: AppTypography.bodyDesktop(c).copyWith(
        color: c.accentPrimary,
        decoration: TextDecoration.underline,
      ),
      code: AppTypography.meta(c).copyWith(
        color: c.textPrimary,
        backgroundColor: c.isLight ? c.bgSurface2 : c.bgSurface3,
      ),
    );

    Widget buildDescriptionHeader() => Row(
          children: <Widget>[
            Text('Описание', style: AppTypography.sectionTitle(c)),
            if (!canEdit) ...<Widget>[
              const SizedBox(width: 6),
              Tooltip(
                message: editDenial,
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: c.textMuted,
                ),
              ),
            ],
            if (_descSaveError != null) ...<Widget>[
              const SizedBox(width: 8),
              Icon(
                Icons.error_outline_rounded,
                size: 14,
                color: c.semanticDanger,
              ),
              const SizedBox(width: 4),
              Text(
                _descSaveError!,
                style: AppTypography.meta(c)
                    .copyWith(fontSize: 11, color: c.semanticDanger),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: _flushDescriptionSave,
                child: Text(
                  'Повторить',
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.accentPrimary,
                  ),
                ),
              ),
            ],
            const Spacer(),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                if (!_previewMarkdown) {
                  await _saveDescription(task, access);
                }
                if (mounted) {
                  setState(() => _previewMarkdown = !_previewMarkdown);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  _previewMarkdown ? 'Редактор' : 'Markdown',
                  style: AppTypography.meta(c)
                      .copyWith(fontSize: 11.5, color: c.accentPrimary),
                ),
              ),
            ),
          ],
        );

    final body = widget.fullPage
        ? LayoutBuilder(
            builder: (layoutCtx, viewport) {
              final hPad = viewport.maxWidth >= 900
                  ? 40.0
                  : (viewport.maxWidth >= 600 ? 24.0 : 16.0);
              final maxContentWidth = math.min(
                math.max(240.0, viewport.maxWidth - hPad * 2),
                1140.0,
              );

              return SingleChildScrollView(
                controller: widget.scrollController,
                padding: EdgeInsets.fromLTRB(hPad, 24, hPad, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxContentWidth,
                      minHeight: math.max(0.0, viewport.maxHeight - 56),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        titleField,
                        const SizedBox(height: 16),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(
                            () => _propertiesExpanded = !_propertiesExpanded,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  _propertiesExpanded
                                      ? Icons.keyboard_arrow_down_rounded
                                      : Icons.keyboard_arrow_right_rounded,
                                  size: 16,
                                  color: c.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Свойства',
                                  style: AppTypography.sectionTitle(c),
                                ),
                                if (!_propertiesExpanded &&
                                    propertiesSummaryParts
                                        .isNotEmpty) ...<Widget>[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      propertiesSummaryParts.join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.meta(c)
                                          .copyWith(color: c.textMuted),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (_propertiesExpanded) ...<Widget>[
                          const SizedBox(height: 8),
                          TaskPropertyGroups(
                            groups: allGroups,
                            multiColumn: true,
                          ),
                        ] else ...<Widget>[
                          const SizedBox(height: 6),
                          TaskPropertyGroups(
                            groups: <PropertyGroupModel>[metadataGroup],
                            multiColumn: true,
                          ),
                        ],
                        if (subtasksBlock.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 20),
                          Divider(color: c.borderSubtle, height: 1),
                          const SizedBox(height: 16),
                          ...subtasksBlock,
                        ],
                        const SizedBox(height: 20),
                        Divider(color: c.borderSubtle, height: 1),
                        const SizedBox(height: 16),
                        buildDescriptionHeader(),
                        const SizedBox(height: 8),
                        if (_previewMarkdown)
                          _descController.text.trim().isEmpty
                              ? Text(
                                  'Нет описания',
                                  style: AppTypography.meta(c),
                                )
                              : MarkdownBody(
                                  data: _descController.text,
                                  selectable: true,
                                  onTapLink: (_, href, _) {
                                    if (href == null) return;
                                    final uri = Uri.tryParse(href);
                                    if (uri != null) launchUrl(uri);
                                  },
                                  styleSheet: markdownStyleSheet,
                                )
                        else
                          GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onTap: () => _descFocusNode.requestFocus(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: math.max(
                                  240.0,
                                  viewport.maxHeight * 0.45,
                                ),
                              ),
                              child: TextField(
                                controller: _descController,
                                focusNode: _descFocusNode,
                                readOnly: !canEdit,
                                maxLines: null,
                                minLines: 12,
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 15,
                                  height: 1.6,
                                  color: c.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.only(
                                    top: 4,
                                    bottom: 48,
                                  ),
                                  hintText:
                                      'Начните писать заметку в Markdown...',
                                  hintStyle: TextStyle(color: c.textMuted),
                                ),
                                onChanged: (_) =>
                                    _scheduleDescriptionSave(task, access),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          )
        : ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: <Widget>[
              titleField,
              const SizedBox(height: 16),
              TaskPropertyGroups(groups: allGroups),
              if (subtasksBlock.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Divider(color: c.borderSubtle, height: 1),
                const SizedBox(height: 16),
                ...subtasksBlock,
              ],
              const SizedBox(height: 16),
              Divider(color: c.borderSubtle, height: 1),
              const SizedBox(height: 16),
              buildDescriptionHeader(),
              const SizedBox(height: 8),
              if (_previewMarkdown)
                AppSurface(
                  level: AppSurfaceLevel.surface2,
                  padding: const EdgeInsets.all(10),
                  child: _descController.text.trim().isEmpty
                      ? Text('Нет описания', style: AppTypography.meta(c))
                      : MarkdownBody(
                          data: _descController.text,
                          selectable: true,
                          onTapLink: (_, href, _) {
                            if (href == null) return;
                            final uri = Uri.tryParse(href);
                            if (uri != null) launchUrl(uri);
                          },
                          styleSheet: markdownStyleSheet,
                        ),
                )
              else
                AppInput(
                  controller: _descController,
                  focusNode: _descFocusNode,
                  readOnly: !canEdit,
                  maxLines: 4,
                  hintText: 'Заметки, ссылки, контекст...',
                  onChanged: (_) => _scheduleDescriptionSave(task, access),
                ),
            ],
          );

    return TaskDetailScaffold(
      header: header,
      body: body,
      fullPage: widget.fullPage,
    );
  }

  Widget _buildRemindersEditor(
    AppColors c, {
    required Task task,
    required List<int>? taskCustomReminders,
    required List<int> effectiveReminders,
    required LocalDate? scheduled,
    required LocalDate? deadline,
    required void Function(Map<String, Object?>) patchTask,
  }) {
    void submitCustom() {
      final val = int.tryParse(_customReminderController.text.trim());
      if (val == null || val < 0) return;
      final mins = val * _customReminderUnitFactor;
      if (mins > 525600) return;
      _customReminderController.clear();
      final next = <int>{...effectiveReminders, mins};
      patchTask(<String, Object?>{
        'reminderOffsetsJson': TaskReminderHelper.encodeOffsets(next),
      });
    }

    return Padding(
      padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              PropertyChoiceChip(
                label: 'По умолчанию',
                selected: taskCustomReminders == null,
                onTap: () => patchTask(const <String, Object?>{
                  'reminderOffsetsJson': null,
                }),
              ),
              PropertyChoiceChip(
                label: 'Выкл',
                selected:
                    taskCustomReminders != null && taskCustomReminders.isEmpty,
                onTap: () => patchTask(const <String, Object?>{
                  'reminderOffsetsJson': '[]',
                }),
              ),
              for (final offset in <int>{
                ...TaskReminderHelper.presets,
                ...effectiveReminders,
              }.toList()
                ..sort())
                PropertyChoiceChip(
                  label: TaskReminderHelper.formatOffsetLabel(offset),
                  selected: effectiveReminders.contains(offset),
                  onTap: () {
                    final next = Set<int>.from(effectiveReminders);
                    if (!next.add(offset)) next.remove(offset);
                    patchTask(<String, Object?>{
                      'reminderOffsetsJson':
                          TaskReminderHelper.encodeOffsets(next),
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: AppInput(
                  controller: _customReminderController,
                  compact: true,
                  keyboardType: TextInputType.number,
                  hintText: 'За N...',
                  onSubmitted: (_) => submitCustom(),
                ),
              ),
              const SizedBox(width: 6),
              for (final unit in const <(int, String)>[
                (1, 'мин'),
                (60, 'ч'),
                (1440, 'дн'),
              ]) ...<Widget>[
                PropertyChoiceChip(
                  label: unit.$2,
                  selected: _customReminderUnitFactor == unit.$1,
                  onTap: () =>
                      setState(() => _customReminderUnitFactor = unit.$1),
                ),
                const SizedBox(width: 4),
              ],
              AppButton(
                label: '+',
                size: AppButtonSize.sm,
                onPressed: submitCustom,
              ),
            ],
          ),
          if (task.scheduledTime == null &&
              (scheduled != null || deadline != null)) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Время не задано — напоминание сработает от 09:00',
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecurrenceEditor(
    AppColors c, {
    required Task task,
    required RecurrenceRule? recurrence,
    required LocalDate? scheduled,
    required LocalDate? deadline,
    required LocalDate today,
    required void Function(Map<String, Object?>) patchTask,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              PropertyChoiceChip(
                label: 'Нет',
                selected: recurrence == null,
                onTap: () =>
                    patchTask(const <String, Object?>{'recurrenceJson': null}),
              ),
              PropertyChoiceChip(
                label: 'Ежедневно',
                selected: recurrence?.mode == RecurrenceMode.calendar &&
                    recurrence?.unit == RecurrenceUnit.daily,
                onTap: () => patchTask(<String, Object?>{
                  'recurrenceJson': const RecurrenceRule(
                    mode: RecurrenceMode.calendar,
                    unit: RecurrenceUnit.daily,
                  ).toJsonString(),
                }),
              ),
              PropertyChoiceChip(
                label: 'Еженедельно',
                selected: recurrence?.mode == RecurrenceMode.calendar &&
                    recurrence?.unit == RecurrenceUnit.weekly,
                onTap: () {
                  final anchorWd = (scheduled ?? deadline ?? today).weekday;
                  patchTask(<String, Object?>{
                    'recurrenceJson': RecurrenceRule(
                      mode: RecurrenceMode.calendar,
                      unit: RecurrenceUnit.weekly,
                      weekdays: <int>[anchorWd],
                    ).toJsonString(),
                  });
                },
              ),
              PropertyChoiceChip(
                label: 'Ежемесячно',
                selected: recurrence?.mode == RecurrenceMode.calendar &&
                    recurrence?.unit == RecurrenceUnit.monthly,
                onTap: () => patchTask(<String, Object?>{
                  'recurrenceJson': _buildMonthlyRule(
                    task: task,
                    anchor: RecurrenceDateAnchor.fixed,
                  ).toJsonString(),
                }),
              ),
              PropertyChoiceChip(
                label: 'Ежегодно',
                selected: recurrence?.mode == RecurrenceMode.calendar &&
                    recurrence?.unit == RecurrenceUnit.yearly,
                onTap: () => patchTask(<String, Object?>{
                  'recurrenceJson': const RecurrenceRule(
                    mode: RecurrenceMode.calendar,
                    unit: RecurrenceUnit.yearly,
                  ).toJsonString(),
                }),
              ),
              PropertyChoiceChip(
                label: 'Через 3 дн. после',
                selected: recurrence?.mode == RecurrenceMode.afterCompletion &&
                    recurrence?.interval == 3,
                onTap: () => patchTask(<String, Object?>{
                  'recurrenceJson': const RecurrenceRule(
                    mode: RecurrenceMode.afterCompletion,
                    unit: RecurrenceUnit.daily,
                    interval: 3,
                  ).toJsonString(),
                }),
              ),
            ],
          ),
          if (recurrence != null &&
              recurrence.mode == RecurrenceMode.calendar &&
              recurrence.unit == RecurrenceUnit.weekly) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Дни недели',
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: <Widget>[
                for (var wd = 1; wd <= 7; wd++)
                  PropertyChoiceChip(
                    label: LocalDate.shortWeekdayNames[wd - 1],
                    selected: recurrence.weekdays.contains(wd),
                    onTap: () {
                      final nextDays = Set<int>.from(recurrence.weekdays);
                      if (!nextDays.add(wd)) nextDays.remove(wd);
                      final sorted = nextDays.toList()..sort();
                      patchTask(<String, Object?>{
                        'recurrenceJson': RecurrenceRule(
                          mode: RecurrenceMode.calendar,
                          unit: RecurrenceUnit.weekly,
                          interval: recurrence.interval,
                          weekdays: sorted,
                        ).toJsonString(),
                      });
                    },
                  ),
              ],
            ),
          ],
          if (recurrence != null &&
              recurrence.mode == RecurrenceMode.calendar &&
              recurrence.unit == RecurrenceUnit.monthly) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Режим дат месяца',
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final anchor in RecurrenceDateAnchor.values)
                  PropertyChoiceChip(
                    label: anchor.label,
                    selected: recurrence.dateAnchor == anchor,
                    onTap: () => patchTask(<String, Object?>{
                      'recurrenceJson': _buildMonthlyRule(
                        task: task,
                        anchor: anchor,
                        explicitDayOfMonth:
                            anchor == RecurrenceDateAnchor.relative
                                ? scheduled?.day
                                : recurrence.dayOfMonth,
                        explicitDeadlineDay:
                            anchor == RecurrenceDateAnchor.relative
                                ? deadline?.day
                                : recurrence.deadlineDayOfMonth,
                      ).toJsonString(),
                    }),
                  ),
                PropertyChoiceChip(
                  label: '1-й день',
                  selected: recurrence.dayOfMonth == 1 ||
                      recurrence.deadlineDayOfMonth == 1,
                  onTap: () {
                    final isFirst = recurrence.dayOfMonth == 1 ||
                        recurrence.deadlineDayOfMonth == 1;
                    patchTask(<String, Object?>{
                      'recurrenceJson': _buildMonthlyRule(
                        task: task,
                        anchor: RecurrenceDateAnchor.fixed,
                        explicitDayOfMonth: isFirst
                            ? scheduled?.day
                            : ((scheduled != null || deadline == null)
                                ? 1
                                : null),
                        explicitDeadlineDay: isFirst
                            ? deadline?.day
                            : (deadline != null ? 1 : null),
                      ).toJsonString(),
                    });
                  },
                ),
                PropertyChoiceChip(
                  label: 'Последний день',
                  selected: recurrence.dayOfMonth == -1 ||
                      recurrence.deadlineDayOfMonth == -1,
                  onTap: () {
                    final isLast = recurrence.dayOfMonth == -1 ||
                        recurrence.deadlineDayOfMonth == -1;
                    patchTask(<String, Object?>{
                      'recurrenceJson': _buildMonthlyRule(
                        task: task,
                        anchor: RecurrenceDateAnchor.fixed,
                        explicitDayOfMonth: isLast
                            ? scheduled?.day
                            : ((scheduled != null || deadline == null)
                                ? -1
                                : null),
                        explicitDeadlineDay: isLast
                            ? deadline?.day
                            : (deadline != null ? -1 : null),
                      ).toJsonString(),
                    });
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTagsEditor(
    AppColors c, {
    required Task task,
    required List<Tag> tags,
    required Set<String> attachedTagIds,
    required dynamic repo,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 24, top: 4, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (tags.isNotEmpty) ...<Widget>[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final tag in tags)
                  PropertyChoiceChip(
                    label: '#${tag.name}',
                    colorToken: tag.colorToken,
                    selected: attachedTagIds.contains(tag.id),
                    onTap: () => repo.setTaskTag(
                      taskId: task.id,
                      tagId: tag.id,
                      attached: !attachedTagIds.contains(tag.id),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          AppInput(
            controller: _newTagController,
            compact: true,
            hintText: '+ Новый тег и Enter',
            onSubmitted: (value) async {
              final clean = value.trim().replaceFirst(RegExp(r'^#'), '');
              if (clean.isEmpty) return;
              _newTagController.clear();
              final tagId = await repo.ensureTag(clean);
              await repo.setTaskTag(
                taskId: task.id,
                tagId: tagId,
                attached: true,
              );
            },
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSubtasksSection(
    AppColors c,
    Task task,
    List<Subtask> taskSubtasks,
    dynamic repo,
    bool canEdit,
    String editDenial,
  ) {
    final doneCount = taskSubtasks.where((s) => s.isDone).length;
    return <Widget>[
      Row(
        children: <Widget>[
          Text('Подзадачи', style: AppTypography.sectionTitle(c)),
          if (taskSubtasks.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            Text(
              '$doneCount/${taskSubtasks.length}',
              style: AppTypography.meta(c).copyWith(color: c.textSecondary),
            ),
          ],
          if (!canEdit) ...<Widget>[
            const SizedBox(width: 6),
            Tooltip(
              message: editDenial,
              child: Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: c.textMuted,
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 8),
      if (taskSubtasks.isNotEmpty)
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: taskSubtasks.length,
          onReorderItem: (oldIndex, newIndex) async {
            if (!canEdit) return;
            final list = List<Subtask>.from(taskSubtasks);
            if (oldIndex == newIndex ||
                oldIndex < 0 ||
                oldIndex >= list.length ||
                newIndex < 0 ||
                newIndex >= list.length) {
              return;
            }
            final moved = list.removeAt(oldIndex);
            list.insert(newIndex, moved);
            final prevKey =
                newIndex > 0 ? list[newIndex - 1].sortOrder : null;
            final nextKey = newIndex < list.length - 1
                ? list[newIndex + 1].sortOrder
                : null;
            final newKey = FractionalIndex.between(prevKey, nextKey);
            await repo.reorderSubtask(
              subtaskId: moved.id,
              newSortOrder: newKey,
            );
          },
          itemBuilder: (context, index) {
            final sub = taskSubtasks[index];
            return Padding(
              key: Key('subtask_${sub.id}'),
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  if (canEdit)
                    ReorderableDragStartListener(
                      index: index,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: 4,
                            top: 2,
                            bottom: 2,
                          ),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            size: 14,
                            color: c.textMuted,
                          ),
                        ),
                      ),
                    ),
                  AppCheckbox(
                    value: sub.isDone,
                    size: 16,
                    onChanged:
                        canEdit ? (_) => repo.toggleSubtask(sub) : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      sub.title,
                      style: AppTypography.bodyDesktop(c).copyWith(
                        fontSize: 13.5,
                        color: sub.isDone ? c.textMuted : c.textPrimary,
                        decoration:
                            sub.isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (canEdit)
                    GestureDetector(
                      onTap: () async {
                        final confirmed = await showConfirmDeleteDialog(
                          context,
                          title: 'Удалить подзадачу «${sub.title}»?',
                          message: 'Это действие нельзя отменить.',
                        );
                        if (!confirmed) return;
                        await repo.deleteSubtask(sub.id);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: c.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      if (canEdit)
        AppInput(
          controller: _subtaskController,
          compact: true,
          errorText: _subtaskError,
          hintText: '+ Добавить подзадачу',
          onChanged: (_) {
            if (_subtaskError != null) {
              setState(() => _subtaskError = null);
            }
          },
          onSubmitted: (value) async {
            final clean = value.trim();
            if (clean.isEmpty || _submittingSubtask) return;
            setState(() {
              _submittingSubtask = true;
              _subtaskError = null;
            });
            try {
              await repo.addSubtask(taskId: task.id, title: clean);
              if (!mounted) return;
              _subtaskController.clear();
            } catch (_) {
              if (!mounted) return;
              setState(() => _subtaskError = 'Не удалось добавить');
            } finally {
              if (mounted) {
                setState(() => _submittingSubtask = false);
              }
            }
          },
        ),
    ];
  }
}

class _DateInlineValue extends StatelessWidget {
  final LocalDate? date;
  final LocalDate today;
  final bool enabled;
  final String emptyLabel;
  final Color? accentColor;
  final IconData? leadingIcon;
  final VoidCallback onPick;
  final VoidCallback onToday;
  final VoidCallback onTomorrow;
  final VoidCallback? onClear;

  const _DateInlineValue({
    required this.date,
    required this.today,
    required this.emptyLabel,
    required this.onPick,
    required this.onToday,
    required this.onTomorrow,
    this.enabled = true,
    this.accentColor,
    this.leadingIcon,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = date == null
        ? emptyLabel
        : date!.formatRelativeRussian(relativeTo: today);
    return AppPopupMenuButton<String>(
      enabled: enabled,
      color: c.cardSurface,
      padding: EdgeInsets.zero,
      onSelected: (choice) {
        switch (choice) {
          case 'today':
            onToday();
          case 'tomorrow':
            onTomorrow();
          case 'pick':
            onPick();
          case 'clear':
            onClear?.call();
        }
      },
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
        if (onClear != null) ...<PopupMenuEntry<String>>[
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
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (leadingIcon != null) ...<Widget>[
            Icon(
              leadingIcon,
              size: 14,
              color: accentColor ?? c.textSecondary,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTypography.meta(c).copyWith(
              color: accentColor ??
                  (date != null ? c.textPrimary : c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _FlagToggleChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback? onTap;

  const _FlagToggleChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: active
                  ? activeColor.withValues(alpha: 0.14)
                  : c.controlSurface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: active
                    ? activeColor.withValues(alpha: 0.55)
                    : c.borderSubtle,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 13, color: active ? activeColor : c.textMuted),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppTypography.meta(c).copyWith(
                    fontSize: 11.5,
                    color: active ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
