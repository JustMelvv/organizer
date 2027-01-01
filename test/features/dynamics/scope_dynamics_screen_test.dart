import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/core/widgets/widgets.dart';
import 'package:personal_os/features/dynamics/dynamics_models.dart';
import 'package:personal_os/features/dynamics/dynamics_providers.dart';
import 'package:personal_os/features/dynamics/presentation/scope_dynamics_screen.dart';

const _scopeKey = DynamicsScopeKey.project('p-1');

ScopeDynamicsData _sampleData({
  required List<DynamicsBreakdownRow> sectionRows,
  int? progressPercent = 64,
  String? coverageNote,
  bool changesIsLowerBound = false,
}) {
  final today = LocalDate(2026, 5, 10);
  final buckets = <DynamicsTrendBucket>[
    for (var i = 6; i >= 0; i--)
      DynamicsTrendBucket(
        start: today.addDays(-i),
        end: today.addDays(-i),
        label: today.addDays(-i).formatShortRussian(),
        createdCount: i % 3 + 1,
        completedCount: i % 2 + 1,
        progressPercent: 40 + (6 - i) * 4,
      ),
  ];

  return ScopeDynamicsData(
    scopeKey: _scopeKey,
    scopeTitle: 'Тестовый проект',
    isMultiwork: false,
    period: DynamicsPeriod.days7,
    periodStart: today.addDays(-6),
    periodEnd: today,
    kpis: DynamicsKpis(
      progressPercent: progressPercent,
      completedCount: 16,
      activeCount: 9,
      changesCount: 12,
      changesIsLowerBound: changesIsLowerBound,
      coverageNote: coverageNote,
    ),
    trendBuckets: buckets,
    sectionBreakdown: sectionRows,
    statusBreakdown: const <DynamicsBreakdownRow>[
      DynamicsBreakdownRow(id: 'todo', label: 'К выполнению', doneCount: 0, activeCount: 5),
      DynamicsBreakdownRow(id: 'in_progress', label: 'В работе', doneCount: 0, activeCount: 4),
      DynamicsBreakdownRow(id: 'done', label: 'Выполнено', doneCount: 16, activeCount: 0),
    ],
    memberStats: const <DynamicsMemberStat>[],
    personalRhythm: const DynamicsPersonalRhythm(
      avgPerWeek: 4.5,
      perDay: 0.64,
      mostActiveWeekday: 2,
      mostActiveWeekdayLabel: 'Вторник',
      coveredDays: 7,
      hasReliableCoverage: true,
    ),
    actors: const <DynamicsActorOption>[],
    activityGroups: const <ActivityFeedDayGroup>[],
    activityTotalCount: 0,
    hasAnyTasksInScope: true,
  );
}

Widget _buildTestApp(
  ScopeDynamicsData data, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return ProviderScope(
    overrides: [
      scopeDynamicsProvider(_scopeKey).overrideWith((ref) => AsyncValue.data(data)),
    ],
    child: MaterialApp(
      theme: buildAppTheme(accent: AccentPreset.monochrome),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: ScopeDynamicsScreen(
            scopeKey: _scopeKey,
            scopeName: data.scopeTitle,
            onBack: () {},
          ),
        ),
      ),
    ),
  );
}

void _expectEqualHeights(WidgetTester tester, Finder finder, {required String reason}) {
  final elements = finder.evaluate().toList();
  expect(elements.length, greaterThanOrEqualTo(2), reason: '$reason: expected >= 2 widgets');
  final heights = elements.map((e) => tester.getSize(find.byWidget(e.widget)).height).toList();
  final first = heights.first;
  for (var i = 1; i < heights.length; i++) {
    expect(
      heights[i],
      closeTo(first, 0.01),
      reason: '$reason: all heights should match ($heights)',
    );
  }
}

void main() {
  final fewSections = <DynamicsBreakdownRow>[
    const DynamicsBreakdownRow(id: 's1', label: 'Бэклог', doneCount: 1, activeCount: 3),
  ];

  final manySections = <DynamicsBreakdownRow>[
    for (var i = 1; i <= 8; i++)
      DynamicsBreakdownRow(
        id: 's$i',
        label: 'Секция $i',
        doneCount: i,
        activeCount: 2,
      ),
  ];

  testWidgets('desktop wide layout gives equal height to all KPI cards and both chart cards (few rows)', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildTestApp(_sampleData(sectionRows: fewSections)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final kpiFinder = find.byType(AppMetricCard);
    expect(kpiFinder, findsNWidgets(4));
    _expectEqualHeights(tester, kpiFinder, reason: 'desktop 4-col KPI cards');

    final trendSize = tester.getSize(find.byType(ScopeTrendChart));
    final breakdownSize = tester.getSize(find.byType(ScopeBreakdownChart));
    expect(
      breakdownSize.height,
      closeTo(trendSize.height, 0.01),
      reason: 'desktop chart cards should match height (trend=${trendSize.height}, breakdown=${breakdownSize.height})',
    );
  });

  testWidgets('desktop wide layout keeps chart cards equal height when breakdown expands and when trend table opens', (tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildTestApp(_sampleData(sectionRows: manySections)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Breakdown with 6 visible rows is naturally taller than trend chart.
    final trendSize1 = tester.getSize(find.byType(ScopeTrendChart));
    final breakdownSize1 = tester.getSize(find.byType(ScopeBreakdownChart));
    expect(breakdownSize1.height, closeTo(trendSize1.height, 0.01));

    // Expand all breakdown rows ("Показать все (8)").
    await tester.tap(find.text('Показать все (8)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final trendSize2 = tester.getSize(find.byType(ScopeTrendChart));
    final breakdownSize2 = tester.getSize(find.byType(ScopeBreakdownChart));
    expect(breakdownSize2.height, closeTo(trendSize2.height, 0.01));

    // Expand trend data table ("Показать данные") so trend becomes taller.
    await tester.tap(find.text('Показать данные'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final trendSize3 = tester.getSize(find.byType(ScopeTrendChart));
    final breakdownSize3 = tester.getSize(find.byType(ScopeBreakdownChart));
    expect(breakdownSize3.height, closeTo(trendSize3.height, 0.01));
  });

  testWidgets('mobile 2x2 layout gives equal height to all 4 KPI cards across both rows without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _buildTestApp(
        _sampleData(
          sectionRows: fewSections,
          progressPercent: 64,
          coverageNote: null,
          changesIsLowerBound: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final kpiFinder = find.byType(AppMetricCard);
    expect(kpiFinder, findsNWidgets(4));
    _expectEqualHeights(tester, kpiFinder, reason: 'mobile 2x2 KPI cards');
  });

  testWidgets('large textScaler 2x2 layout keeps all 4 KPI cards equal height without overflow', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _buildTestApp(
        _sampleData(
          sectionRows: fewSections,
          progressPercent: null,
          coverageNote: 'С 1 мая',
          changesIsLowerBound: true,
        ),
        textScaler: const TextScaler.linear(1.8),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final kpiFinder = find.byType(AppMetricCard);
    expect(kpiFinder, findsNWidgets(4));
    _expectEqualHeights(tester, kpiFinder, reason: 'scaled 2x2 KPI cards');
  });

  testWidgets('ultra-narrow 320px viewport renders equal-height KPI cards without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildTestApp(_sampleData(sectionRows: manySections)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final kpiFinder = find.byType(AppMetricCard);
    expect(kpiFinder, findsNWidgets(4));
    _expectEqualHeights(tester, kpiFinder, reason: 'ultra-narrow 320px KPI cards');
  });
}
