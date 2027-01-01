import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/state/ui_prefs_provider.dart';
import 'app/theme/app_colors.dart';
import 'platform/windows/windows_autostart_service.dart';
import 'platform/windows/windows_desktop_service.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  WindowsDesktopService.instance.startMinimized =
      WindowsAutostartService.hasStartMinimizedArg(args);
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    return true;
  };

  UiPrefsState initialPrefs = const UiPrefsState();
  try {
    initialPrefs = await UiPrefsStorage.load();
  } catch (_) {}

  final initialColors = AppColors.fromAccent(
    AccentPreset.monochrome,
    theme: initialPrefs.themePreset,
  );
  final isLight = initialPrefs.isLightTheme;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: initialColors.bgSurface1,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarDividerColor: initialColors.borderSubtle,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        initialUiPrefsProvider.overrideWithValue(initialPrefs),
      ],
      child: const PersonalOsApp(),
    ),
  );
}
