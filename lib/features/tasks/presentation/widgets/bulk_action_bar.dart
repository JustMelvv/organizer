import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/utils/uuid_v7.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../multiwork/multiwork_providers.dart';
import '../../data/task_repository.dart';
import '../../domain/mixed_value_model.dart';
import '../../domain/task_models.dart';
import '../tasks_providers.dart';
import 'project_area_dialogs.dart';

/// Floating contextual bulk-actions bar displayed over the work area when one
/// or more tasks are selected (§2).
class BulkActionBar extends ConsumerStatefulWidget {
  final List<Task> selectedTasks;
  final VoidCallback onEdit;
  final VoidCallback onClear;
  final Map<String, Project> projectsById;
  final Map<String, List<Tag>> tagsByTaskId;
  final VoidCallback? onActionCompleted;

  const BulkActionBar({
    super.key,
    required this.selectedTasks,
    required this.onEdit,
    required this.onClear,
    this.projectsById = const <String, Project>{},
    this.tagsByTaskId = const <String, List<Tag>>{},
    this.onActionCompleted,
  });

  @override
  ConsumerState<BulkActionBar> createState() => _BulkActionBarState();
}

class _BulkActionBarState extends ConsumerState<BulkActionBar> {
  bool _busy = false;

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: AppTypography.tabular(
            TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 13,
            ),
          ),
        ),
        action: action,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _copyAsMarkdown() async {
    final tasks = widget.selectedTasks;
    if (tasks.isEmpty) return;
    final md = TaskRepository.formatTasksAsMarkdown(
      tasks,
      projectsById: widget.projectsById,
      tagsByTaskId: widget.tagsByTaskId,
      relativeTo: LocalDate.today(),
    );
    try {
      await Clipboard.setData(ClipboardData(text: md));
      _showSnack('Скопировано задач: ${tasks.length}');
    } catch (_) {
      _showSnack(
        'Не удалось скопировать',
        action: SnackBarAction(
          label: 'Повторить',
          onPressed: _copyAsMarkdown,
        ),
      );
    }
  }

  Future<void> _completeOpenTasks() async {
    if (_busy) return;
    final repo = ref.read(taskRepositoryProvider);
    final today = LocalDate.today();
    final openTasks = widget.selectedTasks
        .where((t) => !t.isEvent && !TaskStatus.fromValue(t.status).isClosed)
        .toList(growable: false);
    if (openTasks.isEmpty) return;

    final editable = <Task>[];
    var deniedCount = 0;
    for (final t in openTasks) {
      final access = ref.read(projectAccessEvaluatorProvider(t.projectId));
      if (access.canEdit) {
        editable.add(t);
      } else {
        deniedCount++;
      }
    }
    if (editable.isEmpty) {
      _showSnack('Нет права «Редактирует» для выбранных задач');
      return;
    }

    setState(() => _busy = true);
    final logicalId = UuidV7.generate();
    var doneCount = 0;
    final failedIds = <String>{};
    try {
      for (final task in editable) {
        try {
          final access =
              ref.read(projectAccessEvaluatorProvider(task.projectId));
          await repo.toggleTaskCompletion(
            task,
            today: today,
            actorMemberId: access.currentMemberId,
            actorNickname: access.currentNickname,
            logicalChangeId: logicalId,
          );
          doneCount++;
        } catch (_) {
          failedIds.add(task.id);
        }
      }
      if (!mounted) return;
      if (failedIds.isEmpty) {
        ref.read(taskSelectionControllerProvider.notifier).clear();
        widget.onActionCompleted?.call();
        if (deniedCount > 0) {
          _showSnack('Выполнено: $doneCount · пропущено без прав: $deniedCount');
        } else {
          _showSnack('Выполнено задач: $doneCount');
        }
      } else {
        ref
            .read(taskSelectionControllerProvider.notifier)
            .intersectVisible(failedIds);
        _showSnack(
          'Выполнено $doneCount из ${editable.length}. Не удалось обновить ${failedIds.length}.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSelectedTasks() async {
    if (_busy) return;
    final tasks = widget.selectedTasks.where((t) => !t.isEvent).toList();
    if (tasks.isEmpty) return;

    final deletable = <Task>[];
    var deniedCount = 0;
    for (final t in tasks) {
      final access = ref.read(projectAccessEvaluatorProvider(t.projectId));
      if (access.canDelete) {
        deletable.add(t);
      } else {
        deniedCount++;
      }
    }
    if (deletable.isEmpty) {
      _showSnack('Нет права «Удаляет» для выбранных задач');
      return;
    }

    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Удалить ${formatTasksCountRu(deletable.length)}?',
      message: deniedCount > 0
          ? 'Задачи будут перемещены в корзину. Пропущено без права удаления: $deniedCount.'
          : 'Выбранные задачи можно будет восстановить из корзины.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    final repo = ref.read(taskRepositoryProvider);
    final logicalId = UuidV7.generate();
    var deletedCount = 0;
    final failedIds = <String>{};
    try {
      for (final task in deletable) {
        try {
          final access =
              ref.read(projectAccessEvaluatorProvider(task.projectId));
          await repo.deleteTask(
            task.id,
            actorMemberId: access.currentMemberId,
            actorNickname: access.currentNickname,
            logicalChangeId: logicalId,
          );
          deletedCount++;
        } catch (_) {
          failedIds.add(task.id);
        }
      }
      if (!mounted) return;
      if (failedIds.isEmpty) {
        ref.read(taskSelectionControllerProvider.notifier).clear();
        widget.onActionCompleted?.call();
        _showSnack('Удалено задач: $deletedCount');
      } else {
        ref
            .read(taskSelectionControllerProvider.notifier)
            .intersectVisible(failedIds);
        _showSnack(
          'Удалено $deletedCount из ${deletable.length}. Не удалось удалить ${failedIds.length}.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = widget.selectedTasks.length;
    if (total == 0) return const SizedBox.shrink();

    final openCount = widget.selectedTasks
        .where((t) => !t.isEvent && !TaskStatus.fromValue(t.status).isClosed)
        .length;
    final completeLabel = openCount == total
        ? 'Выполнить'
        : (openCount > 0 ? 'Выполнить: $openCount из $total' : 'Выполнить');
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final countLabel = '$total выбрано';

    return Semantics(
      container: true,
      label: 'Действия с выбранными задачами: $countLabel',
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? (constraints.maxWidth - (isMobile ? 24 : 32)).clamp(200.0, 960.0)
              : 720.0;
          final narrow = maxW < 460;
          final compactIcons = !narrow && maxW < 680;

          final clearButton = AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Снять выделение',
            onPressed: _busy ? null : widget.onClear,
            backgroundColor: Colors.transparent,
            borderColor: Colors.transparent,
          );

          final countWidget = Text(
            countLabel,
            style: AppTypography.meta(c).copyWith(
              color: c.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          );

          final editButton = AppButton(
            label: 'Редактировать',
            icon: Icons.edit_outlined,
            variant: AppButtonVariant.primary,
            size: AppButtonSize.sm,
            onPressed: _busy ? null : widget.onEdit,
          );

          final copyButton = compactIcons
              ? AppIconButton(
                  icon: Icons.content_copy_rounded,
                  tooltip: 'Копировать .md',
                  onPressed: _busy ? null : _copyAsMarkdown,
                  backgroundColor: Colors.transparent,
                  borderColor: Colors.transparent,
                )
              : AppButton(
                  label: 'Копировать .md',
                  icon: Icons.content_copy_rounded,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed: _busy ? null : _copyAsMarkdown,
                );

          final completeButton = compactIcons
              ? AppIconButton(
                  icon: Icons.done_all_rounded,
                  tooltip: completeLabel,
                  onPressed:
                      (_busy || openCount == 0) ? null : _completeOpenTasks,
                  backgroundColor: Colors.transparent,
                  borderColor: Colors.transparent,
                )
              : AppButton(
                  label: completeLabel,
                  icon: Icons.done_all_rounded,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed:
                      (_busy || openCount == 0) ? null : _completeOpenTasks,
                );

          final deleteButton = compactIcons
              ? AppIconButton(
                  icon: Icons.delete_rounded,
                  tooltip: 'Удалить',
                  iconColor: c.semanticDanger,
                  onPressed: _busy ? null : _deleteSelectedTasks,
                  backgroundColor: Colors.transparent,
                  borderColor: Colors.transparent,
                )
              : AppButton(
                  label: 'Удалить',
                  icon: Icons.delete_rounded,
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed: _busy ? null : _deleteSelectedTasks,
                );

          final Widget inner;
          if (narrow) {
            inner = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    countWidget,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: editButton,
                      ),
                    ),
                    const SizedBox(width: 4),
                    clearButton,
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    Expanded(
                      child: _NarrowBarAction(
                        icon: Icons.content_copy_rounded,
                        label: 'Копировать .md',
                        onPressed: _busy ? null : _copyAsMarkdown,
                      ),
                    ),
                    Expanded(
                      child: _NarrowBarAction(
                        icon: Icons.done_all_rounded,
                        label: openCount > 0 && openCount < total
                            ? '$openCount из $total'
                            : 'Выполнить',
                        tooltip: completeLabel,
                        onPressed: (_busy || openCount == 0)
                            ? null
                            : _completeOpenTasks,
                      ),
                    ),
                    Expanded(
                      child: _NarrowBarAction(
                        icon: Icons.delete_rounded,
                        label: 'Удалить',
                        color: c.semanticDanger,
                        onPressed: _busy ? null : _deleteSelectedTasks,
                      ),
                    ),
                  ],
                ),
              ],
            );
          } else {
            inner = Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(left: 6, right: 4),
                  child: countWidget,
                ),
                const SizedBox(width: 8),
                editButton,
                const SizedBox(width: 8),
                copyButton,
                const SizedBox(width: 4),
                completeButton,
                const SizedBox(width: 4),
                deleteButton,
                const SizedBox(width: 4),
                clearButton,
              ],
            );
          }

          return TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: AppSpacing.anim(context, AppSpacing.animStandard),
            curve: AppSpacing.animCurve,
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 4),
                child: child,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: maxW,
                minHeight: isMobile ? 64 : 52,
              ),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.bgSurface2,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusModal),
                  border: Border.all(color: c.borderStrong, width: 1),
                ),
                child: inner,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NarrowBarAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? tooltip;
  final Color? color;
  final VoidCallback? onPressed;

  const _NarrowBarAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null;
    final fg = enabled
        ? (color ?? c.textSecondary)
        : c.textMuted.withValues(alpha: 0.45);
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip ?? label,
      child: Tooltip(
        message: tooltip ?? label,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.touchTargetMobile,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 19, color: fg),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      fontSize: 11,
                      color: enabled ? (color ?? c.textPrimary) : fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
