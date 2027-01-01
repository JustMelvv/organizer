import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/date/local_date.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/db/app_database.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../../tasks/presentation/widgets/task_detail_panel.dart';
import '../dynamics_models.dart';
import '../dynamics_providers.dart';

/// Project & Area Dynamics screen with KPIs, trend & breakdown charts,
/// member stats / personal rhythm, and chronological commit feed (§6).
class ScopeDynamicsScreen extends ConsumerStatefulWidget {
  final DynamicsScopeKey scopeKey;
  final String scopeName;
  final VoidCallback onBack;

  const ScopeDynamicsScreen({
    super.key,
    required this.scopeKey,
    required this.scopeName,
    required this.onBack,
  });

  @override
  ConsumerState<ScopeDynamicsScreen> createState() =>
      _ScopeDynamicsScreenState();
}

class _ScopeDynamicsScreenState extends ConsumerState<ScopeDynamicsScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _feedSectionKey = GlobalKey();
  final GlobalKey<ScopeTrendChartState> _trendChartKey =
      GlobalKey<ScopeTrendChartState>();

  String? _selectedActorId;
  DynamicsActionFilter _actionFilter = DynamicsActionFilter.all;
  ScopeDynamicsData? _lastGoodData;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleEscape() {
    final chartState = _trendChartKey.currentState;
    if (chartState != null && chartState.clearSelectionIfActive()) {
      return;
    }
    widget.onBack();
  }

  void _openTaskFromFeed(BuildContext context, String taskId) {
    final tasks = ref.read(allTasksProvider).asData?.value ?? const <Task>[];
    final exists = tasks.any((t) => t.id == taskId && t.deletedAt == null);
    if (!exists) return;
    openTaskDetailObsidian(context, taskId: taskId);
  }

  void _toggleMemberFilter(String actorId) {
    setState(() {
      _selectedActorId = _selectedActorId == actorId ? null : actorId;
    });
    final ctx = _feedSectionKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: AppSpacing.anim(context, AppSpacing.animStandard),
        curve: AppSpacing.animCurve,
        alignment: 0.05,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final asyncData = ref.watch(scopeDynamicsProvider(widget.scopeKey));
    final period = ref.watch(dynamicsPeriodForProvider(widget.scopeKey));
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hPad = AppSpacing.pagePadding(!isMobile);

    if (asyncData.hasValue) {
      _lastGoodData = asyncData.value;
    }
    final data = asyncData.asData?.value ?? _lastGoodData;
    final effectiveTitle = data?.scopeTitle ?? widget.scopeName;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
            widget.onBack,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: c.bgCanvas,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _DynamicsHeader(
                  title: 'Динамика · $effectiveTitle',
                  period: period,
                  onBack: widget.onBack,
                  onPeriodChanged: (next) => ref
                      .read(dynamicsPeriodsProvider.notifier)
                      .setPeriod(widget.scopeKey, next),
                ),
                Expanded(
                  child: _buildBody(
                    context,
                    c,
                    asyncData: asyncData,
                    data: data,
                    hPad: hPad,
                    isMobile: isMobile,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppColors c, {
    required AsyncValue<ScopeDynamicsData> asyncData,
    required ScopeDynamicsData? data,
    required double hPad,
    required bool isMobile,
  }) {
    if (asyncData.isLoading && data == null) {
      return _DynamicsLoadingPlaceholder(hPad: hPad, isMobile: isMobile);
    }

    if (asyncData.hasError && data == null) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Не удалось загрузить динамику',
        description: 'Проверьте доступ к данным и попробуйте снова.',
        action: AppButton(
          label: 'Повторить',
          variant: AppButtonVariant.secondary,
          onPressed: () => ref.invalidate(scopeDynamicsProvider(widget.scopeKey)),
        ),
      );
    }

    final resolved = data!;
    if (!resolved.hasAnyTasksInScope && resolved.activityTotalCount == 0) {
      return EmptyState(
        icon: Icons.show_chart_rounded,
        title: 'Здесь пока нет задач',
        description: 'Создайте задачи, чтобы увидеть прогресс и историю изменений.',
        action: AppButton(
          label: 'Назад',
          variant: AppButtonVariant.secondary,
          onPressed: widget.onBack,
        ),
      );
    }

    final filteredItems = resolved.filterFeed(
      actorId: _selectedActorId,
      actionFilter: _actionFilter,
    );
    final groupedFiltered = _groupItemsByDay(filteredItems, LocalDate.today());

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1140),
        child: CustomScrollView(
          controller: _scrollController,
          slivers: <Widget>[
            if (asyncData.hasError)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(hPad, AppSpacing.md, hPad, 0),
                sliver: SliverToBoxAdapter(
                  child: AppSurface(
                    level: AppSurfaceLevel.surface2,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    borderColor: c.borderStrong,
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.cloud_off_rounded,
                          size: 16,
                          color: c.textSecondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Показаны сохранённые данные',
                            style: AppTypography.meta(c)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                        AppButton(
                          label: 'Повторить',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.ghost,
                          onPressed: () => ref.invalidate(
                            scopeDynamicsProvider(widget.scopeKey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                AppSpacing.xl,
                hPad,
                0,
              ),
              sliver: SliverToBoxAdapter(
                child: _DynamicsKpiGrid(
                  kpis: resolved.kpis,
                  isMobile: isMobile,
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, AppSpacing.xl, hPad, 0),
              sliver: SliverToBoxAdapter(
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    if (constraints.maxWidth >= 920) {
                      final cardsWidth = constraints.maxWidth - AppSpacing.lg;
                      const surfaceHorizontalInset = (AppSpacing.lg + 1.0) * 2;
                      final trendContentWidth = math.max(
                        0.0,
                        cardsWidth * (3 / 5) - surfaceHorizontalInset,
                      );
                      final breakdownContentWidth = math.max(
                        0.0,
                        cardsWidth * (2 / 5) - surfaceHorizontalInset,
                      );
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              flex: 3,
                              child: ScopeTrendChart(
                                key: _trendChartKey,
                                buckets: resolved.trendBuckets,
                                latestProgressText: resolved.kpis.progressText,
                                isMobile: isMobile,
                                contentWidth: trendContentWidth,
                                stretchFooter: true,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              flex: 2,
                              child: ScopeBreakdownChart(
                                scopeKey: widget.scopeKey,
                                sectionRows: resolved.sectionBreakdown,
                                statusRows: resolved.statusBreakdown,
                                doneTotal: resolved.kpis.completedCount,
                                activeTotal: resolved.kpis.activeCount,
                                isMobile: isMobile,
                                contentWidth: breakdownContentWidth,
                                stretchFooter: true,
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final trend = ScopeTrendChart(
                      key: _trendChartKey,
                      buckets: resolved.trendBuckets,
                      latestProgressText: resolved.kpis.progressText,
                      isMobile: isMobile,
                    );
                    final breakdown = ScopeBreakdownChart(
                      scopeKey: widget.scopeKey,
                      sectionRows: resolved.sectionBreakdown,
                      statusRows: resolved.statusBreakdown,
                      doneTotal: resolved.kpis.completedCount,
                      activeTotal: resolved.kpis.activeCount,
                      isMobile: isMobile,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        trend,
                        const SizedBox(height: AppSpacing.lg),
                        breakdown,
                      ],
                    );
                  },
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(hPad, AppSpacing.xl, hPad, 0),
              sliver: SliverToBoxAdapter(
                child: resolved.isMultiwork
                    ? _MemberStatsSection(
                        stats: resolved.memberStats,
                        selectedActorId: _selectedActorId,
                        onSelectActor: _toggleMemberFilter,
                      )
                    : _PersonalRhythmCard(
                        rhythm: resolved.personalRhythm,
                        coverageNote: resolved.kpis.coverageNote,
                      ),
              ),
            ),
            SliverPadding(
              key: _feedSectionKey,
              padding: EdgeInsets.fromLTRB(hPad, AppSpacing.xl, hPad, AppSpacing.sm),
              sliver: SliverToBoxAdapter(
                child: _ActivityFeedHeader(
                  isMultiwork: resolved.isMultiwork,
                  actors: resolved.actors,
                  selectedActorId: _selectedActorId,
                  actionFilter: _actionFilter,
                  onActorChanged: (id) =>
                      setState(() => _selectedActorId = id),
                  onActionChanged: (f) => setState(() => _actionFilter = f),
                ),
              ),
            ),
            if (resolved.activityTotalCount == 0)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: AppSpacing.xl),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'За этот период нет изменений',
                          style: AppTypography.bodyDesktop(c)
                              .copyWith(color: c.textSecondary),
                        ),
                        if (resolved.period != DynamicsPeriod.all) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          AppButton(
                            label: 'Всё',
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.secondary,
                            onPressed: () => ref
                                .read(dynamicsPeriodsProvider.notifier)
                                .setPeriod(widget.scopeKey, DynamicsPeriod.all),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else if (groupedFiltered.isEmpty)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: AppSpacing.xl),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Нет изменений по фильтрам',
                          style: AppTypography.bodyDesktop(c)
                              .copyWith(color: c.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppButton(
                          label: 'Сбросить',
                          size: AppButtonSize.sm,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => setState(() {
                            _selectedActorId = null;
                            _actionFilter = DynamicsActionFilter.all;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                sliver: SliverList.builder(
                  itemCount: groupedFiltered.length,
                  itemBuilder: (ctx, index) => _ActivityDayGroupView(
                    group: groupedFiltered[index],
                    isMultiwork: resolved.isMultiwork,
                    isMobile: isMobile,
                    onOpenTask: (taskId) => _openTaskFromFeed(ctx, taskId),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                hPad,
                AppSpacing.lg,
                hPad,
                AppSpacing.xxl,
              ),
              sliver: SliverToBoxAdapter(
                child: Text(
                  'Хранится до ${ScopeDynamicsData.maxDisplayActivityItems} последних изменений',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Pinned header with explicit Back on both desktop and mobile
// =============================================================================

class _DynamicsHeader extends StatelessWidget {
  final String title;
  final DynamicsPeriod period;
  final VoidCallback onBack;
  final ValueChanged<DynamicsPeriod> onPeriodChanged;

  const _DynamicsHeader({
    required this.title,
    required this.period,
    required this.onBack,
    required this.onPeriodChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isMobile =
        MediaQuery.sizeOf(context).width < AppSpacing.desktopBreakpoint;
    final hPad = AppSpacing.pagePadding(!isMobile);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final periodControl = textScale >= 1.45
        ? Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final p in DynamicsPeriod.values)
                AppChoiceChip(
                  label: p.label,
                  selected: p == period,
                  onTap: () => onPeriodChanged(p),
                ),
            ],
          )
        : AppSegmentedControl<DynamicsPeriod>(
            expanded: isMobile,
            selected: period,
            items: const <({DynamicsPeriod value, String label})>[
              (value: DynamicsPeriod.days7, label: '7 дн'),
              (value: DynamicsPeriod.days30, label: '30 дн'),
              (value: DynamicsPeriod.days90, label: '90 дн'),
              (value: DynamicsPeriod.all, label: 'Всё'),
            ],
            onChanged: onPeriodChanged,
          );

    return Container(
      padding: EdgeInsets.fromLTRB(
        hPad,
        isMobile ? AppSpacing.md : AppSpacing.lg,
        hPad,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: c.bgCanvas,
        border: Border(
          bottom: BorderSide(color: c.borderSubtle, width: 1),
        ),
      ),
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final canInline =
              !isMobile && textScale < 1.45 && constraints.maxWidth >= 600;

          final titleRow = Row(
            children: <Widget>[
              AppIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Назад',
                onPressed: onBack,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.screenTitle(c).copyWith(
                      fontSize: isMobile ? 18.0 : null,
                    ),
                  ),
                ),
              ),
              if (canInline) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                periodControl,
              ],
            ],
          );

          if (canInline) return titleRow;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              titleRow,
              const SizedBox(height: AppSpacing.sm),
              periodControl,
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// KPI grid (4-col >=680, 2-col below, 1-col ultra narrow)
// =============================================================================

class _DynamicsKpiGrid extends StatelessWidget {
  final DynamicsKpis kpis;
  final bool isMobile;

  const _DynamicsKpiGrid({required this.kpis, required this.isMobile});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final gap = isMobile ? AppSpacing.sm : AppSpacing.md;

    final cards = <Widget>[
      AppMetricCard(
        label: 'Прогресс %',
        value: kpis.progressText,
        sub: kpis.progressPercent == null ? 'Нет задач для расчёта' : null,
      ),
      AppMetricCard(
        label: 'Выполнено',
        value: '${kpis.completedCount}',
        sub: kpis.coverageNote,
      ),
      AppMetricCard(
        label: 'Активные',
        value: '${kpis.activeCount}',
        sub: 'На сегодня',
      ),
      AppMetricCard(
        label: 'Изменений',
        value: kpis.changesText,
        sub: kpis.changesIsLowerBound ? 'По последним записям' : null,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LayoutBuilder(
          builder: (ctx, constraints) {
            final w = constraints.maxWidth;
            final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
            final cols = (w >= 680 && textScale < 1.6)
                ? 4
                : (w >= 280 ? 2 : 1);
            return _UniformHeightGrid(
              columns: cols,
              spacing: gap,
              runSpacing: gap,
              children: cards,
            );
          },
        ),
        if (kpis.progressPercent != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Прогресс — доля выполненных за период среди выполненных и активных',
            style: AppTypography.meta(c).copyWith(color: c.textMuted),
          ),
        ],
      ],
    );
  }
}

/// Lays out children into a fixed-column grid where every cell across all rows
/// shares the same height (the tallest child's intrinsic height at column width).
class _UniformHeightGrid extends MultiChildRenderObjectWidget {
  final int columns;
  final double spacing;
  final double runSpacing;

  const _UniformHeightGrid({
    required this.columns,
    required this.spacing,
    required this.runSpacing,
    required super.children,
  });

  @override
  _RenderUniformHeightGrid createRenderObject(BuildContext context) {
    return _RenderUniformHeightGrid(
      columns: columns,
      spacing: spacing,
      runSpacing: runSpacing,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderUniformHeightGrid renderObject,
  ) {
    renderObject
      ..columns = columns
      ..spacing = spacing
      ..runSpacing = runSpacing;
  }
}

class _UniformHeightGridParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderUniformHeightGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _UniformHeightGridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _UniformHeightGridParentData> {
  _RenderUniformHeightGrid({
    required this._columns,
    required this._spacing,
    required this._runSpacing,
  });

  int _columns;
  double _spacing;
  double _runSpacing;

  set columns(int value) {
    if (_columns == value) return;
    _columns = value;
    markNeedsLayout();
  }

  set spacing(double value) {
    if (_spacing == value) return;
    _spacing = value;
    markNeedsLayout();
  }

  set runSpacing(double value) {
    if (_runSpacing == value) return;
    _runSpacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _UniformHeightGridParentData) {
      child.parentData = _UniformHeightGridParentData();
    }
  }

  double _columnWidth(double totalWidth) {
    final cols = math.max(1, _columns);
    return math.max(0.0, (totalWidth - (cols - 1) * _spacing) / cols);
  }

  double _computeUniformRowHeight(double colWidth) {
    var maxH = 0.0;
    var child = firstChild;
    while (child != null) {
      final h = child.getMaxIntrinsicHeight(colWidth);
      if (h > maxH) maxH = h;
      child = childAfter(child);
    }
    return maxH;
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final cols = math.max(1, _columns);
    var maxW = 0.0;
    var child = firstChild;
    while (child != null) {
      final w = child.getMinIntrinsicWidth(height);
      if (w > maxW) maxW = w;
      child = childAfter(child);
    }
    return maxW * cols + (cols - 1) * _spacing;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final cols = math.max(1, _columns);
    var maxW = 0.0;
    var child = firstChild;
    while (child != null) {
      final w = child.getMaxIntrinsicWidth(height);
      if (w > maxW) maxW = w;
      child = childAfter(child);
    }
    return maxW * cols + (cols - 1) * _spacing;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    if (childCount == 0) return 0.0;
    final cols = math.max(1, _columns);
    final rows = (childCount / cols).ceil();
    final rowH = _computeUniformRowHeight(_columnWidth(width));
    return rows * rowH + (rows - 1) * _runSpacing;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (childCount == 0) return constraints.constrain(Size.zero);
    final totalW = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final cols = math.max(1, _columns);
    final rows = (childCount / cols).ceil();
    final rowH = _computeUniformRowHeight(_columnWidth(totalW));
    final totalH = rows * rowH + (rows - 1) * _runSpacing;
    return constraints.constrain(Size(totalW, totalH));
  }

  @override
  void performLayout() {
    if (childCount == 0) {
      size = constraints.constrain(Size.zero);
      return;
    }
    final cols = math.max(1, _columns);
    final totalW = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final colW = _columnWidth(totalW);
    final rowH = _computeUniformRowHeight(colW);
    final childConstraints = BoxConstraints.tightFor(width: colW, height: rowH);

    var index = 0;
    var child = firstChild;
    while (child != null) {
      child.layout(childConstraints, parentUsesSize: true);
      final col = index % cols;
      final row = index ~/ cols;
      final parentData = child.parentData! as _UniformHeightGridParentData;
      parentData.offset = Offset(
        col * (colW + _spacing),
        row * (rowH + _runSpacing),
      );
      index++;
      child = childAfter(child);
    }

    final rows = (childCount / cols).ceil();
    final totalH = rows * rowH + (rows - 1) * _runSpacing;
    size = constraints.constrain(Size(totalW, totalH));
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToFirstActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }
}

// =============================================================================
// ScopeTrendChart (CustomPainter matching HabitTrendChart aesthetic)
// =============================================================================

class ScopeTrendChart extends StatefulWidget {
  final List<DynamicsTrendBucket> buckets;
  final String latestProgressText;
  final bool isMobile;
  final double? contentWidth;
  final bool stretchFooter;

  const ScopeTrendChart({
    super.key,
    required this.buckets,
    required this.latestProgressText,
    required this.isMobile,
    this.contentWidth,
    this.stretchFooter = false,
  });

  @override
  State<ScopeTrendChart> createState() => ScopeTrendChartState();
}

class ScopeTrendChartState extends State<ScopeTrendChart> {
  int? _hoveredIndex;
  int? _pinnedIndex;
  bool _showDataTable = false;

  int? get _activeIndex => _pinnedIndex ?? _hoveredIndex;

  bool clearSelectionIfActive() {
    if (_pinnedIndex != null || _hoveredIndex != null) {
      setState(() {
        _pinnedIndex = null;
        _hoveredIndex = null;
      });
      return true;
    }
    return false;
  }

  List<DynamicsTrendBucket> _fitBuckets(double plotWidth) {
    final source = widget.buckets;
    if (source.isEmpty || plotWidth <= 0) return source;
    final maxSlots = math.max(1, (plotWidth / 12.0).floor());
    if (source.length <= maxSlots) return source;

    final groupSize = (source.length / maxSlots).ceil();
    final merged = <DynamicsTrendBucket>[];
    for (var i = 0; i < source.length; i += groupSize) {
      final endIdx = math.min(i + groupSize, source.length);
      final slice = source.sublist(i, endIdx);
      final created = slice.fold<int>(0, (sum, b) => sum + b.createdCount);
      final completed = slice.fold<int>(0, (sum, b) => sum + b.completedCount);
      int? lastPct;
      var anyCoverage = false;
      for (final b in slice) {
        if (b.hasCoverage) {
          anyCoverage = true;
          if (b.progressPercent != null) lastPct = b.progressPercent;
        }
      }
      final label = slice.first.start == slice.last.end
          ? slice.first.start.formatShortRussian()
          : '${slice.first.start.formatShortRussian()}–${slice.last.end.formatShortRussian()}';
      merged.add(
        DynamicsTrendBucket(
          start: slice.first.start,
          end: slice.last.end,
          label: label,
          createdCount: created,
          completedCount: completed,
          progressPercent: lastPct,
          hasCoverage: anyCoverage,
        ),
      );
    }
    return merged;
  }

  void _stepIndex(int delta, int count) {
    if (count == 0) return;
    final current = _activeIndex ?? (count - 1);
    final next = (current + delta).clamp(0, count - 1);
    setState(() {
      _pinnedIndex = next;
      _hoveredIndex = next;
    });
  }

  Widget _buildChartContent(AppColors c, double availableWidth) {
    final plotHeight = widget.isMobile ? 160.0 : 192.0;
    const leftAxis = 36.0;
    const rightAxis = 32.0;
    final plotWidth = math.max(
      60.0,
      availableWidth - leftAxis - rightAxis,
    );
    final displayBuckets = _fitBuckets(plotWidth);
    final safeActiveIdx =
        (_activeIndex != null && _activeIndex! < displayBuckets.length)
            ? _activeIndex
            : null;
    final activeBucket =
        safeActiveIdx != null ? displayBuckets[safeActiveIdx] : null;

    final headerTrailing = activeBucket != null
        ? '${activeBucket.progressPercent ?? '—'}${activeBucket.progressPercent != null ? '%' : ''}'
        : widget.latestProgressText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Flexible(
                  child: Text(
                    'Выполнение',
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.sectionTitle(c)
                        .copyWith(color: c.textPrimary),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  headerTrailing,
                  style: AppTypography.tabular(
                    AppTypography.sectionTitle(c).copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            AppButton(
              label: _showDataTable ? 'Скрыть данные' : 'Показать данные',
              size: AppButtonSize.sm,
              variant: AppButtonVariant.ghost,
              onPressed: () =>
                  setState(() => _showDataTable = !_showDataTable),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: plotHeight,
          child: _buildInteractivePlot(
            c,
            displayBuckets: displayBuckets,
            activeIndex: safeActiveIdx,
            activeBucket: activeBucket,
            leftAxis: leftAxis,
            rightAxis: rightAxis,
            plotHeight: plotHeight,
            totalWidth: availableWidth,
          ),
        ),
        if (widget.isMobile) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 36,
            child: activeBucket != null
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        '${activeBucket.label} · ${activeBucket.progressPercent == null ? '—' : '${activeBucket.progressPercent}%'}',
                        style: AppTypography.tabular(
                          AppTypography.meta(c).copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        'Создано: ${activeBucket.createdCount} · Выполнено: ${activeBucket.completedCount}',
                        style: AppTypography.tabular(
                          AppTypography.meta(c)
                              .copyWith(color: c.textSecondary),
                        ),
                      ),
                    ],
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Нажмите на график для деталей',
                      style: AppTypography.meta(c)
                          .copyWith(color: c.textMuted),
                    ),
                  ),
          ),
        ],
        if (widget.stretchFooter && !_showDataTable)
          const Spacer()
        else
          const SizedBox(height: AppSpacing.md),
        if (widget.stretchFooter && !_showDataTable)
          const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _LegendLineItem(color: c.accentPrimary, label: 'Прогресс %'),
            _LegendOutlineBarItem(
              color: c.textSecondary,
              label: 'Создано',
            ),
            _LegendSolidBarItem(
              color: c.accentPrimary,
              label: 'Выполнено',
            ),
          ],
        ),
        if (_showDataTable) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Divider(color: c.borderSubtle, height: 1),
          const SizedBox(height: AppSpacing.sm),
          _TrendDataTable(buckets: displayBuckets),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: widget.contentWidth != null
          ? _buildChartContent(c, widget.contentWidth!)
          : LayoutBuilder(
              builder: (ctx, constraints) =>
                  _buildChartContent(c, constraints.maxWidth),
            ),
    );
  }

  Widget _buildInteractivePlot(
    AppColors c, {
    required List<DynamicsTrendBucket> displayBuckets,
    required int? activeIndex,
    required DynamicsTrendBucket? activeBucket,
    required double leftAxis,
    required double rightAxis,
    required double plotHeight,
    required double totalWidth,
  }) {
    final plotWidth = math.max(10.0, totalWidth - leftAxis - rightAxis);

    int? indexAt(Offset pos) {
      if (displayBuckets.isEmpty) return null;
      final relX = (pos.dx - leftAxis).clamp(0.0, plotWidth);
      final step = plotWidth / displayBuckets.length;
      return (relX / step).floor().clamp(0, displayBuckets.length - 1);
    }

    final tooltipLeft = (activeIndex != null && displayBuckets.isNotEmpty)
        ? leftAxis +
            (activeIndex + 0.5) * (plotWidth / displayBuckets.length) +
            8
        : 0.0;
    final flipTooltip = tooltipLeft + 170 > totalWidth;

    String describeBucket(DynamicsTrendBucket b) =>
        '${b.label}: ${b.progressPercent == null ? 'нет данных' : '${b.progressPercent}%'}, создано ${b.createdCount}, выполнено ${b.completedCount}';
    final semanticsIdx = activeIndex ?? (displayBuckets.length - 1);
    final currentSemanticsValue = activeBucket != null
        ? describeBucket(activeBucket)
        : 'Текущий прогресс: ${widget.latestProgressText}';
    final increasedSemanticsValue = displayBuckets.isEmpty
        ? null
        : describeBucket(
            displayBuckets[(semanticsIdx + 1).clamp(0, displayBuckets.length - 1)],
          );
    final decreasedSemanticsValue = displayBuckets.isEmpty
        ? null
        : describeBucket(
            displayBuckets[(semanticsIdx - 1).clamp(0, displayBuckets.length - 1)],
          );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _stepIndex(-1, displayBuckets.length),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _stepIndex(1, displayBuckets.length),
        const SingleActivator(LogicalKeyboardKey.home): () =>
            _stepIndex(-displayBuckets.length, displayBuckets.length),
        const SingleActivator(LogicalKeyboardKey.end): () =>
            _stepIndex(displayBuckets.length, displayBuckets.length),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            clearSelectionIfActive(),
      },
      child: Focus(
        child: Semantics(
          label: 'График выполнения и создания задач',
          value: currentSemanticsValue,
          increasedValue: increasedSemanticsValue,
          decreasedValue: decreasedSemanticsValue,
          onIncrease: displayBuckets.isEmpty
              ? null
              : () => _stepIndex(1, displayBuckets.length),
          onDecrease: displayBuckets.isEmpty
              ? null
              : () => _stepIndex(-1, displayBuckets.length),
          child: MouseRegion(
            onHover: (ev) {
              if (_pinnedIndex != null) return;
              final idx = indexAt(ev.localPosition);
              if (idx != _hoveredIndex) {
                setState(() => _hoveredIndex = idx);
              }
            },
            onExit: (_) {
              if (_pinnedIndex == null && _hoveredIndex != null) {
                setState(() => _hoveredIndex = null);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final idx = indexAt(d.localPosition);
                if (idx == null) return;
                setState(() {
                  if (_pinnedIndex == idx) {
                    _pinnedIndex = null;
                    _hoveredIndex = null;
                  } else {
                    _pinnedIndex = idx;
                    _hoveredIndex = idx;
                  }
                });
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  RepaintBoundary(
                    child: CustomPaint(
                      size: Size(totalWidth, plotHeight),
                      painter: _ScopeTrendPainter(
                        buckets: displayBuckets,
                        activeIndex: activeIndex,
                        colors: c,
                        leftAxis: leftAxis,
                        rightAxis: rightAxis,
                      ),
                    ),
                  ),
                  if (!widget.isMobile &&
                      activeBucket != null &&
                      activeIndex != null)
                    Positioned(
                      top: 4,
                      left: flipTooltip
                          ? math.max(
                              leftAxis,
                              leftAxis +
                                  (activeIndex + 0.5) *
                                      (plotWidth / displayBuckets.length) -
                                  176,
                            )
                          : tooltipLeft,
                      child: IgnorePointer(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 184),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: c.cardSurface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusControl,
                            ),
                            border: Border.all(
                              color: c.borderStrong,
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '${activeBucket.label} · ${activeBucket.progressPercent == null ? '—' : '${activeBucket.progressPercent}%'}',
                                style: AppTypography.tabular(
                                  AppTypography.meta(c).copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Создано: ${activeBucket.createdCount} · Выполнено: ${activeBucket.completedCount}',
                                style: AppTypography.tabular(
                                  AppTypography.meta(c).copyWith(
                                    color: c.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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

class _ScopeTrendPainter extends CustomPainter {
  final List<DynamicsTrendBucket> buckets;
  final int? activeIndex;
  final AppColors colors;
  final double leftAxis;
  final double rightAxis;

  const _ScopeTrendPainter({
    required this.buckets,
    required this.activeIndex,
    required this.colors,
    required this.leftAxis,
    required this.rightAxis,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (buckets.isEmpty) return;

    const topPad = 10.0;
    const bottomPad = 24.0;
    final plotWidth = math.max(10.0, size.width - leftAxis - rightAxis);
    final plotHeight = math.max(10.0, size.height - topPad - bottomPad);
    final step = plotWidth / buckets.length;

    final maxCount = math.max(
      1,
      buckets.fold<int>(
        0,
        (m, b) => math.max(m, math.max(b.createdCount, b.completedCount)),
      ),
    );

    final axisStyle = AppTypography.tabular(
      TextStyle(
        fontFamily: AppTypography.fontFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        color: colors.textMuted,
      ),
    );

    // 3 horizontal borderSubtle rules (0 / 50 / 100%)
    final rulePaint = Paint()
      ..color = colors.borderSubtle
      ..strokeWidth = 1.0;

    for (final ratio in <double>[0.0, 0.5, 1.0]) {
      final y = topPad + plotHeight * (1.0 - ratio);
      canvas.drawLine(
        Offset(leftAxis, y),
        Offset(leftAxis + plotWidth, y),
        rulePaint,
      );

      final pctTp = TextPainter(
        text: TextSpan(text: '${(ratio * 100).round()}%', style: axisStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      pctTp.paint(
        canvas,
        Offset(leftAxis - pctTp.width - 6, y - pctTp.height / 2),
      );

      final cntVal = (maxCount * ratio).round();
      final cntTp = TextPainter(
        text: TextSpan(text: '$cntVal', style: axisStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      cntTp.paint(
        canvas,
        Offset(leftAxis + plotWidth + 6, y - cntTp.height / 2),
      );
    }

    // Active bucket vertical guide
    if (activeIndex != null && activeIndex! < buckets.length) {
      final gx = leftAxis + (activeIndex! + 0.5) * step;
      final guidePaint = Paint()
        ..color = colors.borderStrong
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(gx, topPad),
        Offset(gx, topPad + plotHeight),
        guidePaint,
      );
    }

    // Paired bars behind the line
    final barWidth = ((step - 4.0) / 2.0).clamp(3.0, 12.0);
    final outlinePaint = Paint()
      ..color = colors.textSecondary
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final fillBarPaint = Paint()
      ..color = colors.accentPrimary.withValues(alpha: 0.28)
      ..style = PaintingStyle.fill;
    final topEdgePaint = Paint()
      ..color = colors.accentPrimary
      ..strokeWidth = 1.25;

    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      final cx = leftAxis + (i + 0.5) * step;
      const barGap = 2.0;

      if (b.createdCount > 0) {
        final h = (b.createdCount / maxCount) * plotHeight;
        final rect = Rect.fromLTWH(
          cx - barWidth - barGap / 2,
          topPad + plotHeight - h,
          barWidth,
          h,
        );
        canvas.drawRect(rect, outlinePaint);
      }
      if (b.completedCount > 0) {
        final h = (b.completedCount / maxCount) * plotHeight;
        final leftX = cx + barGap / 2;
        final topY = topPad + plotHeight - h;
        final rect = Rect.fromLTWH(leftX, topY, barWidth, h);
        canvas.drawRect(rect, fillBarPaint);
        canvas.drawLine(
          Offset(leftX, topY),
          Offset(leftX + barWidth, topY),
          topEdgePaint,
        );
      }
    }

    // Completion % line with gaps at unknowns & 0.06 solid underfill
    final linePaint = Paint()
      ..color = colors.accentPrimary
      ..strokeWidth = 1.75
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final areaPaint = Paint()
      ..color = colors.accentPrimary.withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;

    final segments = <List<Offset>>[];
    List<Offset>? currentSegment;
    for (var i = 0; i < buckets.length; i++) {
      final b = buckets[i];
      if (!b.hasCoverage || b.progressPercent == null) {
        if (currentSegment != null && currentSegment.isNotEmpty) {
          segments.add(currentSegment);
          currentSegment = null;
        }
        continue;
      }
      final cx = leftAxis + (i + 0.5) * step;
      final clamped = (b.progressPercent! / 100.0).clamp(0.0, 1.0);
      final y = topPad + plotHeight * (1.0 - clamped);
      (currentSegment ??= <Offset>[]).add(Offset(cx, y));
    }
    if (currentSegment != null && currentSegment.isNotEmpty) {
      segments.add(currentSegment);
    }

    final singleDotPaint = Paint()
      ..color = colors.accentPrimary
      ..style = PaintingStyle.fill;
    for (final seg in segments) {
      if (seg.length == 1) {
        canvas.drawCircle(seg.first, 2.5, singleDotPaint);
      } else {
        final linePath = Path()..moveTo(seg.first.dx, seg.first.dy);
        final areaPath = Path()
          ..moveTo(seg.first.dx, topPad + plotHeight)
          ..lineTo(seg.first.dx, seg.first.dy);
        for (var i = 1; i < seg.length; i++) {
          linePath.lineTo(seg[i].dx, seg[i].dy);
          areaPath.lineTo(seg[i].dx, seg[i].dy);
        }
        areaPath
          ..lineTo(seg.last.dx, topPad + plotHeight)
          ..close();
        canvas.drawPath(areaPath, areaPaint);
        canvas.drawPath(linePath, linePaint);
      }
    }

    // Selected point dot (4 radius textPrimary)
    if (activeIndex != null && activeIndex! < buckets.length) {
      final b = buckets[activeIndex!];
      if (b.hasCoverage && b.progressPercent != null) {
        final cx = leftAxis + (activeIndex! + 0.5) * step;
        final clamped = (b.progressPercent! / 100.0).clamp(0.0, 1.0);
        final y = topPad + plotHeight * (1.0 - clamped);
        final selPaint = Paint()
          ..color = colors.textPrimary
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(cx, y), 4.0, selPaint);
      }
    }

    // Bottom X date ticks without overlap
    final candidateIndices = <int>[
      0,
      if (buckets.length >= 4) (buckets.length - 1) ~/ 2,
      if (buckets.length > 1) buckets.length - 1,
    ];
    double lastRight = -1000;
    for (final idx in candidateIndices) {
      final tp = TextPainter(
        text: TextSpan(text: buckets[idx].label, style: axisStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final centerX = leftAxis + (idx + 0.5) * step;
      double x = centerX - tp.width / 2;
      if (idx == 0) {
        x = leftAxis;
      } else if (idx == buckets.length - 1) {
        x = leftAxis + plotWidth - tp.width;
      }
      if (x >= lastRight + 8) {
        tp.paint(canvas, Offset(x, size.height - tp.height));
        lastRight = x + tp.width;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ScopeTrendPainter oldDelegate) {
    return oldDelegate.buckets != buckets ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.colors != colors ||
        oldDelegate.leftAxis != leftAxis ||
        oldDelegate.rightAxis != rightAxis;
  }
}

class _LegendLineItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendLineItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(width: 14, height: 2, color: color),
        const SizedBox(width: 6),
        Text(label, style: AppTypography.meta(c).copyWith(color: c.textSecondary)),
      ],
    );
  }
}

class _LegendOutlineBarItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendOutlineBarItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppTypography.meta(c).copyWith(color: c.textSecondary)),
      ],
    );
  }
}

class _LegendSolidBarItem extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendSolidBarItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.28),
            border: Border(top: BorderSide(color: color, width: 1.5)),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppTypography.meta(c).copyWith(color: c.textSecondary)),
      ],
    );
  }
}

class _TrendDataTable extends StatelessWidget {
  final List<DynamicsTrendBucket> buckets;
  const _TrendDataTable({required this.buckets});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: <Widget>[
              Expanded(child: Text('Период', style: AppTypography.meta(c))),
              SizedBox(
                width: 52,
                child: Text(
                  '%',
                  textAlign: TextAlign.right,
                  style: AppTypography.meta(c),
                ),
              ),
              SizedBox(
                width: 68,
                child: Text(
                  'Создано',
                  textAlign: TextAlign.right,
                  style: AppTypography.meta(c),
                ),
              ),
              SizedBox(
                width: 80,
                child: Text(
                  'Выполнено',
                  textAlign: TextAlign.right,
                  style: AppTypography.meta(c),
                ),
              ),
            ],
          ),
        ),
        for (final b in buckets)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: c.borderSubtle, width: 1),
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    b.label,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(color: c.textPrimary),
                    ),
                  ),
                ),
                SizedBox(
                  width: 52,
                  child: Text(
                    b.progressPercent == null ? '—' : '${b.progressPercent}%',
                    textAlign: TextAlign.right,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(color: c.textPrimary),
                    ),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: Text(
                    '${b.createdCount}',
                    textAlign: TextAlign.right,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(color: c.textSecondary),
                    ),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    '${b.completedCount}',
                    textAlign: TextAlign.right,
                    style: AppTypography.tabular(
                      AppTypography.meta(c).copyWith(color: c.textSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// =============================================================================
// ScopeBreakdownChart (Секции | Статусы)
// =============================================================================

enum _BreakdownMode { sections, statuses }

class ScopeBreakdownChart extends StatefulWidget {
  final DynamicsScopeKey scopeKey;
  final List<DynamicsBreakdownRow> sectionRows;
  final List<DynamicsBreakdownRow> statusRows;
  final int doneTotal;
  final int activeTotal;
  final bool isMobile;
  final double? contentWidth;
  final bool stretchFooter;

  const ScopeBreakdownChart({
    super.key,
    required this.scopeKey,
    required this.sectionRows,
    required this.statusRows,
    required this.doneTotal,
    required this.activeTotal,
    required this.isMobile,
    this.contentWidth,
    this.stretchFooter = false,
  });

  @override
  State<ScopeBreakdownChart> createState() => _ScopeBreakdownChartState();
}

class _ScopeBreakdownChartState extends State<ScopeBreakdownChart> {
  late _BreakdownMode _mode;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.scopeKey.kind == DynamicsScopeKind.project
        ? _BreakdownMode.sections
        : _BreakdownMode.statuses;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = _mode == _BreakdownMode.sections
        ? widget.sectionRows
        : widget.statusRows;
    final visibleRows = _showAll || rows.length <= 6 ? rows : rows.sublist(0, 6);
    final maxTotal = math.max(
      1,
      rows.fold<int>(0, (m, r) => math.max(m, r.totalCount)),
    );

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              Text(
                'Распределение',
                style:
                    AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
              ),
              AppSegmentedControl<_BreakdownMode>(
                selected: _mode,
                items: const <({_BreakdownMode value, String label})>[
                  (value: _BreakdownMode.sections, label: 'Секции'),
                  (value: _BreakdownMode.statuses, label: 'Статусы'),
                ],
                onChanged: (next) => setState(() {
                  _mode = next;
                  _showAll = false;
                }),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (visibleRows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Text(
                'Нет задач для распределения',
                style: AppTypography.meta(c).copyWith(color: c.textMuted),
              ),
            )
          else
            for (final row in visibleRows)
              _BreakdownBarRow(
                row: row,
                maxTotal: maxTotal,
                isMobile: widget.isMobile,
                stackedOverride: widget.contentWidth != null
                    ? widget.contentWidth! < 340
                    : null,
              ),
          if (rows.length > 6) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                label: _showAll ? 'Свернуть' : 'Показать все (${rows.length})',
                size: AppButtonSize.sm,
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _showAll = !_showAll),
              ),
            ),
          ],
          if (widget.stretchFooter) const Spacer(),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.accentPrimary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('Выполнено', style: AppTypography.meta(c)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 10,
                    height: 8,
                    decoration: BoxDecoration(
                      color: c.textSecondary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text('Активные', style: AppTypography.meta(c)),
                ],
              ),
              Text(
                'Всего ${widget.doneTotal + widget.activeTotal} · Выполнено ${widget.doneTotal}',
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BreakdownBarRow extends StatelessWidget {
  final DynamicsBreakdownRow row;
  final int maxTotal;
  final bool isMobile;
  final bool? stackedOverride;

  const _BreakdownBarRow({
    required this.row,
    required this.maxTotal,
    required this.isMobile,
    this.stackedOverride,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final displayLabel = row.projectQualifier != null
        ? '${row.label} · ${row.projectQualifier}'
        : row.label;
    final totalRatio = (row.totalCount / maxTotal).clamp(0.0, 1.0);
    final doneShare =
        row.totalCount == 0 ? 0.0 : (row.doneCount / row.totalCount);

    const totalScale = 10000;
    final filledFlex = row.totalCount == 0
        ? 0
        : (totalRatio * totalScale).round().clamp(1, totalScale);
    final doneFlex = row.doneCount == 0 || filledFlex == 0
        ? 0
        : (filledFlex * doneShare).round().clamp(1, filledFlex);
    final activeFlex = row.doneCount < row.totalCount
        ? math.max(0, filledFlex - doneFlex)
        : 0;
    final emptyFlex = math.max(0, totalScale - doneFlex - activeFlex);

    final track = Container(
      height: 8,
      decoration: BoxDecoration(
        color: c.bgSurface3,
        borderRadius: BorderRadius.circular(4),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: <Widget>[
          if (doneFlex > 0)
            Expanded(
              flex: doneFlex,
              child: Container(height: 8, color: c.accentPrimary),
            ),
          if (activeFlex > 0)
            Expanded(
              flex: activeFlex,
              child: Container(height: 8, color: c.textSecondary),
            ),
          if (emptyFlex > 0)
            Expanded(
              flex: emptyFlex,
              child: const SizedBox.shrink(),
            ),
        ],
      ),
    );

    Widget buildRow(bool stacked) {
      final minH = isMobile ? AppSpacing.touchTargetMobile : 36.0;

      if (stacked) {
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minH),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c)
                            .copyWith(fontSize: 13.5),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${row.totalCount} · ${row.percent}%',
                      style: AppTypography.tabular(
                        AppTypography.meta(c).copyWith(color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                track,
              ],
            ),
          ),
        );
      }

      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minH),
        child: Row(
          children: <Widget>[
            Flexible(
              flex: 4,
              fit: FlexFit.tight,
              child: Text(
                displayLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyDesktop(c).copyWith(fontSize: 13.5),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(flex: 5, child: track),
            const SizedBox(width: AppSpacing.sm),
            SizedBox(
              width: 66,
              child: Text(
                '${row.totalCount} · ${row.percent}%',
                textAlign: TextAlign.right,
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(color: c.textPrimary),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label:
          '$displayLabel: ${row.totalCount}, выполнено ${row.doneCount} (${row.percent}%)',
      child: stackedOverride != null
          ? buildRow(stackedOverride!)
          : LayoutBuilder(
              builder: (ctx, constraints) =>
                  buildRow(constraints.maxWidth < 340),
            ),
    );
  }
}

// =============================================================================
// User statistics: Multiwork member table OR Solo personal rhythm
// =============================================================================

class _MemberStatsSection extends StatelessWidget {
  final List<DynamicsMemberStat> stats;
  final String? selectedActorId;
  final ValueChanged<String> onSelectActor;

  const _MemberStatsSection({
    required this.stats,
    required this.selectedActorId,
    required this.onSelectActor,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Участники',
          style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (ctx, constraints) {
            final textScale = MediaQuery.textScalerOf(ctx).scale(1.0);
            final stacked = constraints.maxWidth < 680 || textScale >= 1.5;

            if (stacked) {
              return Column(
                children: <Widget>[
                  for (final stat in stats)
                    _MemberStackedCard(
                      stat: stat,
                      selected: selectedActorId ==
                          (stat.memberId ?? '__unknown__'),
                      onTap: () =>
                          onSelectActor(stat.memberId ?? '__unknown__'),
                    ),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  height: 40,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: c.borderSubtle, width: 1),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text('Никнейм', style: AppTypography.meta(c)),
                      ),
                      _TableNumHeader('Выполнено'),
                      _TableNumHeader('Создано'),
                      _TableNumHeader('В работе'),
                      _TableNumHeader('% закрытия'),
                    ],
                  ),
                ),
                for (final stat in stats)
                  _MemberTableRow(
                    stat: stat,
                    selected:
                        selectedActorId == (stat.memberId ?? '__unknown__'),
                    onTap: () => onSelectActor(stat.memberId ?? '__unknown__'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TableNumHeader extends StatelessWidget {
  final String label;
  const _TableNumHeader(this.label);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 96,
      child: Text(
        label,
        textAlign: TextAlign.right,
        style: AppTypography.meta(c),
      ),
    );
  }
}

class _MemberTableRow extends StatelessWidget {
  final DynamicsMemberStat stat;
  final bool selected;
  final VoidCallback onTap;

  const _MemberTableRow({
    required this.stat,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closureText =
        stat.closurePercent == null ? '—' : '${stat.closurePercent}%';

    return Semantics(
      button: true,
      selected: selected,
      label:
          '${stat.nickname}: выполнено ${stat.completedCount}, создано ${stat.createdCount}, в работе ${stat.inProgressCount}, закрытие $closureText',
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        hoverColor: c.hoverFill,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.activeFill : null,
            border: Border(
              bottom: BorderSide(color: c.borderSubtle, width: 1),
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    if (selected) ...<Widget>[
                      Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: c.accentPrimary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        stat.nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyDesktop(c).copyWith(
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _TableNumCell('${stat.completedCount}'),
              _TableNumCell('${stat.createdCount}'),
              _TableNumCell('${stat.inProgressCount}'),
              _TableNumCell(closureText, strong: true),
            ],
          ),
        ),
      ),
    );
  }
}

class _TableNumCell extends StatelessWidget {
  final String value;
  final bool strong;
  const _TableNumCell(this.value, {this.strong = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 96,
      child: Text(
        value,
        textAlign: TextAlign.right,
        style: AppTypography.tabular(
          AppTypography.bodyDesktop(c).copyWith(
            fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
            color: strong ? c.textPrimary : c.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MemberStackedCard extends StatelessWidget {
  final DynamicsMemberStat stat;
  final bool selected;
  final VoidCallback onTap;

  const _MemberStackedCard({
    required this.stat,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final closureText =
        stat.closurePercent == null ? '—' : '${stat.closurePercent}%';

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? c.activeFill : null,
            border: Border(
              bottom: BorderSide(color: c.borderSubtle, width: 1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  if (selected) ...<Widget>[
                    Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: c.accentPrimary,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: Text(
                      stat.nickname,
                      style: AppTypography.bodyMobile(c).copyWith(
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    closureText,
                    style: AppTypography.tabular(
                      AppTypography.bodyMobile(c).copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: 4,
                children: <Widget>[
                  Text(
                    'Выполнено ${stat.completedCount}',
                    style: AppTypography.tabular(AppTypography.meta(c)),
                  ),
                  Text(
                    'Создано ${stat.createdCount}',
                    style: AppTypography.tabular(AppTypography.meta(c)),
                  ),
                  Text(
                    'В работе ${stat.inProgressCount}',
                    style: AppTypography.tabular(AppTypography.meta(c)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonalRhythmCard extends StatelessWidget {
  final DynamicsPersonalRhythm? rhythm;
  final String? coverageNote;

  const _PersonalRhythmCard({
    required this.rhythm,
    required this.coverageNote,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = rhythm;
    final avgWeekText = (r == null || !r.hasReliableCoverage)
        ? '—'
        : r.avgPerWeek.toStringAsFixed(1).replaceAll('.', ',');
    final speedText = (r == null || !r.hasReliableCoverage)
        ? '—'
        : '${r.perDay.toStringAsFixed(2).replaceAll('.', ',')} задач/день';
    final dayText =
        (r == null || !r.hasReliableCoverage) ? '—' : r.mostActiveWeekdayLabel;

    return AppSurface(
      level: AppSurfaceLevel.surface2,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Личный ритм',
            style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xl,
            runSpacing: AppSpacing.md,
            children: <Widget>[
              _RhythmStatItem(label: 'В среднем за неделю', value: avgWeekText),
              _RhythmStatItem(label: 'Скорость выполнения', value: speedText),
              _RhythmStatItem(label: 'Самый активный день', value: dayText),
            ],
          ),
          if (coverageNote != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              coverageNote!,
              style: AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _RhythmStatItem extends StatelessWidget {
  final String label;
  final String value;
  const _RhythmStatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: AppTypography.meta(c)),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppTypography.tabular(
            TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// ScopeActivityFeed (actor dropdown + mutually exclusive chips + day rail)
// =============================================================================

class _ActivityFeedHeader extends StatelessWidget {
  final bool isMultiwork;
  final List<DynamicsActorOption> actors;
  final String? selectedActorId;
  final DynamicsActionFilter actionFilter;
  final ValueChanged<String?> onActorChanged;
  final ValueChanged<DynamicsActionFilter> onActionChanged;

  const _ActivityFeedHeader({
    required this.isMultiwork,
    required this.actors,
    required this.selectedActorId,
    required this.actionFilter,
    required this.onActorChanged,
    required this.onActionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    String actorButtonLabel = 'Все участники';
    if (selectedActorId != null) {
      for (final a in actors) {
        if (a.id == selectedActorId) {
          actorButtonLabel = a.nickname;
          break;
        }
      }
      if (selectedActorId == '__unknown__') {
        actorButtonLabel = 'Неизвестно';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'История изменений',
          style: AppTypography.sectionTitle(c).copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (isMultiwork && actors.isNotEmpty) ...<Widget>[
                AppFilterMenuButton<String?>(
                  label: actorButtonLabel,
                  active: selectedActorId != null,
                  tooltip: 'Фильтр по участнику',
                  items: <({
                    String? value,
                    String label,
                    Color? dotColor,
                    bool selected
                  })>[
                    (
                      value: null,
                      label: 'Все участники',
                      dotColor: null,
                      selected: selectedActorId == null,
                    ),
                    for (final a in actors)
                      (
                        value: a.id,
                        label: a.nickname,
                        dotColor: null,
                        selected: selectedActorId == a.id,
                      ),
                  ],
                  onSelected: onActorChanged,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              for (var i = 0; i < DynamicsActionFilter.values.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                AppChoiceChip(
                  label: DynamicsActionFilter.values[i].label,
                  selected: actionFilter == DynamicsActionFilter.values[i],
                  onTap: () => onActionChanged(DynamicsActionFilter.values[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

List<ActivityFeedDayGroup> _groupItemsByDay(
  List<ActivityFeedItem> items,
  LocalDate today,
) {
  final byDay = <LocalDate, List<ActivityFeedItem>>{};
  for (final item in items) {
    final day = LocalDate.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(item.occurredAt),
    );
    byDay.putIfAbsent(day, () => <ActivityFeedItem>[]).add(item);
  }
  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return days.map((d) {
    final diff = d.differenceInDays(today);
    final label = switch (diff) {
      0 => 'Сегодня',
      -1 => 'Вчера',
      _ => '${d.formatDayMonthRussian()} ${d.year}',
    };
    return ActivityFeedDayGroup(
      day: d,
      headerLabel: label,
      items: byDay[d]!,
    );
  }).toList(growable: false);
}

class _ActivityDayGroupView extends StatelessWidget {
  final ActivityFeedDayGroup group;
  final bool isMultiwork;
  final bool isMobile;
  final ValueChanged<String>? onOpenTask;

  const _ActivityDayGroupView({
    required this.group,
    required this.isMultiwork,
    required this.isMobile,
    this.onOpenTask,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
          child: Text(group.headerLabel, style: AppTypography.sectionTitle(c)),
        ),
        for (var i = 0; i < group.items.length; i++)
          _ActivityTimelineRow(
            item: group.items[i],
            isFirst: i == 0,
            isLast: i == group.items.length - 1,
            isMultiwork: isMultiwork,
            isMobile: isMobile,
            onOpenTask: onOpenTask,
          ),
      ],
    );
  }
}

class _ActivityTimelineRow extends StatelessWidget {
  final ActivityFeedItem item;
  final bool isFirst;
  final bool isLast;
  final bool isMultiwork;
  final bool isMobile;
  final ValueChanged<String>? onOpenTask;

  const _ActivityTimelineRow({
    required this.item,
    required this.isFirst,
    required this.isLast,
    required this.isMultiwork,
    required this.isMobile,
    this.onOpenTask,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dt = DateTime.fromMillisecondsSinceEpoch(item.occurredAt);
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final timeStr = '$hh:$mm';

    final (IconData icon, Color iconColor) = switch (item.actionType) {
      'created' => (Icons.add_rounded, c.accentPrimary),
      'completed' => (Icons.check_rounded, c.semanticSuccess),
      'deleted' => (Icons.delete_rounded, c.semanticDanger),
      _ => (Icons.edit_rounded, c.textSecondary),
    };

    final titleText = item.taskTitle.trim();
    final summaryText = item.summaryRu.trim();
    final summaryHasTitle = titleText.isNotEmpty &&
        summaryText.toLowerCase().contains(titleText.toLowerCase());
    final canOpen = item.actionType != 'deleted' &&
        item.isTaskLive &&
        item.isTaskAccessible &&
        onOpenTask != null;

    final Widget contentBody;
    if (isMobile) {
      final secondLineSpans = <InlineSpan>[
        if (isMultiwork && titleText.isNotEmpty && !summaryHasTitle) ...<InlineSpan>[
          TextSpan(
            text: '«$titleText»',
            style: AppTypography.meta(c).copyWith(
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
          if (summaryText.isNotEmpty)
            TextSpan(
              text: ' · $summaryText',
              style: AppTypography.meta(c).copyWith(color: c.textSecondary),
            ),
        ] else if (summaryText.isNotEmpty)
          TextSpan(
            text: summaryText,
            style: AppTypography.meta(c).copyWith(color: c.textSecondary),
          ),
      ];

      contentBody = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: isMultiwork
                    ? Text(
                        item.actorNickname ?? 'Неизвестно',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMobile(c).copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: c.textPrimary,
                        ),
                      )
                    : Text(
                        titleText.isNotEmpty ? '«$titleText»' : summaryText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMobile(c).copyWith(
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                          color: c.textPrimary,
                        ),
                      ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                timeStr,
                style: AppTypography.tabular(
                  AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
          if (secondLineSpans.isNotEmpty &&
              (isMultiwork || (titleText.isNotEmpty && !summaryHasTitle))) ...<Widget>[
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: secondLineSpans)),
          ],
        ],
      );
    } else {
      final spans = <InlineSpan>[
        if (isMultiwork)
          TextSpan(
            text: '${item.actorNickname ?? 'Неизвестно'}  ',
            style: AppTypography.bodyDesktop(c).copyWith(
              fontWeight: FontWeight.w600,
              color: c.textPrimary,
            ),
          ),
        if (titleText.isNotEmpty && !summaryHasTitle) ...<InlineSpan>[
          TextSpan(
            text: '«$titleText»',
            style: AppTypography.bodyDesktop(c).copyWith(
              fontWeight: FontWeight.w500,
              color: c.textPrimary,
            ),
          ),
          if (summaryText.isNotEmpty)
            TextSpan(
              text: ' · $summaryText',
              style: AppTypography.bodyDesktop(c).copyWith(
                color: c.textSecondary,
              ),
            ),
        ] else
          TextSpan(
            text: summaryText.isNotEmpty ? summaryText : '«$titleText»',
            style: AppTypography.bodyDesktop(c).copyWith(
              color: c.textSecondary,
            ),
          ),
      ];

      contentBody = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text.rich(TextSpan(children: spans)),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            timeStr,
            style: AppTypography.tabular(
              AppTypography.meta(c).copyWith(color: c.textMuted),
            ),
          ),
        ],
      );
    }

    final paddedContent = ConstrainedBox(
      constraints: BoxConstraints(minHeight: isMobile ? 56 : 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: contentBody,
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                if (!(isFirst && isLast))
                  Positioned(
                    top: isFirst ? 22 : 0,
                    bottom: isLast ? 22 : 0,
                    left: 10.5,
                    child: Container(
                      width: 1,
                      color: c.borderSubtle,
                    ),
                  ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: c.bgCanvas,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.borderSubtle, width: 1),
                      ),
                      child: Icon(icon, size: 13, color: iconColor),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: canOpen
                ? Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () => onOpenTask!(item.taskId),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusControl),
                      splashFactory: NoSplash.splashFactory,
                      hoverColor: c.hoverFill,
                      child: paddedContent,
                    ),
                  )
                : paddedContent,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Static loading placeholder
// =============================================================================

class _DynamicsLoadingPlaceholder extends StatelessWidget {
  final double hPad;
  final bool isMobile;

  const _DynamicsLoadingPlaceholder({
    required this.hPad,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Загружаем динамику',
      child: SingleChildScrollView(
        padding: EdgeInsets.all(hPad),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Загружаем динамику…',
                  style: AppTypography.meta(c).copyWith(color: c.textMuted),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    for (var i = 0; i < (isMobile ? 2 : 4); i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Container(
                          height: 76,
                          decoration: BoxDecoration(
                            color: c.bgSurface2,
                            borderRadius:
                                BorderRadius.circular(AppSpacing.radiusCard),
                            border: Border.all(color: c.borderSubtle, width: 1),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Container(
                  height: 240,
                  decoration: BoxDecoration(
                    color: c.bgSurface2,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    border: Border.all(color: c.borderSubtle, width: 1),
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
