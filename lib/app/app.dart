import 'dart:async';
import 'dart:io';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../data/db/database_provider.dart';
import '../data/sync/sync_providers.dart';
import '../features/habits/presentation/habits_providers.dart';
import '../features/tasks/presentation/tasks_providers.dart';
import '../platform/android/android_widget_service.dart';
import '../platform/notifications/notification_service.dart';
import '../platform/platform_info.dart';
import '../platform/updates/update_providers.dart';
import '../platform/windows/windows_desktop_service.dart';
import 'router.dart';
import 'shell/app_shell.dart';
import 'state/ui_prefs_provider.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'theme/app_typography.dart';
import 'theme/theme_provider.dart';

/// Root widget configured with adaptive Dark/Light theme, GoRouter,
/// WebDAV sync lifecycle triggers, Windows desktop integration, and notifications.
class PersonalOsApp extends ConsumerStatefulWidget {
  const PersonalOsApp({super.key});

  @override
  ConsumerState<PersonalOsApp> createState() => _PersonalOsAppState();
}

class _PersonalOsAppState extends ConsumerState<PersonalOsApp>
    with WidgetsBindingObserver {
  StreamSubscription<Uri?>? _widgetClickSub;
  Timer? _passedEventSweepTimer;
  bool _passedEventSweepInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_initServices);
  }

  void _runPassedEventSweep() {
    if (!mounted || _passedEventSweepInFlight) return;
    _passedEventSweepInFlight = true;
    unawaited(
      ref
          .read(taskRepositoryProvider)
          .processPassedEvents()
          .catchError((_) => 0)
          .whenComplete(() {
            _passedEventSweepInFlight = false;
          }),
    );
  }

  Future<void> _initServices() async {
    if (!mounted) return;
    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final sync = ref.read(syncCoordinatorProvider);
    final prefs = isTest ? null : ref.read(uiPrefsProvider);
    final initialDav = (prefs != null &&
            prefs.webDavEnabled &&
            prefs.webDavConfig.isValid)
        ? prefs.webDavConfig
        : null;
    try {
      await sync.initialize(
        initialWebDavConfig: initialDav,
        syncWebDavImmediately: false,
      );
    } catch (_) {}
    if (!mounted || isTest) return;

    try {
      if (initialDav != null) {
        unawaited(sync.syncNow());
      }
      if (prefs!.autoUpdateEnabled) {
        Future<void>.delayed(const Duration(seconds: 3), () {
          if (!mounted) return;
          unawaited(
            ref
                .read(updateControllerProvider.notifier)
                .checkForUpdates(silent: true),
          );
        });
      }
    } catch (_) {}

    _runPassedEventSweep();
    _passedEventSweepTimer?.cancel();
    _passedEventSweepTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _runPassedEventSweep();
    });
    unawaited(
      ref
          .read(habitRepositoryProvider)
          .archiveExpiredMedications()
          .catchError((_) => 0),
    );
    unawaited(
      ref
          .read(trashServiceProvider)
          .purgeExpiredTrash()
          .catchError((_) => 0),
    );
    unawaited(
      ref
          .read(localBackupServiceProvider)
          .runDailyBackupIfNeeded()
          .catchError((_) => false),
    );

    if (PlatformInfo.isWindows) {
      try {
        final db = ref.read(databaseProvider);
        final settings = await (db.select(db.appSettings)
              ..where((s) => s.id.equals('singleton')))
            .getSingleOrNull();
        final win = WindowsDesktopService.instance;
        win.onQuickCaptureTriggered = () {
          ref.read(appShellActionsProvider).openQuickCapture?.call();
        };
        win.onSyncRequested = () => sync.syncNow();
        win.onFlushSyncRequested = () => sync.flushPendingSync();
        await win.initialize(
          initialMinimizeToTray: settings?.minimizeToTray ?? true,
          initialHotkeyId: settings?.globalHotkey ?? 'ctrl+alt+space',
        );
      } catch (_) {}
    }

    if (PlatformInfo.isAndroid) {
      try {
        final initialUri = await HomeWidget.initiallyLaunchedFromHomeWidget();
        _handleWidgetLaunchUri(initialUri);
        _widgetClickSub =
            HomeWidget.widgetClicked.listen(_handleWidgetLaunchUri);
      } catch (_) {}
      unawaited(
        NotificationService.instance
            .requestPermissionIfNeeded()
            .then((_) {
              if (!mounted) return;
              NotificationService.instance
                  .scheduleReschedule(ref.read(databaseProvider));
            })
            .catchError((_) {}),
      );
    }
  }

  void _handleWidgetLaunchUri(Uri? uri) {
    if (!mounted || uri == null) return;
    if (uri.host == 'quick_add') {
      void tryOpen() {
        if (!mounted) return;
        final open = ref.read(appShellActionsProvider).openQuickCapture;
        if (open != null) {
          open();
        } else {
          Future<void>.delayed(const Duration(milliseconds: 250), () {
            if (!mounted) return;
            ref.read(appShellActionsProvider).openQuickCapture?.call();
          });
        }
      }

      WidgetsBinding.instance.addPostFrameCallback((_) => tryOpen());
    } else if (uri.host == 'open_habits' || uri.host == 'open_tasks') {
      final targetBranch = uri.host == 'open_habits' ? 2 : 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(appShellActionsProvider).selectBranch?.call(targetBranch);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      try {
        unawaited(ref.read(syncCoordinatorProvider).flushPendingSync());
      } catch (_) {}
      return;
    }
    if (state == AppLifecycleState.resumed) {
      try {
        ref.read(selectedWeekStartProvider.notifier).refreshForToday();
        ref.read(syncCoordinatorProvider).handleAppResumed();
        _runPassedEventSweep();
        unawaited(
          ref
              .read(habitRepositoryProvider)
              .archiveExpiredMedications()
              .catchError((_) => 0),
        );
        unawaited(
          ref
              .read(trashServiceProvider)
              .purgeExpiredTrash()
              .catchError((_) => 0),
        );
        unawaited(
          ref
              .read(localBackupServiceProvider)
              .runDailyBackupIfNeeded()
              .catchError((_) => false),
        );
        NotificationService.instance
            .scheduleReschedule(ref.read(databaseProvider));
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _passedEventSweepTimer?.cancel();
    _widgetClickSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(syncedAccentBridgeProvider);
    ref.watch(notificationCoordinatorProvider);
    ref.watch(androidWidgetSyncProvider);
    final accent = ref.watch(accentPresetProvider);
    final themePreset = ref.watch(uiPrefsProvider.select((s) => s.themePreset));
    final fontFamilyToken =
        ref.watch(uiPrefsProvider.select((s) => s.fontFamily));
    final fontSizeScale =
        ref.watch(uiPrefsProvider.select((s) => s.fontSizeScale));
    final uiScale = ref.watch(uiPrefsProvider.select((s) => s.uiScale));
    final resolvedFontFamily = AppTypography.resolveFontFamily(fontFamilyToken);
    final themeColors = AppColors.fromAccent(accent, theme: themePreset);
    final isLight = themePreset.brightness == Brightness.light;
    final brightness = themePreset.brightness;
    final router = ref.watch(appRouterProvider);

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: brightness,
      systemNavigationBarColor: themeColors.bgSurface1,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarDividerColor: themeColors.borderSubtle,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MaterialApp.router(
        title: 'Organizer',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ru', 'RU'),
        supportedLocales: const <Locale>[
          Locale('ru', 'RU'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          final scaledSize = uiScale == 1.0 ? mq.size : mq.size / uiScale;
          Widget content = MediaQuery(
            data: mq.copyWith(
              alwaysUse24HourFormat: true,
              size: scaledSize,
              padding: uiScale == 1.0 ? mq.padding : mq.padding / uiScale,
              viewInsets:
                  uiScale == 1.0 ? mq.viewInsets : mq.viewInsets / uiScale,
              viewPadding:
                  uiScale == 1.0 ? mq.viewPadding : mq.viewPadding / uiScale,
              systemGestureInsets: uiScale == 1.0
                  ? mq.systemGestureInsets
                  : mq.systemGestureInsets / uiScale,
              textScaler: TextScaler.linear(
                mq.textScaler.scale(1.0) * fontSizeScale,
              ),
            ),
            child: child ?? const SizedBox.shrink(),
          );
          if (uiScale != 1.0) {
            content = SizedBox(
              width: mq.size.width,
              height: mq.size.height,
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: scaledSize.width,
                maxWidth: scaledSize.width,
                minHeight: scaledSize.height,
                maxHeight: scaledSize.height,
                child: Transform.scale(
                  scale: uiScale,
                  alignment: Alignment.topLeft,
                  child: content,
                ),
              ),
            );
          }
          return content;
        },
        scrollBehavior: const _AppScrollBehavior(),
        theme: buildAppTheme(
          accent: accent,
          theme: themePreset,
          fontFamily: resolvedFontFamily,
        ),
        routerConfig: router,
      ),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };
}
