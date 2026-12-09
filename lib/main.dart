import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/scaled_binding.dart';
import 'app/state/ui_prefs_provider.dart';
import 'app/theme/app_colors.dart';

Future<void> main() async {
  ScaledWidgetsFlutterBinding.ensureInitialized();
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
  ScaledWidgetsFlutterBinding.setScale(initialPrefs.uiScale);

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
