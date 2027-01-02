import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/shell/app_shell.dart';
import '../../app/state/ui_prefs_provider.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/widgets/widgets.dart';
import '../../data/sync/local_backup_service.dart';
import '../../data/sync/sync_event.dart';
import '../../data/sync/sync_providers.dart';
import '../../data/sync/sync_status.dart';
import '../../data/sync/webdav_client.dart';
import '../../platform/notifications/notification_service.dart';
import '../../platform/platform_info.dart';
import '../../platform/updates/app_update_service.dart';
import '../../platform/updates/update_providers.dart';
import '../../platform/windows/windows_autostart_service.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../goals/presentation/goals_providers.dart';
import '../habits/presentation/habits_providers.dart';
import '../tasks/domain/task_models.dart';
import '../tasks/presentation/tasks_providers.dart';
import '../tasks/presentation/views/task_view_shared.dart';
import '../tasks/presentation/widgets/project_area_dialogs.dart';

/// Application settings screen ("Настройки"): Syncthing, backups, and preferences.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  Timer? _resetTimer;
  int _resetSecondsLeft = 0;
  bool _resetPending = false;

  final _davUrlCtrl = TextEditingController();
  final _davUserCtrl = TextEditingController();
  final _davPassCtrl = TextEditingController();
  final _githubRepoCtrl = TextEditingController();
  final _customReminderCtrl = TextEditingController();
  final _customFontCtrl = TextEditingController();
  int _customReminderUnitFactor = 1440; // 1 = min, 60 = hour, 1440 = day
  bool _davCredsLoaded = false;
  bool _davServerExpanded = false;
  String _customDavUrl = '';
  bool _validateDav = false;
  final _davUrlFocus = FocusNode();
  final _davUserFocus = FocusNode();
  final _davPassFocus = FocusNode();
  bool _advancedSyncExpanded = false;
  bool _testingDav = false;
  final _syncSectionKey = GlobalKey();
  final _backupSectionKey = GlobalKey();
  final _rulesSectionKey = GlobalKey();
  final _appearanceSectionKey = GlobalKey();
  final _resetSectionKey = GlobalKey();
  final _windowsSectionKey = GlobalKey();
  final _updatesSectionKey = GlobalKey();
  List<LocalBackupEntry> _autoBackups = const <LocalBackupEntry>[];
  bool _loadingAutoBackups = false;
  bool _autostartEnabled = false;
  bool _autostartLoaded = false;
  bool _autostartUpdating = false;

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: AppSpacing.anim(context),
      curve: AppSpacing.animCurve,
      alignment: 0.05,
    );
  }

  @override
  void initState() {
    super.initState();
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Future.microtask(_refreshLocalBackups);
    }
    if (PlatformInfo.isWindows) {
      Future.microtask(_loadAutostartState);
    }
  }

  Future<void> _loadAutostartState() async {
    try {
      final enabled =
          await ref.read(windowsAutostartServiceProvider).isEnabled();
      if (mounted) {
        setState(() {
          _autostartEnabled = enabled;
          _autostartLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _autostartLoaded = true);
      }
    }
  }

  Future<void> _toggleAutostart(bool next) async {
    if (_autostartUpdating) return;
    setState(() => _autostartUpdating = true);
    try {
      final actual = await ref
          .read(windowsAutostartServiceProvider)
          .setEnabled(next);
      if (mounted) {
        setState(() => _autostartEnabled = actual);
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Не удалось изменить автозапуск: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _autostartUpdating = false);
      }
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _davUrlFocus.dispose();
    _davUserFocus.dispose();
    _davPassFocus.dispose();
    _davUrlCtrl.dispose();
    _davUserCtrl.dispose();
    _davPassCtrl.dispose();
    _githubRepoCtrl.dispose();
    _customReminderCtrl.dispose();
    _customFontCtrl.dispose();
    super.dispose();
  }

  void _cancelResetCountdown({bool showNotice = true}) {
    _resetTimer?.cancel();
    _resetTimer = null;
    if (mounted) {
      setState(() {
        _resetPending = false;
        _resetSecondsLeft = 0;
      });
      if (showNotice) {
        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
        _showSnack('Сброс данных отменён');
      }
    }
  }

  Future<void> _startResetFlow() async {
    if (_busy || _resetPending) return;
    final first = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ResetConfirmDialog(
        title: 'Сбросить все данные?',
        message:
            'Будут удалены все задачи, события, проекты, сферы, привычки, цели, обзоры и сохранённые архивные записи. Настройка акцента сохранится.',
        confirmLabel: 'Продолжить',
      ),
    );
    if (first != true || !mounted) return;

    final second = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ResetConfirmDialog(
        title: 'Точно удалить всё безвозвратно?',
        message:
            'После второго подтверждения начнётся 5-секундный таймер, в течение которого сброс ещё можно будет отменить.',
        confirmLabel: 'Да, сбросить через 5 сек',
      ),
    );
    if (second != true || !mounted) return;

    setState(() {
      _resetPending = true;
      _resetSecondsLeft = 5;
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        persist: false,
        content: const Text('Полный сброс данных через 5 секунд...'),
        action: SnackBarAction(
          label: 'Отменить',
          onPressed: () => _cancelResetCountdown(showNotice: true),
        ),
      ),
    );

    _resetTimer?.cancel();
    _resetTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resetSecondsLeft <= 1) {
        timer.cancel();
        _resetTimer = null;
        setState(() {
          _resetPending = false;
          _resetSecondsLeft = 0;
          _busy = true;
        });
        try {
          await ref.read(syncCoordinatorProvider).resetAllData();
          ref.read(uiPrefsProvider.notifier).resetAll();
          ref.read(selectedTaskIdProvider.notifier).select(null);
          ref.read(selectedHabitIdProvider.notifier).select(null);
          ref.read(selectedGoalIdProvider.notifier).select(null);
          if (mounted) {
            ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
            _showSnack('Все локальные данные сброшены');
          }
        } catch (e) {
          if (mounted) _showSnack('Ошибка сброса данных: $e');
        } finally {
          if (mounted) setState(() => _busy = false);
        }
      } else {
        setState(() => _resetSecondsLeft -= 1);
      }
    });
  }

  void _showSnack(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _refreshLocalBackups() async {
    if (!context.mounted) return;
    setState(() => _loadingAutoBackups = true);
    try {
      final list = await ref.read(localBackupServiceProvider).listBackups();
      if (mounted) {
        setState(() {
          _autoBackups = list;
          _loadingAutoBackups = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAutoBackups = false);
    }
  }

  Future<String?> _pickWindowsJsonFilePath() async {
    if (!PlatformInfo.isWindows) return null;
    try {
      final result = await Process.run('powershell', <String>[
        '-NoProfile',
        '-STA',
        '-Command',
        'Add-Type -AssemblyName System.Windows.Forms; '
            '\$d = New-Object System.Windows.Forms.OpenFileDialog; '
            '\$d.Filter = "JSON файлы (*.json)|*.json|Все файлы (*.*)|*.*"; '
            '\$d.Title = "Выберите файл резервной копии Organizer"; '
            'if (\$d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Write-Output \$d.FileName }',
      ]);
      if (result.exitCode == 0) {
        final out = result.stdout.toString().trim();
        if (out.isNotEmpty) return out;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _restoreFromFile(File file) async {
    if (!await file.exists()) {
      _showSnack('Файл не найден: ${file.path}');
      return;
    }
    if (!mounted) return;
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Импортировать копию?',
      message:
          'Записи из файла «${p.basename(file.path)}» будут добавлены и обновлены в локальной базе данных.',
      confirmLabel: 'Импортировать',
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      final res =
          await ref.read(syncCoordinatorProvider).importBackupFile(file);
      if (mounted) {
        _showSnack(
          'Импортировано строк: ${res.totalRows} (задач: ${res.tasks}, привычек: ${res.habits}, целей: ${res.goals})',
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack('Ошибка импорта: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showImportBackupDialog() async {
    final backupService = ref.read(localBackupServiceProvider);
    final syncFolderPath = ref.read(syncCoordinatorProvider).syncFolderPath;
    final autoList = await backupService.listBackups();
    final exportList = await backupService.listExportedJsonFiles(
      syncFolderPath: syncFolderPath,
    );
    if (!mounted) return;

    final pathCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final c = ctx.colors;
        final isMobile =
            MediaQuery.sizeOf(ctx).width < AppSpacing.desktopBreakpoint;
        final dateFmt = DateFormat('dd.MM.yyyy HH:mm');

        String formatSize(int bytes) {
          if (bytes < 1024) return '$bytes Б';
          return '${(bytes / 1024).toStringAsFixed(1)} КБ';
        }

        return Dialog(
          insetPadding: isMobile
              ? const EdgeInsets.symmetric(horizontal: 12, vertical: 20)
              : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isMobile ? double.infinity : 500,
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Импорт резервной копии',
                          style: AppTypography.screenTitle(c)
                              .copyWith(fontSize: 17),
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Закрыть',
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (PlatformInfo.isWindows) ...<Widget>[
                            AppButton(
                              label: 'Выбрать JSON файл с компьютера...',
                              icon: Icons.folder_open_rounded,
                              variant: AppButtonVariant.primary,
                              onPressed: () async {
                                final picked = await _pickWindowsJsonFilePath();
                                if (picked == null || !ctx.mounted) return;
                                Navigator.of(ctx).pop();
                                await _restoreFromFile(File(picked));
                              },
                            ),
                            const SizedBox(height: 14),
                          ],
                          Text(
                            'Автоматические локальные копии',
                            style: AppTypography.meta(c),
                          ),
                          const SizedBox(height: 6),
                          if (autoList.isEmpty)
                            Text(
                              'Пока нет автоматических копий.',
                              style: AppTypography.meta(c)
                                  .copyWith(color: c.textMuted),
                            )
                          else
                            for (final entry in autoList) ...<Widget>[
                              AppSurface(
                                level: AppSurfaceLevel.surface2,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  _restoreFromFile(entry.file);
                                },
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Автокопия #${entry.slot}',
                                            style: AppTypography.bodyDesktop(c)
                                                .copyWith(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          Text(
                                            '${dateFmt.format(entry.modifiedAt.toLocal())} · ${formatSize(entry.sizeBytes)}',
                                            style: AppTypography.meta(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.restore_rounded,
                                      size: 16,
                                      color: c.accentPrimary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                          if (exportList.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 10),
                            Text(
                              'Экспорты из папки exports',
                              style: AppTypography.meta(c),
                            ),
                            const SizedBox(height: 6),
                            for (final f in exportList.take(8)) ...<Widget>[
                              AppSurface(
                                level: AppSurfaceLevel.surface2,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  _restoreFromFile(f);
                                },
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        p.basename(f.path),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.meta(c)
                                            .copyWith(color: c.textPrimary),
                                      ),
                                    ),
                                    Icon(
                                      Icons.restore_rounded,
                                      size: 16,
                                      color: c.accentPrimary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],
                          ],
                          const SizedBox(height: 10),
                          Text(
                            'Или путь к файлу JSON вручную',
                            style: AppTypography.meta(c),
                          ),
                          const SizedBox(height: 6),
                          AppInput(
                            controller: pathCtrl,
                            compact: true,
                            hintText: '/path/to/personal_os_backup.json',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      AppButton(
                        label: 'Отмена',
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.sm,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                      const SizedBox(width: 8),
                      AppButton(
                        label: 'Импортировать путь',
                        variant: AppButtonVariant.primary,
                        size: AppButtonSize.sm,
                        onPressed: () {
                          final rawPath = pathCtrl.text.trim();
                          if (rawPath.isEmpty) return;
                          Navigator.of(ctx).pop();
                          _restoreFromFile(File(rawPath));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    pathCtrl.dispose();
  }

  String? _validateUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !['https', 'http'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.host.contains('%20') ||
        uri.userInfo.isNotEmpty ||
        uri.port <= 0 ||
        uri.port > 65535) {
      return 'Введите адрес сервера с https:// или http://';
    }
    return null;
  }

  WebDavProviderPreset? get _davPreset {
    final url = _davUrlCtrl.text.trim();
    if (url.isEmpty) return null;
    return WebDavProviderPreset.values
            .where((p) => p.defaultUrl == url)
            .firstOrNull ??
        WebDavProviderPreset.custom;
  }

  void _chooseDavPreset(WebDavProviderPreset preset) {
    if (_davPreset == WebDavProviderPreset.custom) {
      _customDavUrl = _davUrlCtrl.text;
    }
    final custom = preset == WebDavProviderPreset.custom;
    setState(
      () => _davUrlCtrl.text = custom ? _customDavUrl : preset.defaultUrl,
    );
    if (custom) {
      _davUrlFocus.requestFocus();
    } else {
      _davUserFocus.requestFocus();
    }
  }

  Future<void> _toggleWebDav(bool enabled) async {
    final prefs = ref.read(uiPrefsProvider);
    if (enabled && _davServerExpanded) {
      await _saveWebDavConfig();
      return;
    }
    if (enabled &&
        (!prefs.webDavConfig.isValid ||
            _validateUrl(prefs.webDavUrl) != null)) {
      setState(() => _davServerExpanded = true);
      _davUrlFocus.requestFocus();
      return;
    }
    setState(() => _busy = true);
    try {
      ref.read(uiPrefsProvider.notifier).setWebDavConfig(enabled: enabled);
      await ref
          .read(syncCoordinatorProvider)
          .configureWebDav(enabled ? prefs.webDavConfig : null);
    } catch (_) {
      if (mounted) {
        ref
            .read(uiPrefsProvider.notifier)
            .setWebDavConfig(enabled: prefs.webDavEnabled);
        _showSnack('Не удалось изменить настройки синхронизации');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _validateConnection() {
    setState(() => _validateDav = true);
    final invalid = _validateUrl(_davUrlCtrl.text) != null
        ? _davUrlFocus
        : _davUserCtrl.text.trim().isEmpty
        ? _davUserFocus
        : _davPassCtrl.text.isEmpty
        ? _davPassFocus
        : null;
    invalid?.requestFocus();
    return invalid == null;
  }

  Future<void> _saveWebDavConfig() async {
    if (_busy || !_validateConnection()) return;
    final url = _davUrlCtrl.text.trim();
    final user = _davUserCtrl.text.trim();
    final pass = _davPassCtrl.text;
    ref
        .read(uiPrefsProvider.notifier)
        .setWebDavConfig(
          enabled: true,
          url: url,
          username: user,
          password: pass,
        );
    final prefs = ref.read(uiPrefsProvider);
    setState(() => _busy = true);
    try {
      await ref
          .read(syncCoordinatorProvider)
          .configureWebDav(prefs.webDavConfig, syncImmediately: true);
      if (!mounted) return;
      final status = ref.read(syncStatusProvider);
      if (status.state == SyncConnectionState.error) {
        _showSnack(status.errorMessage ?? 'Не удалось подключиться к WebDAV');
      } else {
        setState(() => _davServerExpanded = false);
        _showSnack('Параметры WebDAV сохранены');
      }
    } catch (_) {
      if (mounted) {
        _showSnack('Не удалось подключиться. Проверьте настройки сервера.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _busy = true);
    try {
      await ref.read(syncCoordinatorProvider).syncNow();
      if (!mounted) return;
      final status = ref.read(syncStatusProvider);
      _showSnack(
        status.state == SyncConnectionState.error
            ? (status.errorMessage ?? 'Ошибка синхронизации')
            : 'Синхронизация завершена',
      );
    } catch (_) {
      if (mounted) _showSnack('Не удалось синхронизировать данные');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _testWebDavConnection() async {
    if (_testingDav || !_validateConnection()) return;
    setState(() => _testingDav = true);
    try {
      final res = await WebDavClient(
        WebDavConfig(
          baseUrl: _davUrlCtrl.text.trim(),
          username: _davUserCtrl.text.trim(),
          password: _davPassCtrl.text,
        ),
      ).testConnection();
      if (!mounted) return;
      if (res.ok) {
        _showSnack('WebDAV доступен (HTTP ${res.statusCode ?? 200})');
      } else {
        _showSnack(res.message ?? 'Не удалось подключиться к WebDAV');
      }
    } catch (_) {
      if (mounted) _showSnack('Не удалось проверить подключение');
    } finally {
      if (mounted) setState(() => _testingDav = false);
    }
  }

  Future<void> _updateSyncedSetting(Map<String, Object?> fields) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await ref.read(syncCoordinatorProvider).mutate(
      module: SyncModule.core,
      entityType: SyncEntityType.appSettings,
      entityId: 'singleton',
      op: SyncOp.patch,
      fields: <String, Object?>{...fields, 'updatedAt': now},
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeAccent = ref.watch(accentPresetProvider);
    final syncStatus = ref.watch(syncStatusProvider);
    final settings = ref.watch(appSettingsProvider).asData?.value;
    final uiPrefs = ref.watch(uiPrefsProvider);
    if (!_davCredsLoaded) {
      _davUrlCtrl.text = uiPrefs.webDavUrl;
      _davUserCtrl.text = uiPrefs.webDavUsername;
      _davPassCtrl.text = uiPrefs.webDavPassword;
      _githubRepoCtrl.text = uiPrefs.githubUpdateRepo;
      _davCredsLoaded = true;
    }
    final updateState = ref.watch(updateControllerProvider);
    final sections = {
      _syncSectionKey: 'Синхронизация',
      _backupSectionKey: 'Копии и импорт',
      _rulesSectionKey: 'Правила задач и привычек',
      _appearanceSectionKey: 'Оформление',
      if (PlatformInfo.isWindows) _windowsSectionKey: 'Интеграция Windows',
      _updatesSectionKey: 'Обновления',
      _resetSectionKey: 'Сброс данных',
    };
    final isDesktop =
        MediaQuery.sizeOf(context).width >= AppSpacing.desktopBreakpoint;
    final autoUrgentDays = settings?.autoUrgentDays ?? 2;
    final habitAtRiskHour = settings?.habitAtRiskHour ?? 19;
    final dailyHabitsEnabled = settings?.dailyHabitsReminderEnabled ?? false;
    final dailyHabitsTime = settings?.dailyHabitsReminderTime ?? '20:00';
    final defaultReminderOffsets = TaskReminderHelper.parseDefaultOffsets(
      settings?.defaultTaskRemindersJson,
    );

    final Color dotColor = switch (syncStatus.state) {
      SyncConnectionState.localOnly => c.textMuted,
      SyncConnectionState.synced => c.semanticSuccess,
      SyncConnectionState.syncing => c.accentPrimary,
      SyncConnectionState.error => c.semanticWarning,
    };

    return ColoredBox(
      color: c.bgCanvas,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ScreenHeader(
              title: 'Настройки',
              trailing: AppPopupMenuButton<GlobalKey>(
                tooltip: 'Разделы настроек',
                onSelected: _scrollToSection,
                itemBuilder: (_) => [
                  for (final section in sections.entries)
                    PopupMenuItem(
                      value: section.key,
                      child: Text(section.value),
                    ),
                ],
                child: SizedBox(
                  height: isDesktop ? 36 : 48,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isDesktop)
                        Text('Разделы', style: AppTypography.bodyDesktop(c)),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: isDesktop ? 24 : 48,
                        child: const Icon(Icons.toc_rounded, size: 22),
                      ),
                    ],
                  ),
                ),
              ),
              onBack: () {
                final back = ref
                    .read(appShellActionsProvider)
                    .returnToLastMainBranch;
                if (back != null) {
                  back();
                } else {
                  context.go('/today');
                }
              },
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(
                  isDesktop ? AppSpacing.xl : AppSpacing.lg,
                ),
                children: <Widget>[
                  Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          KeyedSubtree(
                            key: _syncSectionKey,
                            child: _SettingsHeading('Синхронизация'),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                if (uiPrefs.webDavEnabled) Row(
                                  children: <Widget>[
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: dotColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        syncStatus.label,
                                        style: AppTypography.bodyDesktop(
                                          c,
                                        ).copyWith(fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                  ],
                                ),
                                if (uiPrefs.webDavEnabled) const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Синхронизация через WebDAV',
                                            style: AppTypography.bodyDesktop(c),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            uiPrefs.webDavEnabled ? 'Включена' : 'Данные хранятся на этом устройстве',
                                            style: AppTypography.meta(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Semantics(
                                      label: 'Синхронизация через WebDAV',
                                      child: Switch(
                                        value: uiPrefs.webDavEnabled,
                                        onChanged: _busy || _testingDav
                                            ? null
                                            : _toggleWebDav,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    if (uiPrefs.webDavEnabled &&
                                        uiPrefs.webDavConfig.isValid &&
                                        !_davServerExpanded)
                                      AppButton(
                                        label: 'Синхронизировать сейчас',
                                        variant: AppButtonVariant.primary,
                                        size: AppButtonSize.sm,
                                        onPressed: _busy || _testingDav ? null : _syncNow,
                                      ),
                                    AppButton(
                                      label: _davServerExpanded
                                          ? 'Скрыть настройки'
                                          : 'Настроить сервер',
                                      icon: _davServerExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      size: AppButtonSize.sm,
                                      onPressed: () => setState(
                                        () => _davServerExpanded =
                                            !_davServerExpanded,
                                      ),
                                    ),
                                    AppButton(
                                      label: _advancedSyncExpanded
                                          ? 'Скрыть сведения'
                                          : 'Дополнительно',
                                      variant: AppButtonVariant.ghost,
                                      size: AppButtonSize.sm,
                                      onPressed: () => setState(
                                        () => _advancedSyncExpanded =
                                            !_advancedSyncExpanded,
                                      ),
                                    ),
                                  ],
                                ),
                                if (_advancedSyncExpanded) ...<Widget>[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: c.bgSurface2,
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusControl,
                                      ),
                                      border: Border.all(
                                        color: c.borderSubtle,
                                        width: 1,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        if (settings?.deviceId != null)
                                          Text(
                                            'ID устройства: ${settings!.deviceId}',
                                            style: AppTypography.meta(
                                              c,
                                            ).copyWith(color: c.textSecondary),
                                          ),
                                        if (uiPrefs
                                            .webDavUrl.isNotEmpty) ...<Widget>[
                                          const SizedBox(height: 4),
                                          Text(
                                            'URL сервера: ${uiPrefs.webDavUrl}',
                                            style: AppTypography.meta(c)
                                                .copyWith(color: c.textMuted),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                                if (_davServerExpanded) ...<Widget>[
                                  const SizedBox(height: 14),
                                  Divider(color: c.borderSubtle, height: 1),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Провайдер WebDAV',
                                    style: AppTypography.meta(c),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: <Widget>[
                                      for (final preset
                                          in WebDavProviderPreset
                                              .values) ...<Widget>[
                                        _SettingValueChip(
                                          label: preset.label,
                                          selected: preset == _davPreset,
                                          onTap: () => _chooseDavPreset(preset),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Адрес сервера',
                                    style: AppTypography.meta(c),
                                  ),
                                  const SizedBox(height: 4),
                                  AppInput(
                                    controller: _davUrlCtrl,
                                    focusNode: _davUrlFocus,
                                    keyboardType: TextInputType.url,
                                    onChanged: (_) => setState(() {}),
                                    textInputAction: TextInputAction.next,
                                    errorText: _validateDav
                                        ? _validateUrl(_davUrlCtrl.text)
                                        : null,
                                    compact: true,
                                    hintText: 'https://example.com/webdav',
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Логин или почта',
                                    style: AppTypography.meta(c),
                                  ),
                                  const SizedBox(height: 4),
                                  AppInput(
                                    controller: _davUserCtrl,
                                    focusNode: _davUserFocus,
                                    textInputAction: TextInputAction.next,
                                    onChanged: (_) {
                                      if (_validateDav) setState(() {});
                                    },
                                    errorText:
                                        _validateDav &&
                                            _davUserCtrl.text.trim().isEmpty
                                        ? 'Введите логин'
                                        : null,
                                    compact: true,
                                    hintText: 'user@example.com',
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Пароль приложения',
                                    style: AppTypography.meta(c),
                                  ),
                                  const SizedBox(height: 4),
                                  AppInput(
                                    controller: _davPassCtrl,
                                    focusNode: _davPassFocus,
                                    onChanged: (_) {
                                      if (_validateDav) setState(() {});
                                    },
                                    errorText:
                                        _validateDav &&
                                            _davPassCtrl.text.isEmpty
                                        ? 'Введите пароль'
                                        : null,
                                    compact: true,
                                    obscureText: true,
                                    hintText: 'Пароль',
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      AppButton(
                                        label: _busy
                                            ? 'Подключение…'
                                            : 'Сохранить и подключить',
                                        variant: AppButtonVariant.primary,
                                        size: AppButtonSize.sm,
                                        onPressed: _busy || _testingDav
                                            ? null
                                            : _saveWebDavConfig,
                                      ),
                                      AppButton(
                                        label: _testingDav
                                            ? 'Проверка…'
                                            : 'Проверить подключение',
                                        size: AppButtonSize.sm,
                                        onPressed: _busy || _testingDav
                                            ? null
                                            : _testWebDavConnection,
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          KeyedSubtree(
                            key: _backupSectionKey,
                            child: _SettingsHeading(
                              'Резервное копирование и экспорт',
                            ),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'При первом запуске за день создаётся копия. На устройстве хранятся две последние.',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    AppButton(
                                      label: 'Экспорт в JSON',
                                      size: AppButtonSize.sm,
                                      icon: Icons.data_object_rounded,
                                      onPressed: () async {
                                        final file = await ref
                                            .read(syncCoordinatorProvider)
                                            .exportJson();
                                        _showSnack('Сохранено: ${file.path}');
                                      },
                                    ),
                                    AppButton(
                                      label: 'Экспорт в Markdown',
                                      size: AppButtonSize.sm,
                                      icon: Icons.description_outlined,
                                      onPressed: () async {
                                        final file = await ref
                                            .read(syncCoordinatorProvider)
                                            .exportMarkdown();
                                        _showSnack('Сохранено: ${file.path}');
                                      },
                                    ),
                                    AppButton(
                                      label: 'Импорт из JSON',
                                      size: AppButtonSize.sm,
                                      variant: AppButtonVariant.secondary,
                                      icon: Icons.file_upload_outlined,
                                      onPressed: _busy
                                          ? null
                                          : _showImportBackupDialog,
                                    ),
                                  ],
                                ),
                                if (_autoBackups.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 14),
                                  Divider(color: c.borderSubtle, height: 1),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Автокопии на устройстве (${_autoBackups.length}/2)',
                                    style: AppTypography.meta(c),
                                  ),
                                  const SizedBox(height: 8),
                                  for (final entry in _autoBackups) ...<Widget>[
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        children: <Widget>[
                                          Icon(
                                            Icons.history_rounded,
                                            size: 15,
                                            color: c.textMuted,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Слот #${entry.slot} · ${DateFormat('dd.MM.yyyy HH:mm').format(entry.modifiedAt.toLocal())}',
                                              style: AppTypography.meta(c)
                                                  .copyWith(
                                                color: c.textSecondary,
                                              ),
                                            ),
                                          ),
                                          AppButton(
                                            label: 'Восстановить',
                                            size: AppButtonSize.sm,
                                            variant: AppButtonVariant.ghost,
                                            onPressed: _busy
                                                ? null
                                                : () => _restoreFromFile(
                                                      entry.file,
                                                    ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ] else if (_loadingAutoBackups) ...<Widget>[
                                  const SizedBox(height: 10),
                                  const LinearProgressIndicator(),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          KeyedSubtree(
                            key: _rulesSectionKey,
                            child: _SettingsHeading('Правила задач и привычек'),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Помечать задачи срочными до дедлайна за',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: <Widget>[
                                    for (final d in <int>[
                                      1,
                                      2,
                                      3,
                                      5,
                                      7,
                                    ]) ...<Widget>[
                                        _SettingValueChip(
                                          label: '$d дн.',
                                          selected: autoUrgentDays == d,
                                          onTap: () => _updateSyncedSetting(
                                            <String, Object?>{
                                              'autoUrgentDays': d,
                                            },
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Выделять невыполненные привычки после',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: <Widget>[
                                    for (final h in <int>[
                                      17,
                                      18,
                                      19,
                                      20,
                                      21,
                                    ]) ...<Widget>[
                                        _SettingValueChip(
                                          label: '$h:00',
                                          selected: habitAtRiskHour == h,
                                          onTap: () => _updateSyncedSetting(
                                            <String, Object?>{
                                              'habitAtRiskHour': h,
                                            },
                                          ),
                                        ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Ежедневное напоминание',
                                            style: AppTypography.bodyDesktop(c)
                                                .copyWith(
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Только о привычках на сегодня, без недельных целей.',
                                            style: AppTypography.meta(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Switch(
                                      value: dailyHabitsEnabled,
                                      onChanged: (val) => _updateSyncedSetting(
                                        <String, Object?>{
                                          'dailyHabitsReminderEnabled': val,
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                if (dailyHabitsEnabled) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: <Widget>[
                                      Text(
                                        'Время уведомления:',
                                        style: AppTypography.meta(c),
                                      ),
                                      const SizedBox(width: 8),
                                      _SettingValueChip(
                                        label: dailyHabitsTime,
                                        selected: true,
                                        onTap: () async {
                                          final picked = await TaskViewHelpers
                                              .pickTimeString(
                                            context,
                                            initialTime: dailyHabitsTime,
                                          );
                                          if (picked != null) {
                                            await _updateSyncedSetting(
                                              <String, Object?>{
                                                'dailyHabitsReminderTime':
                                                    picked,
                                              },
                                            );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Text(
                                  'Напоминания задач по умолчанию',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Можно выбрать несколько (за сколько минут, часов или дней до времени задачи сработает уведомление).',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: <Widget>[
                                    _SettingValueChip(
                                      label: 'Выкл',
                                      selected: defaultReminderOffsets.isEmpty,
                                      onTap: () => _updateSyncedSetting(
                                        <String, Object?>{
                                          'defaultTaskRemindersJson': '[]',
                                        },
                                      ),
                                    ),
                                    for (final offset in <int>{
                                      ...TaskReminderHelper.presets,
                                      ...defaultReminderOffsets,
                                    }.toList()
                                      ..sort())
                                      _SettingValueChip(
                                        label: TaskReminderHelper
                                            .formatOffsetLabel(
                                          offset,
                                        ),
                                        selected: defaultReminderOffsets
                                            .contains(offset),
                                        onTap: () {
                                          final next = Set<int>.from(
                                            defaultReminderOffsets,
                                          );
                                          if (!next.add(offset)) {
                                            next.remove(offset);
                                          }
                                          _updateSyncedSetting(<String,
                                              Object?>{
                                            'defaultTaskRemindersJson':
                                                TaskReminderHelper
                                                    .encodeOffsets(
                                              next,
                                            ),
                                          });
                                        },
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: AppInput(
                                        controller: _customReminderCtrl,
                                        compact: true,
                                        keyboardType: TextInputType.number,
                                        hintText: 'За N...',
                                        onSubmitted: (raw) {
                                          final val = int.tryParse(raw.trim());
                                          if (val == null || val < 0) return;
                                          final mins =
                                              val * _customReminderUnitFactor;
                                          if (mins > 525600) return;
                                          _customReminderCtrl.clear();
                                          final next = <int>{
                                            ...defaultReminderOffsets,
                                            mins,
                                          };
                                          _updateSyncedSetting(<String,
                                              Object?>{
                                            'defaultTaskRemindersJson':
                                                TaskReminderHelper
                                                    .encodeOffsets(
                                              next,
                                            ),
                                          });
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    for (final unit in const <(int, String)>[
                                      (1, 'мин'),
                                      (60, 'ч'),
                                      (1440, 'дн'),
                                    ]) ...<Widget>[
                                      _SettingValueChip(
                                        label: unit.$2,
                                        selected: _customReminderUnitFactor ==
                                            unit.$1,
                                        onTap: () => setState(
                                          () => _customReminderUnitFactor =
                                              unit.$1,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    AppButton(
                                      label: '+',
                                      size: AppButtonSize.sm,
                                      onPressed: () {
                                        final val = int.tryParse(
                                          _customReminderCtrl.text.trim(),
                                        );
                                        if (val == null || val < 0) return;
                                        final mins =
                                            val * _customReminderUnitFactor;
                                        if (mins > 525600) return;
                                        _customReminderCtrl.clear();
                                        final next = <int>{
                                          ...defaultReminderOffsets,
                                          mins,
                                        };
                                        _updateSyncedSetting(<String, Object?>{
                                          'defaultTaskRemindersJson':
                                              TaskReminderHelper.encodeOffsets(
                                            next,
                                          ),
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          KeyedSubtree(
                            key: _appearanceSectionKey,
                            child: _SettingsHeading('Оформление'),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Тема интерфейса',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final cols =
                                        constraints.maxWidth >=
                                            MediaQuery.textScalerOf(context)
                                                .scale(540)
                                        ? 3
                                        : 1;
                                    return BalancedCardGrid(
                                      columns: cols,
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        for (final preset
                                            in AppThemePreset.values)
                                          _ThemeModeTile(
                                            preset: preset,
                                            selected:
                                                uiPrefs.themePreset == preset,
                                            onTap: () => ref
                                                .read(uiPrefsProvider.notifier)
                                                .setThemeMode(preset.token),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Text(
                                  'Акцентный цвет',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 12),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final cols =
                                        (constraints.maxWidth /
                                                MediaQuery.textScalerOf(context)
                                                    .scale(154))
                                            .floor()
                                            .clamp(1, 3);
                                    return BalancedCardGrid(
                                      columns: cols,
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: <Widget>[
                                        for (final preset
                                            in AccentPreset.values)
                                          _AccentPresetChip(
                                            preset: preset,
                                            selected: preset == activeAccent,
                                            onTap: () async {
                                              ref
                                                  .read(
                                                    accentPresetProvider
                                                        .notifier,
                                                  )
                                                  .setPreset(preset);
                                              await _updateSyncedSetting(
                                                <String, Object?>{
                                                  'accentColorToken':
                                                      preset.token,
                                                },
                                              );
                                            },
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Text(
                                  'Шрифт',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Builder(
                                  builder: (context) {
                                    final presets = <(String, String)>[
                                      ('GoogleSans', 'Google Sans'),
                                      ('system', 'Системный'),
                                      if (PlatformInfo.isWindows) ...const [
                                        ('Segoe UI', 'Segoe UI'),
                                        ('Calibri', 'Calibri'),
                                        ('Consolas', 'Consolas'),
                                        ('Georgia', 'Georgia'),
                                      ] else ...const [
                                        ('Roboto', 'Roboto'),
                                        ('serif', 'Serif'),
                                        ('monospace', 'Monospace'),
                                      ],
                                    ];
                                    final presetTokens =
                                        presets.map((e) => e.$1).toSet();
                                    final isCustomFont =
                                        !presetTokens.contains(uiPrefs.fontFamily);
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: <Widget>[
                                            for (final p in presets)
                                              AppChoiceChip(
                                                label: p.$2,
                                                selected:
                                                    uiPrefs.fontFamily == p.$1,
                                                onTap: () => ref
                                                    .read(uiPrefsProvider
                                                        .notifier)
                                                    .setFontFamily(p.$1),
                                              ),
                                            if (isCustomFont)
                                              AppChoiceChip(
                                                label: uiPrefs.fontFamily,
                                                selected: true,
                                                onTap: () {},
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: AppInput(
                                                controller: _customFontCtrl,
                                                hintText:
                                                    'Название системного шрифта (напр. Inter)',
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            AppButton(
                                              label: 'Применить',
                                              variant: AppButtonVariant.secondary,
                                              size: AppButtonSize.sm,
                                              onPressed: () {
                                                final raw =
                                                    _customFontCtrl.text.trim();
                                                if (raw.isEmpty) return;
                                                ref
                                                    .read(uiPrefsProvider
                                                        .notifier)
                                                    .setFontFamily(raw);
                                                _customFontCtrl.clear();
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Text(
                                  'Размер шрифта',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    for (final v in const <double>[
                                      0.85,
                                      0.95,
                                      1.0,
                                      1.10,
                                      1.20,
                                      1.30,
                                    ])
                                      AppChoiceChip(
                                        label: '${(v * 100).round()}%',
                                        selected:
                                            (uiPrefs.fontSizeScale - v).abs() <
                                                0.01,
                                        onTap: () => ref
                                            .read(uiPrefsProvider.notifier)
                                            .setFontSizeScale(v),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 14),
                                Text(
                                  'Масштаб интерфейса',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    for (final v in const <double>[
                                      0.85,
                                      0.90,
                                      1.0,
                                      1.10,
                                      1.20,
                                    ])
                                      AppChoiceChip(
                                        label: '${(v * 100).round()}%',
                                        selected:
                                            (uiPrefs.uiScale - v).abs() < 0.01,
                                        onTap: () => ref
                                            .read(uiPrefsProvider.notifier)
                                            .setUiScale(v),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (PlatformInfo.isWindows) ...<Widget>[
                            const SizedBox(height: AppSpacing.xl),
                            KeyedSubtree(
                              key: _windowsSectionKey,
                              child: const _SettingsHeading(
                                'Интеграция Windows',
                              ),
                            ),
                            const SizedBox(height: 10),
                            AppSurface(
                              level: AppSurfaceLevel.surface1,
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              'Автозапуск с Windows',
                                              style: AppTypography.bodyDesktop(
                                                c,
                                              ).copyWith(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              'Запускать свёрнутым в трей при входе в систему.',
                                              style: AppTypography.meta(c),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Switch(
                                        key: const ValueKey<String>(
                                          'settings_windows_autostart_switch',
                                        ),
                                        value: _autostartEnabled,
                                        onChanged:
                                            (!_autostartLoaded ||
                                                    _autostartUpdating)
                                                ? null
                                                : _toggleAutostart,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              'Сворачивать в системный трей при закрытии',
                                              style: AppTypography.bodyDesktop(
                                                c,
                                              ).copyWith(
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              'Крестик окна скрывает приложение в трей для быстрого вызова и напоминаний.',
                                              style: AppTypography.meta(c),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Switch(
                                        value: settings?.minimizeToTray ?? true,
                                        onChanged: (next) async {
                                          WindowsDesktopService
                                              .instance.minimizeToTray = next;
                                          await ref
                                              .read(syncCoordinatorProvider)
                                              .setMinimizeToTray(next);
                                        },
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Глобальный хоткей быстрого добавления задачи',
                                    style: AppTypography.bodyDesktop(c)
                                        .copyWith(fontWeight: FontWeight.w500),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: <Widget>[
                                      for (final preset
                                          in GlobalHotkeyPreset.values)
                                        _SettingValueChip(
                                          label: preset.label,
                                          selected: (settings?.globalHotkey ??
                                                  'ctrl+alt+space') ==
                                              preset.id,
                                          onTap: () async {
                                            await ref
                                                .read(syncCoordinatorProvider)
                                                .setGlobalHotkey(preset.id);
                                            await WindowsDesktopService.instance
                                                .updateHotkey(preset.id);
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  AppButton(
                                    label: 'Проверить уведомление',
                                    icon: Icons.notifications_active_outlined,
                                    variant: AppButtonVariant.secondary,
                                    size: AppButtonSize.sm,
                                    onPressed: () async {
                                       final ok = await NotificationService
                                           .instance
                                           .showTestNotification();
                                       if (!context.mounted) return;
                                      if (ok) {
                                        _showSnack(
                                            'Тестовое уведомление передано Windows');
                                      } else if (PlatformInfo.isWindows) {
                                        await showDialog<void>(
                                          context: context,
                                          builder: (dialogContext) =>
                                              AlertDialog(
                                            title: const Text(
                                                'Уведомления Windows отключены'),
                                            content: Text(
                                              NotificationService
                                                      .instance.lastError ??
                                                  'Разрешите приложению отправлять уведомления в параметрах Windows.',
                                            ),
                                            actions: [
                                              AppButton(
                                                label: 'Позже',
                                                variant: AppButtonVariant.ghost,
                                                onPressed: () =>
                                                    Navigator.of(dialogContext)
                                                        .pop(),
                                              ),
                                              AppButton(
                                                label: 'Открыть параметры',
                                                onPressed: () {
                                                  Navigator.of(dialogContext)
                                                      .pop();
                                                  Process.start(
                                                      'explorer.exe', [
                                                    'ms-settings:notifications'
                                                  ]);
                                                },
                                              ),
                                            ],
                                          ),
                                        );
                                      } else {
                                        _showSnack(NotificationService
                                                .instance.lastError ??
                                            'Не удалось показать уведомление');
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          KeyedSubtree(
                            key: _updatesSectionKey,
                            child: const _SettingsHeading(
                              'ОБНОВЛЕНИЯ (GITHUB RELEASES)',
                            ),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Автоматическая проверка обновлений',
                                            style: AppTypography.bodyDesktop(c),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Текущая версия: v${AppUpdateService.currentVersion}',
                                            style: AppTypography.meta(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      key: const ValueKey<String>(
                                        'settings_auto_update_switch',
                                      ),
                                      value: uiPrefs.autoUpdateEnabled,
                                      onChanged: (val) => ref
                                          .read(uiPrefsProvider.notifier)
                                          .setUpdatePrefs(
                                            autoUpdateEnabled: val,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: AppInput(
                                        controller: _githubRepoCtrl,
                                        compact: true,
                                        hintText:
                                            'GitHub репозиторий (owner/repo)',
                                        onSubmitted: (v) {
                                          final repo = v.trim().isNotEmpty
                                              ? v.trim()
                                              : AppUpdateService
                                                  .defaultGitHubRepo;
                                          _githubRepoCtrl.text = repo;
                                          ref
                                              .read(uiPrefsProvider.notifier)
                                              .setUpdatePrefs(
                                                githubUpdateRepo: repo,
                                              );
                                          _showSnack('Репозиторий сохранён');
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    AppButton(
                                      label: 'Сохранить',
                                      size: AppButtonSize.sm,
                                      onPressed: () {
                                        final repo = _githubRepoCtrl.text
                                                .trim()
                                                .isNotEmpty
                                            ? _githubRepoCtrl.text.trim()
                                            : AppUpdateService
                                                .defaultGitHubRepo;
                                        _githubRepoCtrl.text = repo;
                                        ref
                                            .read(uiPrefsProvider.notifier)
                                            .setUpdatePrefs(
                                              githubUpdateRepo: repo,
                                            );
                                        _showSnack('Репозиторий сохранён');
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: <Widget>[
                                    AppButton(
                                      label: updateState.phase ==
                                              UpdateUiPhase.checking
                                          ? 'Проверка...'
                                          : 'Проверить обновления',
                                      size: AppButtonSize.sm,
                                      onPressed: updateState.phase ==
                                                  UpdateUiPhase.checking ||
                                              updateState.phase ==
                                                  UpdateUiPhase.downloading
                                          ? null
                                          : () {
                                              ref
                                                  .read(
                                                    uiPrefsProvider.notifier,
                                                  )
                                                  .setUpdatePrefs(
                                                    githubUpdateRepo:
                                                        _githubRepoCtrl.text
                                                            .trim(),
                                                  );
                                              ref
                                                  .read(
                                                    updateControllerProvider
                                                        .notifier,
                                                  )
                                                  .checkForUpdates(
                                                    silent: false,
                                                  );
                                            },
                                    ),
                                    if (updateState.release != null &&
                                        (updateState.phase ==
                                                UpdateUiPhase.available ||
                                            updateState.phase ==
                                                UpdateUiPhase.downloading))
                                      AppButton(
                                        label: updateState.phase ==
                                                UpdateUiPhase.downloading
                                            ? 'Загрузка ${(updateState.progress * 100).round()}%'
                                            : 'Установить v${updateState.release!.version}',
                                        variant: AppButtonVariant.primary,
                                        size: AppButtonSize.sm,
                                        onPressed: updateState.phase ==
                                                UpdateUiPhase.downloading
                                            ? null
                                            : () => ref
                                                .read(
                                                  updateControllerProvider
                                                      .notifier,
                                                )
                                                .downloadAndInstall(),
                                      ),
                                  ],
                                ),
                                if (updateState.message != null) ...<Widget>[
                                  const SizedBox(height: 8),
                                  Text(
                                    updateState.message!,
                                    style: AppTypography.meta(c).copyWith(
                                      color: updateState.phase ==
                                              UpdateUiPhase.error
                                          ? c.semanticDanger
                                          : (updateState.phase ==
                                                  UpdateUiPhase.available
                                              ? c.accentPrimary
                                              : c.textSecondary),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          KeyedSubtree(
                            key: _resetSectionKey,
                            child: const _SettingsHeading('Сброс данных'),
                          ),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Очистить все данные приложения',
                                  style: AppTypography.bodyDesktop(c)
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Удалит задачи, события, проекты, сферы, привычки, цели, обзоры и сохранённые архивные записи.',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 12),
                                if (_resetPending)
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: c.semanticDanger.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppSpacing.radiusControl,
                                      ),
                                      border: Border.all(
                                        color: c.semanticDanger.withValues(
                                          alpha: 0.55,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.warning_amber_rounded,
                                          size: 18,
                                          color: c.semanticDanger,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Сброс данных через $_resetSecondsLeft сек...',
                                            style: AppTypography.bodyDesktop(c)
                                                .copyWith(
                                              color: c.semanticDanger,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        AppButton(
                                          label: 'Отменить',
                                          size: AppButtonSize.sm,
                                          onPressed: () =>
                                              _cancelResetCountdown(
                                            showNotice: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  AppButton(
                                    label: _busy
                                        ? 'Сброс...'
                                        : 'Сбросить все данные',
                                    variant: AppButtonVariant.danger,
                                    size: AppButtonSize.sm,
                                    onPressed: _busy ? null : _startResetFlow,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResetConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;

  const _ResetConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      backgroundColor: c.bgSurface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        side: BorderSide(color: c.borderStrong, width: 1),
      ),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              title,
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(message, style: AppTypography.bodyDesktop(c)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                AppButton(
                  label: 'Отмена',
                  variant: AppButtonVariant.ghost,
                  size: AppButtonSize.sm,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 8),
                AppButton(
                  label: confirmLabel,
                  variant: AppButtonVariant.danger,
                  size: AppButtonSize.sm,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  final String text;
  const _SettingsHeading(this.text);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      header: true,
      child: Text(text, style: AppTypography.sectionTitle(c)),
    );
  }
}

class _SettingValueChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SettingValueChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppChoiceChip(
      label: label,
      selected: selected,
      onTap: onTap,
      activeBorderColor: c.borderStrong,
    );
  }
}

class _ThemeModeTile extends StatelessWidget {
  final AppThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeModeTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final preview = AppColors.fromAccent(
      AccentPreset.monochrome,
      theme: preset,
    );

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppSpacing.anim(context),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? c.selectedSurface : c.controlSurface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
            border: Border.all(
              color: selected ? c.borderStrong : c.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 22,
                height: 16,
                decoration: BoxDecoration(
                  color: preview.bgCanvas,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: preview.borderStrong, width: 1),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 7,
                      decoration: BoxDecoration(
                        color: preview.bgSurface1,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(3),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  preset.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyDesktop(c).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
              if (selected)
                Icon(Icons.check_rounded, size: 15, color: c.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentPresetChip extends StatefulWidget {
  final AccentPreset preset;
  final bool selected;
  final VoidCallback onTap;

  const _AccentPresetChip({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_AccentPresetChip> createState() => _AccentPresetChipState();
}

class _AccentPresetChipState extends State<_AccentPresetChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final swatchColor = widget.preset == AccentPreset.monochrome && c.isLight
        ? const Color(0xFF22242A)
        : widget.preset.color;

    return Semantics(
      button: true,
      selected: widget.selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: AppSpacing.anim(context),
            curve: AppSpacing.animCurve,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: widget.selected
                  ? (c.isLight
                        ? Color.alphaBlend(
                            (widget.preset == AccentPreset.monochrome
                                    ? const Color(0xFF64748B)
                                    : swatchColor)
                                .withValues(alpha: 0.09),
                            c.bgCanvas,
                          )
                        : swatchColor.withValues(alpha: 0.14))
                  : (_hovered ? c.hoverFill : c.controlSurface),
              borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
              border: Border.all(
                color: widget.selected
                    ? swatchColor.withValues(alpha: 0.8)
                    : (_hovered ? c.borderStrong : c.borderSubtle),
                width: 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: swatchColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.preset.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.meta(c).copyWith(
                      color: widget.selected ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ),
                if (widget.selected)
                  Icon(Icons.check_rounded, size: 14, color: swatchColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
