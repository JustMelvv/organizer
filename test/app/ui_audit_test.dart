import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/state/ui_prefs_provider.dart';
import 'package:personal_os/app/theme/app_colors.dart';
import 'package:personal_os/app/theme/app_spacing.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/core/widgets/widgets.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/features/goals/presentation/widgets/goal_editor_dialog.dart';
import 'package:personal_os/features/habits/presentation/widgets/habit_editor_sheet.dart';
import 'package:personal_os/features/tasks/presentation/widgets/project_area_dialogs.dart';
import 'package:personal_os/platform/updates/app_update_service.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('AppColors meet WCAG AA 4.5:1 contrast across all presets in light & dark modes', () {
    for (final brightness in Brightness.values) {
      for (final preset in AccentPreset.values) {
        final c = AppColors.fromAccent(preset, brightness: brightness);
        for (final surface in <Color>[
          c.bgCanvas,
          c.bgSurface1,
          c.bgSurface2,
          c.bgSurface3,
        ]) {
          expect(
            _contrastRatio(c.textPrimary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textPrimary vs $surface',
          );
          expect(
            _contrastRatio(c.textSecondary, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textSecondary vs $surface',
          );
          expect(
            _contrastRatio(c.textMuted, surface),
            greaterThanOrEqualTo(4.5),
            reason: '$preset $brightness textMuted vs $surface',
          );
        }
        expect(
          _contrastRatio(c.accentForeground, c.accentPrimary),
          greaterThanOrEqualTo(4.5),
          reason: '$preset $brightness accentForeground vs accentPrimary',
        );
        if (brightness == Brightness.light) {
          expect(
            _contrastRatio(c.accentPrimary, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
            reason: '$preset light accentPrimary vs bgCanvas',
          );
          expect(
            _contrastRatio(c.semanticSuccess, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(c.semanticWarning, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrastRatio(c.semanticDanger, c.bgCanvas),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    }
  });

  testWidgets('AppSpacing.anim respects disableAnimations (reduced motion)', (tester) async {
    late Duration normalDuration;
    late Duration reducedDuration;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: false),
        child: Builder(
          builder: (ctx) {
            normalDuration = AppSpacing.anim(ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(normalDuration, AppSpacing.animFast);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (ctx) {
            reducedDuration = AppSpacing.anim(ctx);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(reducedDuration, Duration.zero);
  });

  testWidgets('AppInput shows inline error and clear button clears text', (tester) async {
    final controller = TextEditingController(text: 'запрос');
    addTearDown(controller.dispose);
    String latest = controller.text;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: AppInput(
            controller: controller,
            showClearButton: true,
            errorText: 'Введите название',
            onChanged: (v) => latest = v,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Введите название'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(latest, isEmpty);
  });

  testWidgets('Dialogs show inline validation error on empty submit', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: <Widget>[
                  AppButton(
                    label: 'OpenArea',
                    onPressed: () => showCreateAreaDialog(
                      ctx,
                      onSubmit: (_, _) async {},
                    ),
                  ),
                  AppButton(
                    label: 'OpenHabit',
                    onPressed: () => showHabitEditorDialog(ctx),
                  ),
                  AppButton(
                    label: 'OpenGoal',
                    onPressed: () => showGoalEditorDialog(ctx),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('OpenArea'));
    await tester.pump();
    await tester.tap(find.text('Создать сферу'));
    await tester.pump();
    expect(find.text('Введите название'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pump();

    await tester.tap(find.text('OpenHabit'));
    await tester.pump();
    await tester.tap(find.text('Создать'));
    await tester.pump();
    expect(find.text('Введите название привычки'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pump();

    await tester.tap(find.text('OpenGoal'));
    await tester.pump();
    await tester.tap(find.text('Создать'));
    await tester.pump();
    expect(find.text('Введите название цели'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() => db.close());
  });

  test('Auto-update repo JustMelvv/organizer is hardcoded across defaults', () {
    expect(AppUpdateService.defaultGitHubRepo, 'JustMelvv/organizer');
    expect(const UiPrefsState().githubUpdateRepo, 'JustMelvv/organizer');
    expect(
      UiPrefsState.fromJson(<String, Object?>{'githubUpdateRepo': ''})
          .githubUpdateRepo,
      'JustMelvv/organizer',
    );
  });
}
