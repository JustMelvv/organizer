import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/date/local_date.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../data/db/app_database.dart';
import '../../../multiwork/multiwork_models.dart';
import '../../domain/project_filter_config.dart';
import '../../domain/task_models.dart';

/// Trigger icon button for Project Filters (§4) owning the [LayerLink] anchor
/// for the desktop popover and presenting the active filter dot + tooltip.
class ProjectFilterButton extends StatelessWidget {
  final LayerLink layerLink;
  final int activeFamilyCount;
  final bool isOpen;
  final bool isDesktop;
  final double? size;
  final double? iconSize;
  final VoidCallback onPressed;

  const ProjectFilterButton({
    super.key,
    required this.layerLink,
    required this.activeFamilyCount,
    required this.isOpen,
    required this.isDesktop,
    this.size,
    this.iconSize,
    required this.onPressed,
  });

  String get _tooltip {
    if (activeFamilyCount <= 0) return 'Фильтры';
    final mod10 = activeFamilyCount % 10;
    final mod100 = activeFamilyCount % 100;
    final String word;
    if (mod10 == 1 && mod100 != 11) {
      word = 'активная группа';
    } else if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      word = 'активные группы';
    } else {
      word = 'активных групп';
    }
    return 'Фильтры: $activeFamilyCount $word';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasActive = activeFamilyCount > 0;
    final boxSize = size ??
        (isDesktop
            ? AppSpacing.controlHeightSm
            : AppSpacing.touchTargetMobile);
    final glyphSize = iconSize ?? (isDesktop ? 17.0 : 20.0);

    final Color? bgColor = isOpen
        ? c.selectedSurface
        : (hasActive ? c.activeFill : null);
    final Color? borderColor = hasActive ? c.accentPrimary : null;
    final Color? iconColor = hasActive ? c.accentPrimary : null;

