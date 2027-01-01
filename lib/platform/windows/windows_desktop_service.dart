// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import '../platform_info.dart';

/// Preset global hotkeys supported on Windows desktop.
enum GlobalHotkeyPreset {
  ctrlAltSpace('ctrl+alt+space', 'Ctrl+Alt+Space'),
  ctrlAltN('ctrl+alt+n', 'Ctrl+Alt+N'),
  ctrlShiftSpace('ctrl+shift+space', 'Ctrl+Shift+Space'),
  altSpace('alt+space', 'Alt+Space');

  final String id;
  final String label;

  const GlobalHotkeyPreset(this.id, this.label);

  static GlobalHotkeyPreset fromId(String? raw) {
    for (final p in values) {
      if (p.id == raw) return p;
    }
    return GlobalHotkeyPreset.ctrlAltSpace;
  }

  HotKey toHotKey() {
    return switch (this) {
      GlobalHotkeyPreset.ctrlAltSpace => HotKey(
          key: PhysicalKeyboardKey.space,
          modifiers: <HotKeyModifier>[
            HotKeyModifier.control,
            HotKeyModifier.alt,
          ],
          scope: HotKeyScope.system,
        ),
      GlobalHotkeyPreset.ctrlAltN => HotKey(
          key: PhysicalKeyboardKey.keyN,
          modifiers: <HotKeyModifier>[
            HotKeyModifier.control,
            HotKeyModifier.alt,
          ],
          scope: HotKeyScope.system,
        ),
      GlobalHotkeyPreset.ctrlShiftSpace => HotKey(
          key: PhysicalKeyboardKey.space,
          modifiers: <HotKeyModifier>[
            HotKeyModifier.control,
            HotKeyModifier.shift,
          ],
          scope: HotKeyScope.system,
        ),
      GlobalHotkeyPreset.altSpace => HotKey(
          key: PhysicalKeyboardKey.space,
          modifiers: <HotKeyModifier>[HotKeyModifier.alt],
          scope: HotKeyScope.system,
        ),
    };
  }
}

/// Manages Windows window lifecycle, system tray, global quick-capture hotkey,
/// and native toast setup (PLAN.md §8.1).
class WindowsDesktopService with WindowListener, TrayListener {
  WindowsDesktopService._();

  static final WindowsDesktopService instance = WindowsDesktopService._();

  bool _initialized = false;
  bool minimizeToTray = true;
  bool startMinimized = false;
  HotKey? _registeredHotKey;
  VoidCallback? onQuickCaptureTriggered;
  Future<void> Function()? onSyncRequested;
  Future<void> Function()? onFlushSyncRequested;

  static bool get isSupportedRuntime =>
      PlatformInfo.isWindows &&
      !Platform.environment.containsKey('FLUTTER_TEST') &&
      !WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Future<void> initialize({
    required bool initialMinimizeToTray,
    required String initialHotkeyId,
    bool? startMinimized,
  }) async {
    if (!isSupportedRuntime || _initialized) return;
    _initialized = true;
    minimizeToTray = initialMinimizeToTray;
    final effectiveStartMinimized = startMinimized ?? this.startMinimized;
    this.startMinimized = effectiveStartMinimized;

    try {
      await windowManager.ensureInitialized();
      windowManager.addListener(this);
      await windowManager.setPreventClose(true);
      await windowManager.waitUntilReadyToShow(
        const WindowOptions(
          minimumSize: Size(900, 620),
          backgroundColor: Color(0xFF000000),
          title: 'Organizer',
          titleBarStyle: TitleBarStyle.hidden,
          windowButtonVisibility: false,
        ),
        () async {
          if (!effectiveStartMinimized) {
            await windowManager.show();
            await windowManager.setSkipTaskbar(false);
            await windowManager.focus();
          }
        },
      );
    } catch (_) {
      // Ignore if window manager cannot bind in headless environment.
    }

    try {
      trayManager.addListener(this);
      await trayManager.setIcon('assets/icons/tray_icon.png');
      await trayManager.setToolTip('Organizer');
      await trayManager.setContextMenu(
        Menu(
          items: <MenuItem>[
            MenuItem(key: 'open', label: 'Открыть'),
            MenuItem(key: 'quick_add', label: 'Быстрая задача'),
            MenuItem(key: 'sync', label: 'Синхронизировать сейчас'),
            MenuItem.separator(),
            MenuItem(key: 'exit', label: 'Выход'),
          ],
        ),
      );
    } catch (e) {
      debugPrint('Tray initialization failed: $e');
    }

    try {
      await hotKeyManager.unregisterAll();
      await updateHotkey(initialHotkeyId);
    } catch (_) {}
  }

  Future<void> updateHotkey(String hotkeyId) async {
    if (!isSupportedRuntime) return;
    try {
      if (_registeredHotKey != null) {
        await hotKeyManager.unregister(_registeredHotKey!);
        _registeredHotKey = null;
      }
      final hotKey = GlobalHotkeyPreset.fromId(hotkeyId).toHotKey();
      await hotKeyManager.register(
        hotKey,
        keyDownHandler: (_) => _triggerQuickCaptureFromBackground(),
      );
      _registeredHotKey = hotKey;
    } catch (_) {}
  }

  Future<void> showMainWindow() async {
    if (!isSupportedRuntime) return;
    try {
      await windowManager.setSkipTaskbar(false);
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  Future<void> _triggerQuickCaptureFromBackground() async {
    await showMainWindow();
    onQuickCaptureTriggered?.call();
  }

  Future<void> _exitApp() async {
    try {
      await onFlushSyncRequested?.call().timeout(
            const Duration(seconds: 4),
            onTimeout: () {},
          );
    } catch (_) {}
    await dispose();
    exit(0);
  }

  Future<void> dispose() async {
    if (!_initialized) return;
    _initialized = false;
    try {
      windowManager.removeListener(this);
      trayManager.removeListener(this);
      if (_registeredHotKey != null) {
        await hotKeyManager.unregister(_registeredHotKey!);
      }
      await trayManager.destroy();
    } catch (_) {}
  }

  @override
  void onWindowClose() async {
    if (!isSupportedRuntime) return;
    if (minimizeToTray) {
      await windowManager.hide();
      try {
        await onFlushSyncRequested?.call().timeout(
              const Duration(seconds: 4),
              onTimeout: () {},
            );
      } catch (_) {}
    } else {
      try {
        await onFlushSyncRequested?.call().timeout(
              const Duration(seconds: 4),
              onTimeout: () {},
            );
      } catch (_) {}
      await windowManager.setPreventClose(false);
      await windowManager.close();
    }
  }

  @override
  void onTrayIconMouseDown() {
    showMainWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'open':
        showMainWindow();
      case 'quick_add':
        _triggerQuickCaptureFromBackground();
      case 'sync':
        onSyncRequested?.call();
      case 'exit':
        _exitApp();
    }
  }
}
