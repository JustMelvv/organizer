import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/app_brand_mark.dart';
import '../../core/widgets/color_dot.dart';
import '../../data/db/app_database.dart';
import '../../features/goals/presentation/goals_providers.dart';
import '../../features/habits/presentation/habits_providers.dart';
import '../../features/multiwork/multiwork_providers.dart';
import '../../features/multiwork/multiwork_repository.dart';
import '../../features/tasks/presentation/tasks_providers.dart';
import '../../features/tasks/presentation/widgets/project_area_dialogs.dart';
import '../../core/widgets/app_controls.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../module_registry.dart';
import '../state/ui_prefs_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'sync_status_indicator.dart';

/// Collapsible 236px sidebar for Windows/Desktop (`bgSurface1` + 1px right border).
class DesktopSidebar extends ConsumerWidget {
  final int currentBranchIndex;
  final bool collapsed;
  final ValueChanged<int> onSelectBranch;
  final VoidCallback onToggleCollapse;
  final VoidCallback onOpenSettings;
  final VoidCallback? onOpenArchive;
  final VoidCallback onOpenCommandPalette;
  final VoidCallback? onOpenQuickCapture;

  const DesktopSidebar({
    super.key,
    required this.currentBranchIndex,
    required this.collapsed,
    required this.onSelectBranch,
    required this.onToggleCollapse,
    required this.onOpenSettings,
    this.onOpenArchive,
    required this.onOpenCommandPalette,
    this.onOpenQuickCapture,
  });

  static const int settingsBranchIndex = 3;
  static const int tasksBranchIndex = 1;
  static const int archiveBranchIndex = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final width =
        collapsed ? AppSpacing.sidebarCollapsedWidth : AppSpacing.sidebarWidth;

    final inboxCount = ref.watch(inboxCountProvider);
    final areas = ref.watch(areasProvider).asData?.value ?? const <Area>[];
    final projects =
        ref.watch(projectsProvider).asData?.value ?? const <Project>[];
    final activeScope = ref.watch(taskListScopeProvider);
    final uiPrefs = ref.watch(uiPrefsProvider);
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