    return CompositedTransformTarget(
      link: layerLink,
      child: Semantics(
        selected: hasActive || isOpen,
        child: SizedBox(
          width: boxSize,
          height: boxSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              AppIconButton(
                icon: Icons.tune_rounded,
                tooltip: _tooltip,
                size: boxSize,
                iconSize: glyphSize,
                backgroundColor: bgColor,
                borderColor: borderColor,
                iconColor: iconColor,
                onPressed: onPressed,
              ),
              if (hasActive)
                Positioned(
                  top: 4,
                  right: 4,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: c.accentPrimary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the copy-on-open [ProjectFilterPanel] as an anchored popover on
/// desktop (linked to [layerLink]) or a modal bottom sheet on mobile (§4).
///
/// Returns the committed [ProjectFilterConfig], or `null` if dismissed/cancelled.
Future<ProjectFilterConfig?> showProjectFilterPanel({
  required BuildContext context,
  required LayerLink layerLink,
  required bool isDesktop,
  required ProjectFilterConfig initialConfig,
  required List<Section> projectSections,
  required List<Tag> tags,
  required List<Task> projectTasks,
  required Map<String, Set<String>> tagIdsByTask,
  required LocalDate today,
  required int autoUrgentDays,
  bool? showCompleted,
  required bool isMultiwork,
  required List<ProjectMemberModel> members,
  required MultiworkAccessEvaluator accessEvaluator,
  List<Area> areas = const <Area>[],
  List<Project> projects = const <Project>[],
  bool showScopeFilters = false,
  bool showSectionDisplayToggles = true,
  bool showDateGroupingToggle = true,
  bool showListGroupingToggles = true,
  String? Function(Task task)? sectionIdResolver,
  bool preserveSectionOrder = false,
}) async {
  final validSectionIds = projectSections.map((s) => s.id).toSet();
  final validMemberIds = members.where((m) => !m.isRemoved).map((m) => m.id).toSet();
  final validTagIds = tags.map((t) => t.id).toSet();
  final validAreaIds = showScopeFilters ? areas.map((a) => a.id).toSet() : null;
  final validProjectIds =
      showScopeFilters ? projects.map((p) => p.id).toSet() : null;
  final reconciledInitial = initialConfig.reconcile(
    validSectionIds: showSectionDisplayToggles ? validSectionIds : null,
    validMemberIds: isMultiwork ? validMemberIds : null,
    validTagIds: validTagIds,
    validAreaIds: validAreaIds,
    validProjectIds: validProjectIds,
  );

  if (!isDesktop) {
    final rootNavCtx = Navigator.of(context, rootNavigator: true).context;
    final rootMedia = MediaQuery.maybeOf(rootNavCtx);
    final callerMedia = MediaQuery.maybeOf(context);
    final platformView = View.maybeOf(context);
    final rootTopInset = rootMedia != null
        ? math.max(rootMedia.padding.top, rootMedia.viewPadding.top)
        : 0.0;
    final callerTopInset = callerMedia != null
        ? math.max(callerMedia.padding.top, callerMedia.viewPadding.top)
        : 0.0;
    final platformTopInset = (platformView != null &&
            platformView.devicePixelRatio > 0)
        ? platformView.viewPadding.top / platformView.devicePixelRatio
        : 0.0;
    final precomputedTopInset = math.max(
      math.max(rootTopInset, callerTopInset),
      platformTopInset,
    );

    return showModalBottomSheet<ProjectFilterConfig>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final c = sheetCtx.colors;
        final media = MediaQuery.of(sheetCtx);
        final sheetTopInset = math.max(media.padding.top, media.viewPadding.top);
        final rawTopInset = math.max(precomputedTopInset, sheetTopInset);
        // Always leave explicit clearance below the status bar / notch ("шторка")
        // regardless of whether an ancestor stripped MediaQuery.padding.top.
        final topClearance = rawTopInset + 16.0;
        final keyboardBottom = media.viewInsets.bottom;
        final safeBottom = keyboardBottom > 0
            ? 0.0
            : math.max(media.padding.bottom, media.viewPadding.bottom);
        final usableHeight = math.max(
          220.0,
          media.size.height - topClearance - keyboardBottom,
        );
        return Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              top: topClearance,
              bottom: keyboardBottom,
            ),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: usableHeight * 0.92,
              ),
              decoration: BoxDecoration(
                color: c.isLight ? c.bgCanvas : c.bgSurface1,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppSpacing.radiusModal),
                ),
                border: Border(
                  top: BorderSide(color: c.borderSubtle, width: 1),
                  left: BorderSide(color: c.borderSubtle, width: 1),
                  right: BorderSide(color: c.borderSubtle, width: 1),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: EdgeInsets.only(bottom: safeBottom),
                child: ProjectFilterPanel(
                  isSheet: true,
                  initialConfig: reconciledInitial,
                  projectSections: projectSections,
                  tags: tags,
                  areas: areas,
                  projects: projects,
                  showScopeFilters: showScopeFilters,
                  showSectionDisplayToggles: showSectionDisplayToggles,
                  showDateGroupingToggle: showDateGroupingToggle,
                  showListGroupingToggles: showListGroupingToggles,
                  projectTasks: projectTasks,
                  tagIdsByTask: tagIdsByTask,
                  today: today,
                  autoUrgentDays: autoUrgentDays,
                  showCompleted: showCompleted,
                  isMultiwork: isMultiwork,
                  members: members,
                  accessEvaluator: accessEvaluator,
                  sectionIdResolver: sectionIdResolver,
                  preserveSectionOrder: preserveSectionOrder,
                  onApply: (next) => safePopModalRoute<ProjectFilterConfig>(
                    sheetCtx,
                    next,
                  ),
                  onCancel: () => safePopModalRoute<ProjectFilterConfig>(sheetCtx),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Desktop anchored popover linked via LayerLink using a non-opaque route so
  // Escape, outside click, and focus traversal work natively.
  final anchorSize = layerLink.leaderSize ?? const Size(32, 32);
  final anchorRenderBox = context.findRenderObject() as RenderBox?;
  final anchorGlobalBottom = anchorRenderBox != null
      ? anchorRenderBox.localToGlobal(Offset(0, anchorSize.height)).dy
      : 100.0;
  final anchorGlobalTop = anchorRenderBox != null
      ? anchorRenderBox.localToGlobal(Offset.zero).dy
      : 68.0;

  return Navigator.of(context, rootNavigator: true).push<ProjectFilterConfig>(
    PageRouteBuilder<ProjectFilterConfig>(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.transparent,
      barrierLabel: 'Закрыть фильтры',
      transitionDuration: AppSpacing.anim(context, AppSpacing.animFast),
      reverseTransitionDuration: AppSpacing.anim(context, AppSpacing.animFast),
      pageBuilder: (routeCtx, animation, _) {
        final c = routeCtx.colors;
        final size = MediaQuery.sizeOf(routeCtx);
        final viewPadding = MediaQuery.paddingOf(routeCtx);
        final availW = size.width - viewPadding.horizontal;
        final availH = size.height - viewPadding.vertical;
        final popoverWidth = math.min(384.0, math.max(240.0, availW - 24.0));
        final spaceBelow = (size.height - viewPadding.bottom - 12.0) -
            (anchorGlobalBottom + 4.0);
        final spaceAbove = (anchorGlobalTop - 4.0) - (viewPadding.top + 12.0);
        final flipAbove = spaceBelow < 280.0 && spaceAbove > spaceBelow;
        final maxHeight = math.min(
          600.0,
          math.max(
            200.0,
            math.min(availH - 24.0, flipAbove ? spaceAbove : spaceBelow),
          ),
        );

        final targetAnchor =
            flipAbove ? Alignment.topRight : Alignment.bottomRight;
        final followerAnchor =
            flipAbove ? Alignment.bottomRight : Alignment.topRight;
        final offset = Offset(0, flipAbove ? -4.0 : 4.0);

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => safePopModalRoute<ProjectFilterConfig>(routeCtx),
                child: const SizedBox.expand(),
              ),
            ),
            CompositedTransformFollower(
              link: layerLink,
              targetAnchor: targetAnchor,
              followerAnchor: followerAnchor,
              offset: offset,
              showWhenUnlinked: false,
              child: AnimatedBuilder(
                animation: animation,
                builder: (animCtx, child) {
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: AppSpacing.animCurve,
                  ).value;
                  return Opacity(
                    opacity: curved,
                    child: Transform.translate(
                      offset: Offset(
                        0,
                        (1.0 - curved) * (flipAbove ? 4.0 : -4.0),
                      ),
                      child: child,
                    ),
                  );
                },
                child: FocusScope(
                    autofocus: true,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        width: popoverWidth,
                        constraints: BoxConstraints(maxHeight: maxHeight),
                        decoration: BoxDecoration(
                          color: c.cardSurface,
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusCard),
                          border: Border.all(color: c.borderStrong, width: 1),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ProjectFilterPanel(
                          isSheet: false,
                          initialConfig: reconciledInitial,
                          projectSections: projectSections,
                          tags: tags,
                          areas: areas,
                          projects: projects,
                          showScopeFilters: showScopeFilters,
                          showSectionDisplayToggles: showSectionDisplayToggles,
                          showDateGroupingToggle: showDateGroupingToggle,
                          showListGroupingToggles: showListGroupingToggles,
                          projectTasks: projectTasks,
                          tagIdsByTask: tagIdsByTask,
                          today: today,
                          autoUrgentDays: autoUrgentDays,
                          showCompleted: showCompleted,
                          isMultiwork: isMultiwork,
                          members: members,
                          accessEvaluator: accessEvaluator,
                          sectionIdResolver: sectionIdResolver,
                          preserveSectionOrder: preserveSectionOrder,
                          onApply: (next) =>
                              safePopModalRoute<ProjectFilterConfig>(
                            routeCtx,
                            next,
                          ),
                          onCancel: () =>
                              safePopModalRoute<ProjectFilterConfig>(routeCtx),
                        ),
                      ),
                    ),
                  ),
                ),
            ),
          ],
        );
      },
      transitionsBuilder: (ctx, animation, _, child) {
        return child;
      },
    ),
  );
}

