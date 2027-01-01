import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:personal_os/app/theme/app_theme.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/db/database_provider.dart';
import 'package:personal_os/data/sync/sync_providers.dart';
import 'package:personal_os/features/settings/settings_screen.dart';
import 'package:personal_os/platform/windows/windows_autostart_service.dart';

class _FakeAutostartService extends WindowsAutostartService {
  bool enabled;
  final List<bool> setCalls = <bool>[];
  Object? throwOnSet;

  _FakeAutostartService({required this.enabled})
      : super(isSupportedOverride: true);

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<bool> setEnabled(bool value) async {
    setCalls.add(value);
    if (throwOnSet != null) throw throwOnSet!;
    enabled = value;
    return enabled;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WindowsAutostartService', () {
    test('hasStartMinimizedArg matches canonical flag only as standalone arg',
        () {
      expect(
        WindowsAutostartService.hasStartMinimizedArg(const <String>[]),
        isFalse,
      );
      expect(
        WindowsAutostartService.hasStartMinimizedArg(
          const <String>['--sync-taskbar-pin'],
        ),
        isFalse,
      );
      expect(
        WindowsAutostartService.hasStartMinimizedArg(
          const <String>['--minimized-foo'],
        ),
        isFalse,
      );
      expect(
        WindowsAutostartService.hasStartMinimizedArg(
          const <String>[kWindowsStartMinimizedFlag],
        ),
        isTrue,
      );
      expect(
        WindowsAutostartService.hasStartMinimizedArg(
          const <String>['--other', '--minimized'],
        ),
        isTrue,
      );
    });

    test('isEnabled and setEnabled invoke organizer/windows_autostart channel',
        () async {
      const channel = MethodChannel('organizer/windows_autostart_test');
      final calls = <MethodCall>[];
      var state = false;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'isEnabled') return state;
        if (call.method == 'setEnabled') {
          final args = call.arguments as Map<Object?, Object?>;
          state = args['enabled'] as bool;
          return state;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = WindowsAutostartService(
        channel: channel,
        isSupportedOverride: true,
      );

      expect(await service.isEnabled(), isFalse);
      expect(await service.setEnabled(true), isTrue);
      expect(await service.isEnabled(), isTrue);
      expect(await service.setEnabled(false), isFalse);
      expect(await service.isEnabled(), isFalse);

      expect(calls.map((c) => c.method).toList(), <String>[
        'isEnabled',
        'setEnabled',
        'isEnabled',
        'setEnabled',
        'isEnabled',
      ]);
      expect((calls[1].arguments as Map<Object?, Object?>)['enabled'], isTrue);
      expect((calls[3].arguments as Map<Object?, Object?>)['enabled'], isFalse);
    });

    test('no-ops safely when unsupported', () async {
      final service = WindowsAutostartService(isSupportedOverride: false);
      expect(await service.isEnabled(), isFalse);
      expect(await service.setEnabled(true), isFalse);
    });
  });

  group('SettingsScreen Windows autostart toggle', () {
    testWidgets('reflects initial state and toggles on/off via service',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final db = AppDatabase(NativeDatabase.memory());
      final fake = _FakeAutostartService(enabled: false);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appSettingsProvider.overrideWith(
            (ref) => Stream<AppSettingsRecord?>.value(null),
          ),
          windowsAutostartServiceProvider.overrideWithValue(fake),
        ],
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        final toggle = find.byKey(
          const ValueKey<String>('settings_windows_autostart_switch'),
        );
        await tester.ensureVisible(toggle);
        await tester.pump();

        expect(find.text('Автозапуск с Windows'), findsOneWidget);
        expect(
          find.text('Запускать свёрнутым в трей при входе в систему.'),
          findsOneWidget,
        );
        expect(tester.widget<Switch>(toggle).value, isFalse);

        await tester.tap(toggle);
        await tester.pump();
        await tester.pump();
        expect(fake.setCalls, <bool>[true]);
        expect(tester.widget<Switch>(toggle).value, isTrue);

        await tester.tap(toggle);
        await tester.pump();
        await tester.pump();
        expect(fake.setCalls, <bool>[true, false]);
        expect(tester.widget<Switch>(toggle).value, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        container.dispose();
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('reflects pre-enabled state and keeps value on error',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final db = AppDatabase(NativeDatabase.memory());
      final fake = _FakeAutostartService(enabled: true)
        ..throwOnSet = PlatformException(
          code: 'windows_autostart',
          message: 'Access denied',
        );
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appSettingsProvider.overrideWith(
            (ref) => Stream<AppSettingsRecord?>.value(null),
          ),
          windowsAutostartServiceProvider.overrideWithValue(fake),
        ],
      );

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        final toggle = find.byKey(
          const ValueKey<String>('settings_windows_autostart_switch'),
        );
        await tester.ensureVisible(toggle);
        await tester.pump();

        expect(tester.widget<Switch>(toggle).value, isTrue);

        await tester.tap(toggle);
        await tester.pump();
        await tester.pump();

        expect(fake.setCalls, <bool>[false]);
        expect(tester.widget<Switch>(toggle).value, isTrue);
        expect(find.textContaining('Не удалось изменить автозапуск'),
            findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        container.dispose();
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('hides toggle on Android', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final db = AppDatabase(NativeDatabase.memory());
      final fake = _FakeAutostartService(enabled: true);
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          appSettingsProvider.overrideWith(
            (ref) => Stream<AppSettingsRecord?>.value(null),
          ),
          windowsAutostartServiceProvider.overrideWithValue(fake),
        ],
      );

      try {
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const Scaffold(body: SettingsScreen()),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.text('Автозапуск с Windows'), findsNothing);
        expect(
          find.byKey(
            const ValueKey<String>('settings_windows_autostart_switch'),
          ),
          findsNothing,
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
        container.dispose();
        await tester.runAsync(() => db.close());
      }
    });
  });
}
