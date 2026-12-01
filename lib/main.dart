import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/state/ui_prefs_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  final isLight = initialPrefs.isLightTheme;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor:
          isLight ? const Color(0xFFF6F7FA) : const Color(0xFF111114),
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarDividerColor:
          isLight ? const Color(0xFFE2E5EE) : const Color(0xFF24242B),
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