/// Shared copy-on-open editor body for Project Filters (§4).
class ProjectFilterPanel extends StatefulWidget {
  final bool isSheet;
  final ProjectFilterConfig initialConfig;
  final List<Section> projectSections;
  final List<Tag> tags;
  final List<Area> areas;
  final List<Project> projects;
  final bool showScopeFilters;
  final bool showSectionDisplayToggles;
  final bool showDateGroupingToggle;
  final bool showListGroupingToggles;
  final List<Task> projectTasks;
  final Map<String, Set<String>> tagIdsByTask;
  final LocalDate today;
  final int autoUrgentDays;
  final bool? showCompleted;
  final bool isMultiwork;
  final List<ProjectMemberModel> members;
  final MultiworkAccessEvaluator accessEvaluator;
  final String? Function(Task task)? sectionIdResolver;
  final bool preserveSectionOrder;
  final ValueChanged<ProjectFilterConfig> onApply;
  final VoidCallback onCancel;

  const ProjectFilterPanel({
    super.key,
    required this.isSheet,
    required this.initialConfig,
    required this.projectSections,
    required this.tags,
    this.areas = const <Area>[],
    this.projects = const <Project>[],
    this.showScopeFilters = false,
    this.showSectionDisplayToggles = true,
    this.showDateGroupingToggle = true,
    this.showListGroupingToggles = true,
    required this.projectTasks,
    required this.tagIdsByTask,
    required this.today,
    required this.autoUrgentDays,
    this.showCompleted,
    required this.isMultiwork,
    required this.members,
    required this.accessEvaluator,
    this.sectionIdResolver,
    this.preserveSectionOrder = false,
    required this.onApply,
    required this.onCancel,
  });