    return AnimatedContainer(
      duration: AppSpacing.anim(context, AppSpacing.animStandard),
      curve: AppSpacing.animCurve,
      width: width,
      decoration: BoxDecoration(
        color: c.bgSurface1,
        border: Border(right: BorderSide(color: c.borderSubtle, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _SidebarTopBar(
            collapsed: collapsed,
            onToggleCollapse: onToggleCollapse,
          ),
          if (onOpenQuickCapture != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                collapsed ? 8 : 10,
                4,
                collapsed ? 8 : 10,
                4,
              ),
              child: _NewTaskActionButton(
                collapsed: collapsed,
                onPressed: onOpenQuickCapture!,
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 8 : 10,
              vertical: 4,
            ),
            child: _SearchTriggerButton(
              collapsed: collapsed,
              onPressed: onOpenCommandPalette,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(horizontal: collapsed ? 8 : 10),
              children: <Widget>[
                for (final module in AppModuleRegistry.coreModules) ...<Widget>[
                  _SidebarNavItem(
                    icon: module.icon,
                    activeIcon: module.activeIcon,
                    label: module.label,
                    badgeCount:
                        module.branchIndex == tasksBranchIndex && inboxCount > 0
                            ? inboxCount
                            : null,
                    selected: currentBranchIndex == module.branchIndex,
                    collapsed: collapsed,
                    onTap: () => onSelectBranch(module.branchIndex),
                  ),
                  const SizedBox(height: 2),
                ],
                if (!collapsed) ...<Widget>[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(left: 10, right: 2),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Сферы и проекты',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.meta(c).copyWith(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: c.textMuted,
                            ),
                          ),
                        ),
                        AppPopupMenuButton<String>(
                          color: c.cardSurface,
                          tooltip: 'Создать проект или сферу',
                          padding: EdgeInsets.zero,
                          borderRadius: BorderRadius.circular(6),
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
                                  onSelectBranch(tasksBranchIndex);
                                },
                              );
                            } else if (action == 'new_project' ||
                                action == 'join_project') {
                              showCreateProjectDialog(
                                context,
                                areas: areas,
                                openJoinTab: action == 'join_project',
                                initialAreaId:
                                    activeScope.kind == TaskScopeKind.area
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
                                  onSelectBranch(tasksBranchIndex);
                                },
                                onJoinedProject: (id) {
                                  ref
                                      .read(taskListScopeProvider.notifier)
                                      .setScope(TaskListScope.project(id));
                                  onSelectBranch(tasksBranchIndex);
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
                            width: 24,
                            height: 24,
                            child: Center(
                              child: Icon(
                                Icons.add_rounded,
                                size: 16,
                                color: c.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final areaId in orderedAreaIds)
                    Builder(
                      builder: (ctx) {
                        final area = areaById[areaId]!;
                        final areaKey = 'area:$areaId';
                        final childProjects =
                            projectsByArea[areaId] ?? const <Project>[];
                        final isAreaCollapsed = collapsedAreaIds.contains(
                          areaId,
                        );
                        final areaScope = TaskListScope.area(areaId);
                        final isAreaSelected =
                            currentBranchIndex == tasksBranchIndex &&
                                activeScope == areaScope;

                        Future<bool> handleDeleteArea() async {
                          final confirmed = await showConfirmDeleteDialog(
                            ctx,
                            title: 'Удалить сферу «${area.name}»?',
                            message:
                                'Сфера будет удалена. Проекты и задачи в ней сохранятся.',
                          );
                          if (!confirmed) return false;
                          if (activeScope == areaScope) {
                            ref
                                .read(taskListScopeProvider.notifier)
                                .setScope(const TaskListScope.inbox());
                          }
                          if (ref.read(selectedHabitAreaFilterProvider) ==
                              area.id) {
                            ref
                                .read(selectedHabitAreaFilterProvider.notifier)
                                .select(null);
                          }
                          if (ref.read(selectedGoalAreaFilterProvider) ==
                              area.id) {
                            ref
                                .read(selectedGoalAreaFilterProvider.notifier)
                                .select(null);
                          }
                          ref
                              .read(uiPrefsProvider.notifier)
                              .removeScopeKey(areaKey);
                          await repo.deleteArea(area.id);
                          return true;
                        }

                        Future<void> handleEditArea() => showEditAreaDialog(
                              ctx,
                              area: area,
                              onSubmit: (name, color) => repo.updateArea(
                                area.id,
                                name: name,
                                colorToken: color,
                              ),
                              onDelete: handleDeleteArea,
                            );

                        Widget buildProjectRow(Project proj) {
                          final projKey = 'project:${proj.id}';
                          final projScope = TaskListScope.project(proj.id);
                          final isProjSelected =
                              currentBranchIndex == tasksBranchIndex &&
                                  activeScope == projScope;

                          Future<bool> handleDeleteProj() async {
                            final isMemberOnly =
                                MultiworkRepository.isNonOwnerMember(proj);
                            final confirmed = await showConfirmDeleteDialog(
                              ctx,
                              title: isMemberOnly
                                  ? 'Удалить проект «${proj.name}» только у вас?'
                                  : 'Удалить проект «${proj.name}»?',
                              message: isMemberOnly
                                  ? 'Проект и его задачи будут удалены только на этом устройстве. Он останется у владельца и других участников.'
                                  : 'Проект и его секции будут удалены. Задачи сохранятся.',
                            );
                            if (!confirmed) return false;
                            if (activeScope == projScope) {
                              ref
                                  .read(taskListScopeProvider.notifier)
                                  .setScope(const TaskListScope.inbox());
                            }
                            ref
                                .read(uiPrefsProvider.notifier)
                                .removeScopeKey(projKey);
                            if (isMemberOnly) {
                              await ref
                                  .read(multiworkRepositoryProvider)
                                  .removeProjectLocally(proj.id);
                            } else {
                              await repo.deleteProject(proj.id);
                            }
                            return true;
                          }

                          Future<void> handleEditProj() =>
                              showEditProjectDialog(
                                ctx,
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
                                onDelete: handleDeleteProj,
                              );

                          Widget buildItem({bool highlightDrop = false}) {
                            return _SidebarSubItem(
                              label: proj.name,
                              colorToken: proj.colorToken,
                              isMultiwork: proj.isMultiwork,
                              indent: 46,
                              selected: isProjSelected,
                              highlightDrop: highlightDrop,
                              onTap: () {
                                ref
                                    .read(taskListScopeProvider.notifier)
                                    .setScope(projScope);
                                onSelectBranch(tasksBranchIndex);
                              },
                              onEdit: handleEditProj,
                            );
                          }

                          return DragTarget<String>(
                            onWillAcceptWithDetails: (d) =>
                                d.data.startsWith('project:') &&
                                d.data != projKey,
                            onAcceptWithDetails: (d) async {
                              final draggedId = d.data.substring(8);
                              final draggedProj = projectById[draggedId];
                              if (draggedProj != null &&
                                  draggedProj.areaId != areaId) {
                                await repo.updateProject(
                                  draggedId,
                                  areaId: areaId,
                                  updateAreaId: true,
                                );
                              }
                              ref
                                  .read(uiPrefsProvider.notifier)
                                  .reorderGlobalScope(
                                    d.data,
                                    projKey,
                                    orderedScopeKeys,
                                  );
                            },
                            builder: (_, candidateData, _) {
                              final item = buildItem(
                                highlightDrop: candidateData.isNotEmpty,
                              );
                              return LongPressDraggable<String>(
                                data: projKey,
                                delay: const Duration(milliseconds: 280),
                                onDragStarted: () =>
                                    HapticFeedback.selectionClick(),
                                feedback: Material(
                                  color: Colors.transparent,
                                  child: SizedBox(
                                    width: AppSpacing.sidebarWidth - 20,
                                    child: Opacity(
                                      opacity: 0.9,
                                      child: buildItem(),
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.35,
                                  child: item,
                                ),
                                child: item,
                              );
                            },
                          );
                        }

                        Widget buildAreaRow({bool highlightDrop = false}) {
                          return _SidebarSubItem(
                            label: area.name,
                            colorToken: area.colorToken,
                            reserveExpandSpace: true,
                            hasChildren: childProjects.isNotEmpty,
                            isExpanded: !isAreaCollapsed,
                            trailingCount:
                                isAreaCollapsed && childProjects.isNotEmpty
                                    ? childProjects.length
                                    : null,
                            onToggleExpand: childProjects.isNotEmpty
                                ? () => ref
                                    .read(uiPrefsProvider.notifier)
                                    .toggleAreaCollapsed(areaId)
                                : null,
                            selected: isAreaSelected,
                            highlightDrop: highlightDrop,
                            onTap: () {
                              ref
                                  .read(taskListScopeProvider.notifier)
                                  .setScope(areaScope);
                              onSelectBranch(tasksBranchIndex);
                            },
                            onEdit: handleEditArea,
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            DragTarget<String>(
                              onWillAcceptWithDetails: (d) =>
                                  d.data != areaKey &&
                                  (d.data.startsWith('area:') ||
                                      d.data.startsWith('project:')),
                              onAcceptWithDetails: (d) async {
                                if (d.data.startsWith('project:')) {
                                  final projId = d.data.substring(8);
                                  await repo.updateProject(
                                    projId,
                                    areaId: areaId,
                                    updateAreaId: true,
                                  );
                                  ref
                                      .read(uiPrefsProvider.notifier)
                                      .setAreaCollapsed(areaId, false);
                                } else {
                                  ref
                                      .read(uiPrefsProvider.notifier)
                                      .reorderGlobalScope(
                                        d.data,
                                        areaKey,
                                        orderedScopeKeys,
                                      );
                                }
                              },
                              builder: (_, candidateData, _) {
                                final item = buildAreaRow(
                                  highlightDrop: candidateData.isNotEmpty,
                                );
                                return LongPressDraggable<String>(
                                  data: areaKey,
                                  delay: const Duration(milliseconds: 280),
                                  onDragStarted: () =>
                                      HapticFeedback.selectionClick(),
                                  feedback: Material(
                                    color: Colors.transparent,
                                    child: SizedBox(
                                      width: AppSpacing.sidebarWidth - 20,
                                      child: Opacity(
                                        opacity: 0.9,
                                        child: buildAreaRow(),
                                      ),
                                    ),
                                  ),
                                  childWhenDragging: Opacity(
                                    opacity: 0.35,
                                    child: item,
                                  ),
                                  child: item,
                                );
                              },
                            ),
                            if (!isAreaCollapsed)
                              for (final proj in childProjects)
                                buildProjectRow(proj),
                          ],
                        );
                      },
                    ),
                  if (unassignedProjects.isNotEmpty ||
                      orderedAreaIds.isNotEmpty)
                    DragTarget<String>(
                      onWillAcceptWithDetails: (d) =>
                          d.data.startsWith('project:') &&
                          projectById[d.data.substring(8)]?.areaId != null,
                      onAcceptWithDetails: (d) async {
                        final projId = d.data.substring(8);
                        await repo.updateProject(
                          projId,
                          areaId: null,
                          updateAreaId: true,
                        );
                      },
                      builder: (ctx, candidateData, _) {
                        final highlighted = candidateData.isNotEmpty;
                        if (unassignedProjects.isEmpty && !highlighted) {
                          return const SizedBox(height: 4);
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (orderedAreaIds.isNotEmpty &&
                                (unassignedProjects.isNotEmpty || highlighted))
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  8,
                                  10,
                                  4,
                                ),
                                child: Text(
                                  highlighted
                                      ? 'Открепить от сферы'
                                      : 'Без сферы',
                                  style: AppTypography.meta(c).copyWith(
                                    fontSize: 11,
                                    color: highlighted
                                        ? c.accentPrimary
                                        : c.textMuted,
                                  ),
                                ),
                              ),
                            for (final proj in unassignedProjects)
                              Builder(
                                builder: (_) {
                                  final projKey = 'project:${proj.id}';
                                  final projScope = TaskListScope.project(
                                    proj.id,
                                  );
                                  final isProjSelected =
                                      currentBranchIndex == tasksBranchIndex &&
                                          activeScope == projScope;

                                  Widget buildItem({
                                    bool highlightDrop = false,
                                  }) {
                                    return _SidebarSubItem(
                                      label: proj.name,
                                      colorToken: proj.colorToken,
                                      isMultiwork: proj.isMultiwork,
                                      reserveExpandSpace: true,
                                      selected: isProjSelected,
                                      highlightDrop: highlightDrop,
                                      onTap: () {
                                        ref
                                            .read(
                                              taskListScopeProvider.notifier,
                                            )
                                            .setScope(projScope);
                                        onSelectBranch(tasksBranchIndex);
                                      },
                                      onEdit: () => showEditProjectDialog(
                                        ctx,
                                        project: proj,
                                        areas: areas,
                                        onSubmit:
                                            (name, color, nextAreaId) async {
                                          await repo.updateProject(
                                            proj.id,
                                            name: name,
                                            colorToken: color,
                                            areaId: nextAreaId,
                                            updateAreaId: true,
                                          );
                                          if (nextAreaId != null) {
                                            ref
                                                .read(
                                                  uiPrefsProvider.notifier,
                                                )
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
                                            ctx,
                                            title: isMemberOnly
                                                ? 'Удалить проект «${proj.name}» только у вас?'
                                                : 'Удалить проект «${proj.name}»?',
                                            message: isMemberOnly
                                                ? 'Проект и его задачи будут удалены только на этом устройстве. Он останется у владельца и других участников.'
                                                : 'Проект и его секции будут удалены. Задачи сохранятся.',
                                          );
                                          if (!confirmed) return false;
                                          if (activeScope == projScope) {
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
                                              .removeScopeKey(projKey);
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
                                    );
                                  }

                                  return DragTarget<String>(
                                    onWillAcceptWithDetails: (d) =>
                                        d.data.startsWith('project:') &&
                                        d.data != projKey,
                                    onAcceptWithDetails: (d) async {
                                      final draggedId = d.data.substring(8);
                                      final draggedProj =
                                          projectById[draggedId];
                                      if (draggedProj != null &&
                                          draggedProj.areaId != null) {
                                        await repo.updateProject(
                                          draggedId,
                                          areaId: null,
                                          updateAreaId: true,
                                        );
                                      }
                                      ref
                                          .read(uiPrefsProvider.notifier)
                                          .reorderGlobalScope(
                                            d.data,
                                            projKey,
                                            orderedScopeKeys,
                                          );
                                    },
                                    builder: (_, candidate, _) {
                                      final item = buildItem(
                                        highlightDrop: candidate.isNotEmpty,
                                      );
                                      return LongPressDraggable<String>(
                                        data: projKey,
                                        delay: const Duration(
                                          milliseconds: 280,
                                        ),
                                        onDragStarted: () =>
                                            HapticFeedback.selectionClick(),
                                        feedback: Material(
                                          color: Colors.transparent,
                                          child: SizedBox(
                                            width: AppSpacing.sidebarWidth - 20,
                                            child: Opacity(
                                              opacity: 0.9,
                                              child: buildItem(),
                                            ),
                                          ),
                                        ),
                                        childWhenDragging: Opacity(
                                          opacity: 0.35,
                                          child: item,
                                        ),
                                        child: item,
                                      );
                                    },
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                ],
                if (AppModuleRegistry.extensionModules.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Divider(color: c.borderSubtle, height: 1),
                  ),
                  for (final module
                      in AppModuleRegistry.extensionModules) ...<Widget>[
                    _SidebarNavItem(
                      icon: module.icon,
                      activeIcon: module.activeIcon,
                      label: module.label,
                      selected: currentBranchIndex == module.branchIndex,
                      collapsed: collapsed,
                      onTap: () => onSelectBranch(module.branchIndex),
                    ),
                    const SizedBox(height: 2),
                  ],
                ],
              ],
            ),
          ),
          Divider(color: c.borderSubtle, height: 1),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 8 : 10,
              vertical: 8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SyncStatusIndicator(compact: collapsed, onTap: onOpenSettings),
                const SizedBox(height: 2),
                _SidebarNavItem(
                  icon: Icons.archive_outlined,
                  activeIcon: Icons.archive_rounded,
                  label: 'Архив',
                  selected: currentBranchIndex == archiveBranchIndex,
                  collapsed: collapsed,
                  onTap:
                      onOpenArchive ?? () => onSelectBranch(archiveBranchIndex),
                ),
                const SizedBox(height: 2),
                _SidebarNavItem(
                  icon: Icons.settings_outlined,
                  activeIcon: Icons.settings_rounded,
                  label: 'Настройки',
                  selected: currentBranchIndex == settingsBranchIndex,
                  collapsed: collapsed,
                  onTap: onOpenSettings,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarTopBar extends StatelessWidget {
  final bool collapsed;
  final VoidCallback onToggleCollapse;

  const _SidebarTopBar({
    required this.collapsed,
    required this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hideBrandTitle = WindowsDesktopService.isSupportedRuntime;

    return SizedBox(
      height: hideBrandTitle ? 38 : 48,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: collapsed ? 8 : 12),
        child: Row(
          mainAxisAlignment: collapsed
              ? MainAxisAlignment.center
              : (hideBrandTitle
                  ? MainAxisAlignment.end
                  : MainAxisAlignment.spaceBetween),
          children: <Widget>[
            if (!collapsed && !hideBrandTitle) ...<Widget>[
              const AppBrandMark(size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Organizer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
            _CollapseIconButton(
              collapsed: collapsed,
              onPressed: onToggleCollapse,
            ),
          ],
        ),
      ),
    );
  }
}

class _NewTaskActionButton extends StatefulWidget {
  final bool collapsed;
  final VoidCallback onPressed;

  const _NewTaskActionButton({
    required this.collapsed,
    required this.onPressed,
  });

  @override
  State<_NewTaskActionButton> createState() => _NewTaskActionButtonState();
}

class _NewTaskActionButtonState extends State<_NewTaskActionButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      button: true,
      label: 'Новая задача',
      child: Tooltip(
        message: 'Новая задача (Ctrl+N)',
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
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: AppSpacing.anim(context),
              curve: AppSpacing.animCurve,
              height: 36,
              padding: EdgeInsets.symmetric(
                horizontal: widget.collapsed ? 0 : 10,
              ),
              decoration: BoxDecoration(
                color: _hovered ? c.hoverFill : c.controlSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                border: Border.all(
                  color: _focused
                      ? c.accentPrimary
                      : (_hovered ? c.borderStrong : c.borderSubtle),
                  width: _focused ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: widget.collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.add_rounded, size: 16, color: c.textPrimary),
                  if (!widget.collapsed) ...<Widget>[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Новая задача',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      'Ctrl+N',
                      style: AppTypography.meta(c)
                          .copyWith(fontSize: 10.5, color: c.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CollapseIconButton extends StatefulWidget {
  final bool collapsed;
  final VoidCallback onPressed;

  const _CollapseIconButton({required this.collapsed, required this.onPressed});

  @override
  State<_CollapseIconButton> createState() => _CollapseIconButtonState();
}

class _CollapseIconButtonState extends State<_CollapseIconButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final label = widget.collapsed ? 'Развернуть панель' : 'Свернуть панель';
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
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
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: AppSpacing.anim(context),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color:
                    _hovered ? c.hoverFill : c.bgSurface3.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(6),
                border: _focused
                    ? Border.all(color: c.accentPrimary, width: 1.5)
                    : null,
              ),
              child: Icon(
                widget.collapsed
                    ? Icons.keyboard_double_arrow_right_rounded
                    : Icons.keyboard_double_arrow_left_rounded,
                size: 16,
                color: _hovered ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchTriggerButton extends StatefulWidget {
  final bool collapsed;
  final VoidCallback onPressed;

  const _SearchTriggerButton({
    required this.collapsed,
    required this.onPressed,
  });

  @override
  State<_SearchTriggerButton> createState() => _SearchTriggerButtonState();
}

class _SearchTriggerButtonState extends State<_SearchTriggerButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Semantics(
      button: true,
      label: 'Быстрый поиск',
      child: Tooltip(
        message: 'Быстрый поиск (Ctrl+K)',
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
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: AppSpacing.anim(context),
              height: 34,
              padding: EdgeInsets.symmetric(
                horizontal: widget.collapsed ? 0 : 10,
              ),
              decoration: BoxDecoration(
                color: _hovered
                    ? (c.isLight ? c.bgSurface2 : c.bgSurface2)
                    : (c.isLight
                        ? c.bgCanvas
                        : c.bgCanvas.withValues(alpha: 0.45)),
                borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
                border: Border.all(
                  color: _focused
                      ? c.accentPrimary
                      : (_hovered ? c.borderStrong : c.borderSubtle),
                  width: _focused ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: widget.collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.start,
                children: <Widget>[
                  Icon(Icons.search_rounded, size: 15, color: c.textMuted),
                  if (!widget.collapsed) ...<Widget>[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Поиск...',
                        style: AppTypography.bodyDesktop(c)
                            .copyWith(fontSize: 13, color: c.textMuted),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSurface1,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Text(
                        'Ctrl+K',
                        style: AppTypography.meta(c)
                            .copyWith(fontSize: 10.5, color: c.textMuted),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarNavItem extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? badgeCount;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.onTap,
    this.badgeCount,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    final Color bg = widget.selected
        ? c.activeFill
        : (_hovered
            ? (c.isLight ? c.hoverFill : c.bgSurface2)
            : c.bgSurface2.withValues(alpha: 0));

    final Color fg = widget.selected
        ? c.textPrimary
        : (_hovered ? c.textPrimary : c.textSecondary);

    final item = AnimatedContainer(
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      height: 36,
      padding: EdgeInsets.symmetric(horizontal: widget.collapsed ? 0 : 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
        border: Border.all(
          color:
              _focused ? c.accentPrimary : c.borderSubtle.withValues(alpha: 0),
          width: _focused ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisAlignment: widget.collapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: <Widget>[
          Icon(
            widget.selected ? widget.activeIcon : widget.icon,
            size: 17,
            color: widget.selected ? c.accentPrimary : fg,
          ),
          if (!widget.collapsed) ...<Widget>[
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  fontSize: 13.5,
                  fontWeight:
                      widget.selected ? FontWeight.w500 : FontWeight.w400,
                  color: fg,
                ),
              ),
            ),
            if (widget.badgeCount != null)
              Text(
                '${widget.badgeCount}',
                style: AppTypography.meta(c).copyWith(color: c.textSecondary),
              ),
          ],
        ],
      ),
    );

    final interactive = Semantics(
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
          onTap: widget.onTap,
          child: item,
        ),
      ),
    );

    if (widget.collapsed) {
      return Tooltip(message: widget.label, child: interactive);
    }
    return interactive;
  }
}

class _SidebarSubItem extends StatefulWidget {
  final String label;
  final String? colorToken;
  final bool isMultiwork;
  final double indent;
  final bool reserveExpandSpace;
  final bool hasChildren;
  final bool isExpanded;
  final int? trailingCount;
  final VoidCallback? onToggleExpand;
  final bool selected;
  final bool highlightDrop;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _SidebarSubItem({
    required this.label,
    required this.selected,
    required this.onTap,
    this.colorToken,
    this.isMultiwork = false,
    this.indent = 10,
    this.reserveExpandSpace = false,
    this.hasChildren = false,
    this.isExpanded = false,
    this.trailingCount,
    this.onToggleExpand,
    this.highlightDrop = false,
    this.onEdit,
  });

  @override
  State<_SidebarSubItem> createState() => _SidebarSubItemState();
}

class _SidebarSubItemState extends State<_SidebarSubItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accessibleLabel = widget.isMultiwork
        ? '${widget.label}, командный проект'
        : widget.label;
    final rowContent = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onSecondaryTapDown:
            widget.onEdit != null ? (_) => widget.onEdit!() : null,
        child: Container(
          height: 32,
          padding: EdgeInsets.only(left: widget.indent, right: 8),
          decoration: BoxDecoration(
            color: widget.highlightDrop
                ? c.accentPrimary.withValues(alpha: 0.14)
                : (widget.selected
                    ? c.activeFill
                    : (_hovered
                        ? (c.isLight
                            ? c.hoverFill
                            : c.bgSurface2.withValues(alpha: 0.65))
                        : c.bgSurface2.withValues(alpha: 0))),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.highlightDrop
                  ? c.accentPrimary
                  : (widget.selected
                      ? c.borderSubtle
                      : c.borderSubtle.withValues(alpha: 0)),
              width: 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              if (widget.reserveExpandSpace)
                SizedBox(
                  width: 20,
                  child: widget.hasChildren && widget.onToggleExpand != null
                      ? GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: widget.onToggleExpand,
                          child: Icon(
                            widget.isExpanded
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_right_rounded,
                            size: 15,
                            color: c.textMuted,
                          ),
                        )
                      : null,
                ),
              ColorDot(token: widget.colorToken, size: 7),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontSize: 13,
                          color:
                              widget.selected ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                    ),
                    if (widget.isMultiwork) ...<Widget>[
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
              if (widget.trailingCount != null && !_hovered)
                Text(
                  '${widget.trailingCount}',
                  style: AppTypography.meta(c)
                      .copyWith(fontSize: 11, color: c.textMuted),
                ),
              if (_hovered && widget.onEdit != null)
                Tooltip(
                  message: 'Редактировать',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onEdit,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 13.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (!widget.isMultiwork) {
      return rowContent;
    }
    return Semantics(
      label: accessibleLabel,
      child: Tooltip(
        message: accessibleLabel,
        child: rowContent,
      ),
    );
  }
}
