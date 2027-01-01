import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform_info.dart';

/// Canonical CLI flag passed by Windows autostart to launch hidden in tray.
/// Must match `kStartMinimizedFlag` in `windows/runner/app_identity.h`.
const String kWindowsStartMinimizedFlag = '--minimized';

/// Manages Windows login autostart (`HKCU\Software\Microsoft\Windows\CurrentVersion\Run`).
class WindowsAutostartService {
  final MethodChannel _channel;
  final bool? _isSupportedOverride;

  WindowsAutostartService({
    MethodChannel? channel,
    this._isSupportedOverride,
  }) : _channel = channel ?? const MethodChannel('organizer/windows_autostart');

  bool get _isSupported {
    final override = _isSupportedOverride;
    if (override != null) return override;
    return PlatformInfo.isWindows &&
        !Platform.environment.containsKey('FLUTTER_TEST') &&
        !WidgetsBinding.instance.runtimeType.toString().contains('Test');
  }

  /// Returns true when process arguments include [kWindowsStartMinimizedFlag].
  static bool hasStartMinimizedArg(List<String> args) {
    return args.contains(kWindowsStartMinimizedFlag);
  }

  /// Reads whether Organizer is currently registered in the user's Run key.
  Future<bool> isEnabled() async {
    if (!_isSupported) return false;
    final enabled = await _channel.invokeMethod<bool>('isEnabled');
    return enabled ?? false;
  }

  /// Enables or disables login autostart (launching minimized to system tray).
  Future<bool> setEnabled(bool enabled) async {
    if (!_isSupported) return false;
    final result = await _channel.invokeMethod<bool>(
      'setEnabled',
      <String, Object>{'enabled': enabled},
    );
    return result ?? enabled;
  }
}

/// Injectable provider for [WindowsAutostartService].
final windowsAutostartServiceProvider = Provider<WindowsAutostartService>(
  (ref) => WindowsAutostartService(),
);