  @override
  State<ProjectFilterPanel> createState() => _ProjectFilterPanelState();
}

class _ProjectFilterPanelState extends State<ProjectFilterPanel> {
  late ProjectFilterConfig _draft;
  final _tagSearchController = TextEditingController();
  final _memberSearchController = TextEditingController();
  final _creatorSearchController = TextEditingController();
  String _tagQuery = '';
  String _memberQuery = '';
  String _creatorQuery = '';

  @override
  void initState() {
    super.initState();
    _draft = widget.initialConfig;
  }

  @override
  void dispose() {
    _tagSearchController.dispose();
    _memberSearchController.dispose();
    _creatorSearchController.dispose();
    super.dispose();
  }

  List<Section> get _sortedSections {
    if (widget.preserveSectionOrder) {
      return widget.projectSections;
    }
    final copy = List<Section>.from(widget.projectSections);
    copy.sort((a, b) {
      final cmp = a.sortOrder.compareTo(b.sortOrder);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });
    return copy;
  }

  Set<String> get _validSectionIds =>
      widget.projectSections.map((s) => s.id).toSet();

  List<ProjectMemberModel> get _activeMembers {
    final selfId = widget.accessEvaluator.currentMemberId;
    final list = widget.members.where((m) => !m.isRemoved).toList()
      ..sort((a, b) {
        if (a.id == selfId && b.id != selfId) return -1;
        if (b.id == selfId && a.id != selfId) return 1;
        return a.nickname.toLowerCase().compareTo(b.nickname.toLowerCase());
      });
    return list;
  }

