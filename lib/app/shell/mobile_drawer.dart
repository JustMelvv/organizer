import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_brand_mark.dart';
import '../../core/widgets/app_controls.dart';
import '../../core/widgets/color_dot.dart';
import '../../data/db/app_database.dart';
import '../../features/goals/presentation/goals_providers.dart';
import '../../features/habits/presentation/habits_providers.dart';
import '../../features/multiwork/multiwork_providers.dart';
import '../../features/multiwork/multiwork_repository.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/project_area_dialogs.dart';
import '../state/ui_prefs_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'sync_status_indicator.dart';

/// Slide-out drawer on Android for projects, areas, Syncthing status, and settings.
class MobileDrawer extends ConsumerWidget {
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenArchive;
  final VoidCallback? onOpenCommandPalette;
  final VoidCallback? onOpenQuickCapture;

  const MobileDrawer({
    super.key,
    required this.onOpenSettings,
    this.onOpenArchive,
    this.onOpenCommandPalette,
    this.onOpenQuickCapture,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final uiPrefs = ref.watch(uiPrefsProvider);
    final activeScope = ref.watch(taskListScopeProvider);
    final repo = ref.read(taskRepositoryProvider);
    final areaById = <String, Area>{for (final a in areas) a.id: a};
    final projectById = <String, Project>{for (final p in projects) p.id: p};
    final orderedScopeKeys = uiPrefs.resolvedScopeKeys(
      areaIds: areas.map((a) => a.id),
      projectIds: projects.map((p) => p.id),
    );
    final orderedAreaIds = <String>[
      for (final k in orderedScopeKeys)
        if (k.startsWith('area:') && areaById.containsKey(k.substring(5)))
          k.substring(5),
    ];
    final orderedProjects = <Project>[
      for (final k in orderedScopeKeys)
        if (k.startsWith('project:') && projectById.containsKey(k.substring(8)))
          projectById[k.substring(8)]!,
    ];
    final projectsByArea = <String, List<Project>>{};
    final unassignedProjects = <Project>[];
    for (final proj in orderedProjects) {
      if (proj.areaId != null && areaById.containsKey(proj.areaId)) {
        projectsByArea.putIfAbsent(proj.areaId!, () => <Project>[]).add(proj);
      } else {
        unassignedProjects.add(proj);
      }
    }
    final collapsedAreaIds = uiPrefs.collapsedAreaIds.toSet();

    return Drawer(
      width: 280,
      backgroundColor: c.bgSurface1,
      child: Container(
        decoration: BoxDecoration(
          color: c.bgSurface1,
          border: Border(
            right: BorderSide(color: c.borderSubtle, width: 1),
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Row(
                  children: <Widget>[
                    const AppBrandMark(size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Organizer',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpenQuickCapture != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    0,
                    14,
                    onOpenCommandPalette != null ? 8 : 12,
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Scaffold.maybeOf(context)?.closeDrawer();
                      onOpenQuickCapture!();
                    },
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.controlSurface,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                        border: Border.all(
                          color: c.borderStrong,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.add_rounded,
                            size: 19,
                            color: c.textPrimary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Новая задача',
                            style: AppTypography.bodyMobile(c).copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (onOpenCommandPalette != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Scaffold.maybeOf(context)?.closeDrawer();
                      onOpenCommandPalette!();
                    },
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.controlSurface,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusControl,
                        ),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Поиск...',
                              style: AppTypography.bodyMobile(c).copyWith(
                                fontSize: 14,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Divider(color: c.borderSubtle, height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Сферы и проекты',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                        AppPopupMenuButton<String>(
                          color: c.cardSurface,
                          tooltip: 'Создать проект или сферу',
                          padding: EdgeInsets.zero,
                          borderRadius: BorderRadius.circular(8),
                          onSelected: (action) {
                            if (action == 'new_area') {
                              showCreateAreaDialog(
                                context,
                                onSubmit: (name, color) async {
                                  final id = await repo.createArea(
                                    name: name,
                                    colorToken: color,
                                  );
                                  ref
                                      .read(taskListScopeProvider.notifier)
                                      .setScope(TaskListScope.area(id));
                                  if (context.mounted) {
                                    Scaffold.maybeOf(context)?.closeDrawer();
                                    context.go('/tasks');
                                  }
                                },
                              );
                            } else if (action == 'new_project' ||
                                action == 'join_project') {
                              showCreateProjectDialog(
                                context,
                                areas: areas,
                                openJoinTab: action == 'join_project',
                                initialAreaId: activeScope.kind ==
                                        TaskScopeKind.area
                                    ? activeScope.targetId
                                    : null,
                                onSubmit: (name, color, areaId) async {
                                  final id = await repo.createProject(
                                    name: name,
                                    colorToken: color,
                                    areaId: areaId,
                                  );
                                  if (areaId != null) {
                                    ref
                                        .read(uiPrefsProvider.notifier)
                                        .setAreaCollapsed(areaId, false);
                                  }
                                  ref
                                      .read(taskListScopeProvider.notifier)
                                      .setScope(TaskListScope.project(id));
                                  if (context.mounted) {
                                    Scaffold.maybeOf(context)?.closeDrawer();
                                    context.go('/tasks');
                                  }
                                },
                                onJoinedProject: (id) {
                                  ref
                                      .read(taskListScopeProvider.notifier)
                                      .setScope(TaskListScope.project(id));
                                  if (context.mounted) {
                                    Scaffold.maybeOf(context)?.closeDrawer();
                                    context.go('/tasks');
                                  }
                                },
                              );
                            }
                          },
                          itemBuilder: (_) => <PopupMenuEntry<String>>[
                            PopupMenuItem<String>(
                              value: 'new_project',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.create_new_folder_outlined,
                                    size: 16,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Новый проект',
                                    style: AppTypography.bodyDesktop(c),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'new_area',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.workspaces_outlined,
                                    size: 16,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Новая сфера',
                                    style: AppTypography.bodyDesktop(c),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuDivider(),
                            PopupMenuItem<String>(
                              value: 'join_project',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.group_add_outlined,
                                    size: 16,
                                    color: c.textSecondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Войти по коду',
                                    style: AppTypography.bodyDesktop(c),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: Center(
                              child: Icon(
                                Icons.add_rounded,
                                size: 19,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (areas.isEmpty && projects.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.bgSurface2,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusControl,
                          ),
                          border: Border.all(color: c.borderSubtle, width: 1),
                        ),
                        child: Text(
                          'Нажмите «+» выше, чтобы создать сферу или проект.',
                          style: AppTypography.meta(c),
                        ),
                      )
                    else ...<Widget>[
                      for (final areaId in orderedAreaIds)
                        Builder(
                          builder: (ctx) {
                            final area = areaById[areaId]!;
                            final areaKey = 'area:$areaId';
                            final childProjects =
                                projectsByArea[areaId] ?? const <Project>[];
                            final isAreaCollapsed =
                                collapsedAreaIds.contains(areaId);
                            final areaScope = TaskListScope.area(areaId);

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _DrawerNavRow(
                                  label: area.name,
                                  colorToken: area.colorToken,
                                  reserveExpandSpace: true,
                                  hasChildren: childProjects.isNotEmpty,
                                  isExpanded: !isAreaCollapsed,
                                  onToggleExpand: childProjects.isNotEmpty
                                      ? () => ref
                                          .read(uiPrefsProvider.notifier)
                                          .toggleAreaCollapsed(areaId)
                                      : null,
                                  onTap: () {
                                    ref
                                        .read(taskListScopeProvider.notifier)
                                        .setScope(areaScope);
                                    Scaffold.maybeOf(context)?.closeDrawer();
                                    context.go('/tasks');
                                  },
                                  onEdit: () => showEditAreaDialog(
                                    context,
                                    area: area,
                                    onSubmit: (name, color) => repo.updateArea(
                                      area.id,
                                      name: name,
                                      colorToken: color,
                                    ),
                                    onDelete: () async {
                                      final confirmed =
                                          await showConfirmDeleteDialog(
                                        context,
                                        title: 'Удалить сферу «${area.name}»?',
                                        message:
                                            'Сфера будет удалена. Проекты и задачи сохранятся.',
                                      );
                                      if (!confirmed || !context.mounted) {
                                        return false;
                                      }
                                      if (activeScope == areaScope) {
                                        ref
                                            .read(
                                              taskListScopeProvider.notifier,
                                            )
                                            .setScope(
                                              const TaskListScope.inbox(),
                                            );
                                      }
                                      if (ref.read(
                                              selectedHabitAreaFilterProvider) ==
                                          area.id) {
                                        ref
                                            .read(
                                              selectedHabitAreaFilterProvider
                                                  .notifier,
                                            )
                                            .select(null);
                                      }
                                      if (ref.read(
                                              selectedGoalAreaFilterProvider) ==
                                          area.id) {
                                        ref
                                            .read(
                                              selectedGoalAreaFilterProvider
                                                  .notifier,
                                            )
                                            .select(null);
                                      }
                                      ref
                                          .read(uiPrefsProvider.notifier)
                                          .removeScopeKey(areaKey);
                                      await repo.deleteArea(area.id);
                                      return true;
                                    },
                                  ),
                                ),
                                if (!isAreaCollapsed)
                                  for (final proj in childProjects)
                                    _DrawerNavRow(
                                      label: proj.name,
                                      colorToken: proj.colorToken,
                                      isMultiwork: proj.isMultiwork,
                                      indent: 22,
                                      reserveExpandSpace: true,
                                      onTap: () {
                                        ref
                                            .read(
                                              taskListScopeProvider.notifier,
                                            )
                                            .setScope(
                                              TaskListScope.project(proj.id),
                                            );
                                        Scaffold.maybeOf(context)?.closeDrawer();
                                        context.go('/tasks');
                                      },
                                      onEdit: () => showEditProjectDialog(
                                        context,
                                        project: proj,
                                        areas: areas,
                                        onSubmit: (
                                          name,
                                          color,
                                          nextAreaId,
                                        ) async {
                                          await repo.updateProject(
                                            proj.id,
                                            name: name,
                                            colorToken: color,
                                            areaId: nextAreaId,
                                            updateAreaId: true,
                                          );
                                          if (nextAreaId != null) {
                                            ref
                                                .read(uiPrefsProvider.notifier)
                                                .setAreaCollapsed(
                                                  nextAreaId,
                                                  false,
                                                );
                                          }
                                        },
                                        onDelete: () async {
                                          final isMemberOnly =
                                              MultiworkRepository
                                                  .isNonOwnerMember(proj);
                                          final confirmed =
                                              await showConfirmDeleteDialog(
                                            context,
                                            title: isMemberOnly
                                                ? 'Удалить проект «${proj.name}» только у вас?'
                                                : 'Удалить проект «${proj.name}»?',
                                            message: isMemberOnly
                                                ? 'Проект и его задачи будут удалены только на этом устройстве. Он останется у владельца и других участников.'
                                                : 'Проект и его секции будут удалены. Задачи сохранятся.',
                                          );
                                          if (!confirmed || !context.mounted) {
                                            return false;
                                          }
                                          if (activeScope ==
                                              TaskListScope.project(proj.id)) {
                                            ref
                                                .read(
                                                  taskListScopeProvider
                                                      .notifier,
                                                )
                                                .setScope(
                                                  const TaskListScope.inbox(),
                                                );
                                          }
                                          ref
                                              .read(uiPrefsProvider.notifier)
                                              .removeScopeKey(
                                                'project:${proj.id}',
                                              );
                                          if (isMemberOnly) {
                                            await ref
                                                .read(
                                                    multiworkRepositoryProvider)
                                                .removeProjectLocally(proj.id);
                                          } else {
                                            await repo.deleteProject(proj.id);
                                          }
                                          return true;
                                        },
                                      ),
                                    ),
                              ],
                            );
                          },
                        ),
                      for (final proj in unassignedProjects)
                        Builder(
                          builder: (ctx) {
                            final projScope = TaskListScope.project(proj.id);
                            return _DrawerNavRow(
                              label: proj.name,
                              colorToken: proj.colorToken,
                              isMultiwork: proj.isMultiwork,
                              reserveExpandSpace: true,
                              onTap: () {
                                ref
                                    .read(taskListScopeProvider.notifier)
                                    .setScope(projScope);
                                Scaffold.maybeOf(context)?.closeDrawer();
                                context.go('/tasks');
                              },
                              onEdit: () => showEditProjectDialog(
                                context,
                                project: proj,
                                areas: areas,
                                onSubmit: (name, color, nextAreaId) async {
                                  await repo.updateProject(
                                    proj.id,
                                    name: name,
                                    colorToken: color,
                                    areaId: nextAreaId,
                                    updateAreaId: true,
                                  );
                                  if (nextAreaId != null) {
                                    ref
                                        .read(uiPrefsProvider.notifier)
                                        .setAreaCollapsed(nextAreaId, false);
                                  }
                                },
                                onDelete: () async {
                                  final isMemberOnly =
                                      MultiworkRepository.isNonOwnerMember(proj);
                                  final confirmed =
                                      await showConfirmDeleteDialog(
                                    context,
                                    title: isMemberOnly
                                        ? 'Удалить проект «${proj.name}» только у вас?'
                                        : 'Удалить проект «${proj.name}»?',
                                    message: isMemberOnly
                                        ? 'Проект и его задачи будут удалены только на этом устройстве. Он останется у владельца и других участников.'
                                        : 'Проект и его секции будут удалены. Задачи сохранятся.',
                                  );
                                  if (!confirmed || !context.mounted) {
                                    return false;
                                  }
                                  if (activeScope == projScope) {
                                    ref
                                        .read(taskListScopeProvider.notifier)
                                        .setScope(const TaskListScope.inbox());
                                  }
                                  ref
                                      .read(uiPrefsProvider.notifier)
                                      .removeScopeKey('project:${proj.id}');
                                  if (isMemberOnly) {
                                    await ref
                                        .read(multiworkRepositoryProvider)
                                        .removeProjectLocally(proj.id);
                                  } else {
                                    await repo.deleteProject(proj.id);
                                  }
                                  return true;
                                },
                              ),
                            );
                          },
                        ),
                    ],
                  ],
                ),
              ),
              Divider(color: c.borderSubtle, height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SyncStatusIndicator(
                      onTap: () {
                        Scaffold.maybeOf(context)?.closeDrawer();
                        onOpenSettings();
                      },
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Scaffold.maybeOf(context)?.closeDrawer();
                        if (onOpenArchive != null) {
                          onOpenArchive!();
                        } else {
                          context.go('/archive');
                        }
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: c.bgSurface2,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusControl,
                          ),
                          border: Border.all(color: c.borderSubtle, width: 1),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.archive_outlined,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Архив',
                              style: AppTypography.bodyMobile(c).copyWith(
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Scaffold.maybeOf(context)?.closeDrawer();
                        onOpenSettings();
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: c.bgSurface2,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusControl,
                          ),
                          border: Border.all(color: c.borderSubtle, width: 1),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.settings_outlined,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Настройки',
                              style: AppTypography.bodyMobile(c).copyWith(
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerNavRow extends StatelessWidget {
  final String label;
  final String? colorToken;
  final bool isMultiwork;
  final double indent;
  final bool reserveExpandSpace;
  final bool hasChildren;
  final bool isExpanded;
  final VoidCallback? onToggleExpand;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _DrawerNavRow({
    required this.label,
    required this.onTap,
    this.colorToken,
    this.isMultiwork = false,
    this.indent = 6,
    this.reserveExpandSpace = false,
    this.hasChildren = false,
    this.isExpanded = false,
    this.onToggleExpand,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accessibleLabel =
        isMultiwork ? '$label, командный проект' : label;
    final row = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.only(top: 4, bottom: 4, left: indent, right: 6),
        child: Row(
          children: <Widget>[
            if (reserveExpandSpace)
              SizedBox(
                width: 24,
                child: hasChildren && onToggleExpand != null
                    ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: onToggleExpand,
                        child: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_right_rounded,
                          size: 18,
                          color: c.textMuted,
                        ),
                      )
                    : null,
              ),
            ColorDot(token: colorToken, size: 7),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMobile(c).copyWith(fontSize: 14),
                    ),
                  ),
                  if (isMultiwork) ...<Widget>[
                    const SizedBox(width: 4),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.group_outlined,
                        size: 13,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onEdit != null)
              IconButton(
                onPressed: onEdit,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 17,
                  color: c.textSecondary,
                ),
                tooltip: 'Редактировать',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
          ],
        ),
      ),
    );
    if (!isMultiwork) {
      return row;
    }
    return Semantics(
      label: accessibleLabel,
      child: Tooltip(
        message: accessibleLabel,
        child: row,
      ),
    );
  }
}
