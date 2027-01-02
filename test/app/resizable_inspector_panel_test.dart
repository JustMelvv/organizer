import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/app.dart';
import 'package:personal_os/app/shell/resizable_inspector_panel.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_spacing.dart';
import 'package:personal_os/core/date/local_date.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/tasks/data/task_repository.dart';
import 'package:personal_os/features/tasks/presentation/widgets/task_detail_panel.dart';

Widget _buildHarness({
  required double availableWidth,
  double initialWidth = UiPrefsState.defaultInspectorPanelWidth,
  ProviderContainer? container,
}) {
  final content = MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColors.fromAccent(AccentPreset.monochrome),
      ],
    ),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: availableWidth,
          height: 600,
          child: Row(
            children: <Widget>[
              const Expanded(
                child: ColoredBox(
                  color: Color(0xFF000000),
                  child: SizedBox.expand(),
                ),
              ),
              ResizableInspectorPanel(
                availableWidth: availableWidth,
                child: const ColoredBox(
                  color: Color(0xFF111111),
                  child: SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  if (container != null) {
    return UncontrolledProviderScope(container: container, child: content);
  }
  return ProviderScope(
    overrides: [
      initialUiPrefsProvider.overrideWithValue(
        UiPrefsState(inspectorPanelWidth: initialWidth),
      ),
    ],
    child: content,
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('UiPrefsState.inspectorPanelWidth', () {
    test('defaults to detailPanelWidth and round-trips through JSON', () {
      const defaults = UiPrefsState();
      expect(defaults.inspectorPanelWidth, AppSpacing.detailPanelWidth);
      expect(defaults.toJson()['inspectorPanelWidth'], 380.0);

      final custom = defaults.copyWith(inspectorPanelWidth: 512.0);
      final restored = UiPrefsState.fromJson(custom.toJson());
      expect(restored.inspectorPanelWidth, 512.0);
    });

    test('fromJson is backwards-compatible and clamps out-of-range values', () {
      expect(UiPrefsState.fromJson(const {}).inspectorPanelWidth, 380.0);
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': null})
            .inspectorPanelWidth,
        380.0,
      );
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': 'wide'})
            .inspectorPanelWidth,
        380.0,
      );
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': double.nan})
            .inspectorPanelWidth,
        380.0,
      );
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': double.infinity})
            .inspectorPanelWidth,
        380.0,
      );
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': 100})
            .inspectorPanelWidth,
        UiPrefsState.minInspectorPanelWidth,
      );
      expect(
        UiPrefsState.fromJson({'inspectorPanelWidth': 1400})
            .inspectorPanelWidth,
        UiPrefsState.maxInspectorPanelWidth,
      );
    });

    test('notifier clamps, rounds, and ignores non-finite values', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(uiPrefsProvider.notifier);
      notifier.setInspectorPanelWidth(445.6);
      expect(container.read(uiPrefsProvider).inspectorPanelWidth, 446.0);

      notifier.setInspectorPanelWidth(200);
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.minInspectorPanelWidth,
      );

      notifier.setInspectorPanelWidth(999);
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.maxInspectorPanelWidth,
      );

      notifier.setInspectorPanelWidth(double.nan);
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.maxInspectorPanelWidth,
      );
    });
  });

  group('ResizableInspectorPanel.computeEffectiveWidth', () {
    test('clamps to min/max on wide viewports and preserves min content width',
        () {
      expect(
        ResizableInspectorPanel.computeEffectiveWidth(
          preferredWidth: 500,
          availableWidth: 1400,
        ),
        500,
      );
      expect(
        ResizableInspectorPanel.computeEffectiveWidth(
          preferredWidth: 900,
          availableWidth: 1600,
        ),
        UiPrefsState.maxInspectorPanelWidth,
      );
      expect(
        ResizableInspectorPanel.computeEffectiveWidth(
          preferredWidth: 250,
          availableWidth: 1600,
        ),
        UiPrefsState.minInspectorPanelWidth,
      );
      // Dynamic viewport cap: 1100 - 560 = 540
      expect(
        ResizableInspectorPanel.computeEffectiveWidth(
          preferredWidth: 700,
          availableWidth: 1100,
        ),
        540,
      );
      // Narrow desktop viewport where available - minContent < minWidth: 840 - 560 = 280
      expect(
        ResizableInspectorPanel.computeEffectiveWidth(
          preferredWidth: 380,
          availableWidth: 840,
        ),
        280,
      );
    });
  });

  group('ResizableInspectorPanel widget', () {
    testWidgets('uses horizontal resize cursor and drags left/right to resize',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _buildHarness(availableWidth: 1400, container: container),
      );
      await tester.pump();

      final panelFinder = find.byType(ResizableInspectorPanel);
      final handleFinder = find.byKey(ResizableInspectorPanel.handleKey);

      expect(tester.getSize(panelFinder).width, 380.0);

      final mouseRegion = tester.widget<MouseRegion>(
        find.ancestor(of: handleFinder, matching: find.byType(MouseRegion)).first,
      );
      expect(mouseRegion.cursor, SystemMouseCursors.resizeLeftRight);

      // Drag left by 120px -> widens panel to 500px
      await tester.drag(handleFinder, const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panelFinder).width, 500.0);
      expect(container.read(uiPrefsProvider).inspectorPanelWidth, 500.0);

      // Drag right by 90px -> narrows panel to 410px
      await tester.drag(handleFinder, const Offset(90, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panelFinder).width, 410.0);
      expect(container.read(uiPrefsProvider).inspectorPanelWidth, 410.0);
    });

    testWidgets('respects min, max, and viewport-dynamic clamps during drag',
        (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _buildHarness(availableWidth: 1400, container: container),
      );
      await tester.pump();

      final panelFinder = find.byType(ResizableInspectorPanel);
      final handleFinder = find.byKey(ResizableInspectorPanel.handleKey);

      // Drag far left past maxWidth (760)
      await tester.drag(handleFinder, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(panelFinder).width,
        UiPrefsState.maxInspectorPanelWidth,
      );
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.maxInspectorPanelWidth,
      );

      // Drag far right past minWidth (320)
      await tester.drag(handleFinder, const Offset(700, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(panelFinder).width,
        UiPrefsState.minInspectorPanelWidth,
      );
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.minInspectorPanelWidth,
      );

      // Re-layout at narrower width (1060 -> maxByViewport = 500)
      await tester.pumpWidget(
        _buildHarness(availableWidth: 1060, container: container),
      );
      await tester.pumpAndSettle();

      await tester.drag(handleFinder, const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(panelFinder).width, 500.0);
      expect(container.read(uiPrefsProvider).inspectorPanelWidth, 500.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('double-click resets width to default and persists it',
        (tester) async {
      final container = ProviderContainer(
        overrides: [
          initialUiPrefsProvider.overrideWithValue(
            const UiPrefsState(inspectorPanelWidth: 540.0),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _buildHarness(availableWidth: 1400, container: container),
      );
      await tester.pump();

      final panelFinder = find.byType(ResizableInspectorPanel);
      final handleFinder = find.byKey(ResizableInspectorPanel.handleKey);
      expect(tester.getSize(panelFinder).width, 540.0);

      final center = tester.getCenter(handleFinder);
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      await tester.pumpAndSettle();

      expect(
        tester.getSize(panelFinder).width,
        UiPrefsState.defaultInspectorPanelWidth,
      );
      expect(
        container.read(uiPrefsProvider).inspectorPanelWidth,
        UiPrefsState.defaultInspectorPanelWidth,
      );
    });

    testWidgets('narrow 840px layout causes no overflow', (tester) async {
      final container = ProviderContainer(
        overrides: [
          initialUiPrefsProvider.overrideWithValue(
            const UiPrefsState(inspectorPanelWidth: 700.0),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _buildHarness(availableWidth: 840, container: container),
      );
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(ResizableInspectorPanel)).width, 280.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'TodayScreen desktop right TaskDetailPanel is resizable and persists',
        (tester) async {
      late AppDatabase db;
      late SyncCoordinator sync;

      await tester.runAsync(() async {
        db = AppDatabase(NativeDatabase.memory());
        sync = SyncCoordinator(db: db);
        final repo = TaskRepository(db: db, sync: sync);
        await repo.createTask(
          title: 'Проверить ресайз панели',
          scheduledDate: LocalDate.today(),
        );
      });

      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            syncCoordinatorProvider.overrideWithValue(sync),
          ],
          child: const PersonalOsApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.text('Проверить ресайз панели'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(TaskDetailPanel), findsOneWidget);
      final panelFinder = find.byType(ResizableInspectorPanel);
      final handleFinder = find.byKey(ResizableInspectorPanel.handleKey);
      expect(panelFinder, findsOneWidget);
      expect(tester.getSize(panelFinder).width, 380.0);

      // Drag left by 100px -> widens to 480px
      await tester.drag(handleFinder, const Offset(-100, 0));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(panelFinder).width, 480.0);

      // Double-click resets back to 380px
      final center = tester.getCenter(handleFinder);
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(panelFinder).width, 380.0);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => db.close());
    });
  });
}