  int _computeMatchCount() {
    final authorized =
        widget.accessEvaluator.filterVisibleTasks(widget.projectTasks);
    return _draft
        .apply(
          authorized,
          tagIdsByTask: widget.tagIdsByTask,
          today: widget.today,
          autoUrgentDays: widget.autoUrgentDays,
          currentMemberId: widget.accessEvaluator.currentMemberId,
          showCompleted: _draft.hasStatusFamily ? true : _draft.showCompleted,
          validSectionIds:
              widget.showSectionDisplayToggles ? _validSectionIds : null,
          sectionIdResolver: widget.sectionIdResolver,
        )
        .length;
  }

  void _toggleArea(String areaId) {
    final next = Set<String>.from(_draft.areaIds);
    if (!next.add(areaId)) next.remove(areaId);
    setState(() => _draft = _draft.copyWith(areaIds: next));
  }

  void _toggleProject(String projectId) {
    final next = Set<String>.from(_draft.projectIds);
    if (!next.add(projectId)) next.remove(projectId);
    setState(() => _draft = _draft.copyWith(projectIds: next));
  }

  void _toggleSection(String sectionId) {
    final next = Set<String>.from(_draft.sectionIds);
    if (!next.add(sectionId)) next.remove(sectionId);
    setState(() => _draft = _draft.copyWith(sectionIds: next));
  }

  void _toggleAssignee(String memberId) {
    final next = Set<String>.from(_draft.assigneeIds);
    if (!next.add(memberId)) next.remove(memberId);
    setState(() => _draft = _draft.copyWith(assigneeIds: next));
  }

  void _toggleCreator(String memberId) {
    final next = Set<String>.from(_draft.creatorIds);
    if (!next.add(memberId)) next.remove(memberId);
    setState(() => _draft = _draft.copyWith(creatorIds: next));
  }

  void _toggleStatus(TaskStatus status) {
    final next = Set<TaskStatus>.from(_draft.statuses);
    if (!next.add(status)) next.remove(status);
    setState(() => _draft = _draft.copyWith(statuses: next));
  }

  void _toggleTag(String tagId) {
    final next = Set<String>.from(_draft.tagIds);
    if (!next.add(tagId)) next.remove(tagId);
    setState(() => _draft = _draft.copyWith(tagIds: next));
  }

  void _toggleDatePreset(ProjectDatePreset preset) {
    setState(() {
      if (_draft.datePreset == preset) {
        _draft = _draft.copyWith(clearDatePreset: true);
      } else {
        _draft = _draft.copyWith(datePreset: preset);
      }
    });
  }

  Widget _buildFamily({
    required AppColors c,
    required String title,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          title,
          style: AppTypography.sectionTitle(c).copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = AppSpacing.lg;
    final sections = _sortedSections;
    final activeMembers = _activeMembers;
    final selfId = widget.accessEvaluator.currentMemberId;
    final otherAssigneeMembers =
        activeMembers.where((m) => m.id != selfId).toList();
    final matchCount = _computeMatchCount();
    final activeFamilies = _draft.activeFamilyCount;
    final headerTitle =
        activeFamilies > 0 ? 'Фильтры · $activeFamilies' : 'Фильтры';

    // Filter tags when search query is entered (pin selected tags first).
    final visibleTags = List<Tag>.from(widget.tags);
    final tq = _tagQuery.trim().toLowerCase();
    if (tq.isNotEmpty) {
      visibleTags.removeWhere(
        (t) => !_draft.tagIds.contains(t.id) && !t.name.toLowerCase().contains(tq),
      );
    }
    visibleTags.sort((a, b) {
      final aSel = _draft.tagIds.contains(a.id);
      final bSel = _draft.tagIds.contains(b.id);
      if (aSel != bSel) return aSel ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    final visibleAssignees = List<ProjectMemberModel>.from(otherAssigneeMembers);
    final mq = _memberQuery.trim().toLowerCase();
    if (mq.isNotEmpty) {
      visibleAssignees.removeWhere(
        (m) =>
            !_draft.assigneeIds.contains(m.id) &&
            !m.nickname.toLowerCase().contains(mq),
      );
    }

    final visibleCreators = List<ProjectMemberModel>.from(activeMembers);
    final cq = _creatorQuery.trim().toLowerCase();
    if (cq.isNotEmpty) {
      visibleCreators.removeWhere(
        (m) =>
            !_draft.creatorIds.contains(m.id) &&
            !m.nickname.toLowerCase().contains(cq),
      );
    }

    final families = <Widget>[
      // 1. Исполнители (Multiwork only)
      if (widget.isMultiwork)
        _buildFamily(
          c: c,
          title: 'Исполнители',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (otherAssigneeMembers.length > 8) ...<Widget>[
                AppInput(
                  controller: _memberSearchController,
                  compact: true,
                  showClearButton: true,
                  hintText: 'Поиск участника…',
                  onChanged: (v) => setState(() => _memberQuery = v),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (selfId != null && selfId.isNotEmpty)
                    AppChoiceChip(
                      label: 'Мои',
                      selected: _draft.includeMine,
                      activeBorderColor: c.accentPrimary,
                      onTap: () => setState(
                        () => _draft = _draft.copyWith(
                          includeMine: !_draft.includeMine,
                        ),
                      ),
                    ),
                  AppChoiceChip(
                    label: 'Без исполнителя',
                    selected: _draft.includeUnassignedAssignee,
                    activeBorderColor: c.accentPrimary,
                    onTap: () => setState(
                      () => _draft = _draft.copyWith(
                        includeUnassignedAssignee:
                            !_draft.includeUnassignedAssignee,
                      ),
                    ),
                  ),
                  for (final m in visibleAssignees)
                    AppChoiceChip(
                      label: m.nickname,
                      selected: _draft.assigneeIds.contains(m.id),
                      activeBorderColor: c.accentPrimary,
                      onTap: () => _toggleAssignee(m.id),
                    ),
                ],
              ),
            ],
          ),
        ),
      // 2. Статус
      _buildFamily(
        c: c,
        title: 'Статус',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final st in TaskStatus.values)
              AppChoiceChip(
                label: st.label,
                selected: _draft.statuses.contains(st),
                activeBorderColor: c.accentPrimary,
                onTap: () => _toggleStatus(st),
              ),
          ],
        ),
      ),
      // 3. Приоритет
      _buildFamily(
        c: c,
        title: 'Приоритет',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            AppChoiceChip(
              label: 'Важно',
              selected: _draft.isImportant,
              activeBorderColor: c.accentPrimary,
              onTap: () => setState(
                () => _draft = _draft.copyWith(
                  isImportant: !_draft.isImportant,
                ),
              ),
            ),
            AppChoiceChip(
              label: 'Срочно',
              selected: _draft.isUrgent,
              activeBorderColor: c.accentPrimary,
              onTap: () => setState(
                () => _draft = _draft.copyWith(
                  isUrgent: !_draft.isUrgent,
                ),
              ),
            ),
          ],
        ),
      ),
      // 4. Теги
      _buildFamily(
        c: c,
        title: 'Теги',
        child: widget.tags.isEmpty
            ? Text(
                'Нет тегов',
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (widget.tags.length > 8) ...<Widget>[
                    AppInput(
                      controller: _tagSearchController,
                      compact: true,
                      showClearButton: true,
                      hintText: 'Поиск тега…',
                      onChanged: (v) => setState(() => _tagQuery = v),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final tag in visibleTags)
                        AppChoiceChip(
                          label: '#${tag.name}',
                          dotToken: tag.colorToken,
                          selected: _draft.tagIds.contains(tag.id),
                          activeBorderColor: c.accentPrimary,
                          onTap: () => _toggleTag(tag.id),
                        ),
                    ],
                  ),
                ],
              ),
      ),
      // 5. Дата
      _buildFamily(
        c: c,
        title: 'Дата',
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final preset in ProjectDatePreset.values)
              AppChoiceChip(
                label: preset.label,
                selected: _draft.datePreset == preset,
                activeBorderColor: c.accentPrimary,
                onTap: () => _toggleDatePreset(preset),
              ),
          ],
        ),
      ),
      // 6. Сферы (general scopes only)
      if (widget.showScopeFilters)
        _buildFamily(
          c: c,
          title: 'Сферы',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AppChoiceChip(
                label: 'Без сферы',
                selected: _draft.includeUnassignedArea,
                activeBorderColor: c.accentPrimary,
                onTap: () => setState(
                  () => _draft = _draft.copyWith(
                    includeUnassignedArea: !_draft.includeUnassignedArea,
                  ),
                ),
              ),
              for (final area in widget.areas)
                AppChoiceChip(
                  label: area.name,
                  dotToken: area.colorToken,
                  selected: _draft.areaIds.contains(area.id),
                  activeBorderColor: c.accentPrimary,
                  onTap: () => _toggleArea(area.id),
                ),
            ],
          ),
        ),
      // 7. Проекты (general scopes only)
      if (widget.showScopeFilters && widget.projects.isNotEmpty)
        _buildFamily(
          c: c,
          title: 'Проекты',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final project in widget.projects)
                AppChoiceChip(
                  label: project.name,
                  dotToken: project.colorToken,
                  selected: _draft.projectIds.contains(project.id),
                  activeBorderColor: c.accentPrimary,
                  onTap: () => _toggleProject(project.id),
                ),
            ],
          ),
        ),
      // 8. Создатель (Multiwork only)
      if (widget.isMultiwork)
        _buildFamily(
          c: c,
          title: 'Создатель',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (activeMembers.length > 8) ...<Widget>[
                AppInput(
                  controller: _creatorSearchController,
                  compact: true,
                  showClearButton: true,
                  hintText: 'Поиск создателя…',
                  onChanged: (v) => setState(() => _creatorQuery = v),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (visibleCreators.isEmpty)
                    Text(
                      'Нет участников',
                      style: AppTypography.meta(c).copyWith(color: c.textMuted),
                    )
                  else
                    for (final m in visibleCreators)
                      AppChoiceChip(
                        label: m.id == selfId
                            ? '${m.nickname} (вы)'
                            : m.nickname,
                        selected: _draft.creatorIds.contains(m.id),
                        activeBorderColor: c.accentPrimary,
                        onTap: () => _toggleCreator(m.id),
                      ),
                ],
              ),
            ],
          ),
        ),
      // 9. Секции (near the end, right before Отображение)
      if (widget.showSectionDisplayToggles &&
          (sections.isNotEmpty || _draft.hasSectionFamily))
        _buildFamily(
          c: c,
          title: 'Секции',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              AppChoiceChip(
                label: 'Без секции',
                selected: _draft.includeUnassignedSection,
                activeBorderColor: c.accentPrimary,
                onTap: () => setState(
                  () => _draft = _draft.copyWith(
                    includeUnassignedSection: !_draft.includeUnassignedSection,
                  ),
                ),
              ),
              for (final sec in sections)
                AppChoiceChip(
                  label: sec.name,
                  selected: _draft.sectionIds.contains(sec.id),
                  activeBorderColor: c.accentPrimary,
                  onTap: () => _toggleSection(sec.id),
                ),
            ],
          ),
        ),
      // 10. Отображение
      _buildFamily(
        c: c,
        title: 'Отображение',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _FilterSwitchRow(
              key: const ValueKey<String>('filter_toggle_show_completed'),
              label: 'Показывать готовые',
              value: _draft.showCompleted,
              onChanged: (v) => setState(
                () => _draft = _draft.copyWith(showCompleted: v),
              ),
            ),
            if (widget.showDateGroupingToggle &&
                widget.showListGroupingToggles) ...<Widget>[
              const SizedBox(height: 6),
              _FilterSwitchRow(
                key: const ValueKey<String>('filter_toggle_group_by_date'),
                label: 'Группировать по датам',
                value: _draft.groupByDate,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(groupByDate: v),
                ),
              ),
            ],
            if (widget.showSectionDisplayToggles) ...<Widget>[
              if (widget.showListGroupingToggles) ...<Widget>[
                const SizedBox(height: 6),
                _FilterSwitchRow(
                  key: const ValueKey<String>(
                    'filter_toggle_group_by_sections',
                  ),
                  label: 'Отображать по секциям',
                  value: _draft.groupBySections,
                  onChanged: (v) => setState(
                    () => _draft = _draft.copyWith(
                      groupBySections: v,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              _FilterSwitchRow(
                key: const ValueKey<String>(
                  'filter_toggle_show_empty_sections',
                ),
                label: 'Показывать пустые секции',
                value: _draft.showEmptySections,
                enabled: widget.showListGroupingToggles
                    ? _draft.groupBySections
                    : true,
                onChanged: (v) => setState(
                  () => _draft = _draft.copyWith(
                    showEmptySections: v,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];

    final canReset = !_draft.isDefault || _draft != widget.initialConfig;

    return FocusTraversalGroup(
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.escape): _CancelFilterIntent(),
          SingleActivator(LogicalKeyboardKey.enter, control: true):
              _ApplyFilterIntent(),
          SingleActivator(LogicalKeyboardKey.enter, meta: true):
              _ApplyFilterIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _CancelFilterIntent: CallbackAction<_CancelFilterIntent>(
              onInvoke: (_) {
                widget.onCancel();
                return null;
              },
            ),
            _ApplyFilterIntent: CallbackAction<_ApplyFilterIntent>(
              onInvoke: (_) {
                widget.onApply(_draft);
                return null;
              },
            ),
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (widget.isSheet)
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12, bottom: 4),
                    decoration: BoxDecoration(
                      color: c.borderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              // Header
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  widget.isSheet ? 14 : 16,
                  hPad - 4,
                  widget.isSheet ? 14 : 12,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        headerTitle,
                        style: AppTypography.tabular(
                          AppTypography.sectionTitle(c).copyWith(
                            fontSize: widget.isSheet ? 16 : 14,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    AppIconButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Закрыть',
                      onPressed: widget.onCancel,
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.borderSubtle),
              // Scrollable filter families
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 16),
                  children: <Widget>[
                    for (var i = 0; i < families.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 16),
                      families[i],
                    ],
                  ],
                ),
              ),
              // Pinned footer
              Divider(height: 1, color: c.borderSubtle),
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 12),
                child: Row(
                  children: <Widget>[
                    AppButton(
                      label: 'Сбросить',
                      variant: AppButtonVariant.ghost,
                      size: widget.isSheet
                          ? AppButtonSize.md
                          : AppButtonSize.sm,
                      onPressed: canReset
                          ? () => setState(() => _draft = _draft.reset())
                          : null,
                    ),
                    const Spacer(),
                    AppButton(
                      label: 'Показать $matchCount',
                      variant: AppButtonVariant.primary,
                      size: widget.isSheet
                          ? AppButtonSize.md
                          : AppButtonSize.sm,
                      onPressed: () => widget.onApply(_draft),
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

class _FilterSwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _FilterSwitchRow({
    super.key,
    required this.label,
    required this.value,
    this.enabled = true,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
      onTap: enabled ? () => onChanged(!value) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodyDesktop(c).copyWith(
                  color: enabled ? c.textPrimary : c.textMuted,
                ),
              ),
            ),
            SizedBox(
              height: 28,
              child: Switch.adaptive(
                value: value,
                onChanged: enabled ? onChanged : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CancelFilterIntent extends Intent {
  const _CancelFilterIntent();
}

class _ApplyFilterIntent extends Intent {
  const _ApplyFilterIntent();
}
