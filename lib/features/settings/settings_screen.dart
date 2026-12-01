import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/state/ui_prefs_provider.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/widgets/widgets.dart';
import '../../data/sync/sync_event.dart';
import '../../data/sync/sync_providers.dart';
import '../../data/sync/sync_status.dart';
import '../../data/sync/webdav_client.dart';
import '../../platform/android/health_connect_service.dart';
import '../../platform/platform_info.dart';
import '../../platform/updates/app_update_service.dart';
import '../../platform/updates/update_providers.dart';
import '../../platform/windows/windows_desktop_service.dart';
import '../goals/presentation/goals_providers.dart';
import '../habits/presentation/habits_providers.dart';
import '../tasks/domain/task_models.dart';
import '../tasks/presentation/tasks_providers.dart';
import '../tasks/presentation/views/task_view_shared.dart';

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
  bool _hcChecking = false;
  HealthConnectAvailability? _hcAvail;
  bool? _hcPermitted;

  final _davUrlCtrl = TextEditingController();
  final _davUserCtrl = TextEditingController();
  final _davPassCtrl = TextEditingController();
  final _githubRepoCtrl = TextEditingController();
  final _customReminderCtrl = TextEditingController();
  int _customReminderUnitFactor = 1440; // 1 = min, 60 = hour, 1440 = day
  bool _davCredsLoaded = false;
  bool _davServerExpanded = false;
  bool _testingDav = false;

  @override
  void initState() {
    super.initState();
    if (PlatformInfo.isAndroid) {
      Future.microtask(_refreshHealthConnectStatus);
    }
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    _davUrlCtrl.dispose();
    _davUserCtrl.dispose();
    _davPassCtrl.dispose();
    _githubRepoCtrl.dispose();
    _customReminderCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshHealthConnectStatus() async {
    if (!mounted || _hcChecking) return;
    setState(() => _hcChecking = true);
    final hc = ref.read(healthConnectServiceProvider);
    final avail = await hc.getAvailability();
    final permitted = avail == HealthConnectAvailability.available
        ? await hc.hasPermissions()
        : false;
    if (!mounted) return;
    setState(() {
      _hcAvail = avail;
      _hcPermitted = permitted;
      _hcChecking = false;
    });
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
            'Будут удалены все задачи, события, проекты, сферы, привычки, цели и дневник здоровья. Настройка акцента сохранится.',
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

  Future<void> _saveWebDavConfig({bool syncNow = true}) async {
    final url = _davUrlCtrl.text.trim();
    final user = _davUserCtrl.text.trim();
    final pass = _davPassCtrl.text;
    ref.read(uiPrefsProvider.notifier).setWebDavConfig(
          url: url,
          username: user,
          password: pass,
        );
    final prefs = ref.read(uiPrefsProvider);
    if (prefs.webDavEnabled && prefs.webDavConfig.isValid) {
      setState(() => _busy = true);
      try {
        await ref.read(syncCoordinatorProvider).configureWebDav(
              prefs.webDavConfig,
              syncImmediately: syncNow,
            );
        if (mounted) _showSnack('Параметры WebDAV сохранены');
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    } else {
      _showSnack('Параметры WebDAV сохранены');
    }
  }

  Future<void> _testWebDavConnection() async {
    if (_testingDav) return;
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
      fields: <String, Object?>{
        ...fields,
        'updatedAt': now,
      },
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
              subtitle: isDesktop
                  ? 'WebDAV-синхронизация, бэкапы, логика и оформление'
                  : 'Синхронизация, бэкапы и оформление',
              onBack: () => context.go('/today'),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.all(
                  isDesktop ? AppSpacing.xl : AppSpacing.lg,
                ),
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 660),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _SettingsHeading('СИНХРОНИЗАЦИЯ WEBDAV'),
                        const SizedBox(height: 10),
                        AppSurface(
                          level: AppSurfaceLevel.surface1,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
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
                                      style: AppTypography.bodyDesktop(c)
                                          .copyWith(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (settings?.deviceId != null)
                                    Text(
                                      settings!.deviceId,
                                      style: AppTypography.meta(c).copyWith(
                                        color: c.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'Синхронизация WebDAV',
                                          style: AppTypography.bodyDesktop(c),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          uiPrefs.webDavUrl.isEmpty
                                              ? 'Выключена · укажите провайдера и логин при необходимости'
                                              : uiPrefs.webDavUrl,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.meta(c),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: uiPrefs.webDavEnabled,
                                    onChanged: (val) async {
                                      ref
                                          .read(uiPrefsProvider.notifier)
                                          .setWebDavConfig(enabled: val);
                                      if (val &&
                                          !ref
                                              .read(uiPrefsProvider)
                                              .webDavConfig
                                              .isValid) {
                                        setState(
                                          () => _davServerExpanded = true,
                                        );
                                        return;
                                      }
                                      await ref
                                          .read(syncCoordinatorProvider)
                                          .configureWebDav(
                                            val
                                                ? ref
                                                    .read(uiPrefsProvider)
                                                    .webDavConfig
                                                : null,
                                          );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  AppButton(
                                    label: 'Синхронизировать сейчас',
                                    variant: AppButtonVariant.primary,
                                    size: AppButtonSize.sm,
                                    onPressed: (_busy ||
                                            !uiPrefs.webDavEnabled ||
                                            !uiPrefs.webDavConfig.isValid)
                                        ? null
                                        : () async {
                                            setState(() => _busy = true);
                                            await ref
                                                .read(syncCoordinatorProvider)
                                                .syncNow();
                                            if (mounted) {
                                              setState(() => _busy = false);
                                              final st = ref.read(
                                                syncStatusProvider,
                                              );
                                              _showSnack(
                                                st.state ==
                                                        SyncConnectionState
                                                            .error
                                                    ? (st.errorMessage ??
                                                        'Ошибка синхронизации')
                                                    : 'WebDAV синхронизация выполнена',
                                              );
                                            }
                                          },
                                  ),
                                  AppButton(
                                    label: _testingDav
                                        ? 'Проверка...'
                                        : 'Проверить подключение',
                                    size: AppButtonSize.sm,
                                    onPressed: _testingDav
                                        ? null
                                        : _testWebDavConnection,
                                  ),
                                  AppButton(
                                    label: (_davServerExpanded ||
                                            (uiPrefs.webDavEnabled &&
                                                !uiPrefs.webDavConfig.isValid))
                                        ? 'Скрыть сервер'
                                        : 'Настроить провайдера',
                                    variant: AppButtonVariant.ghost,
                                    size: AppButtonSize.sm,
                                    onPressed: () => setState(
                                      () => _davServerExpanded =
                                          !_davServerExpanded,
                                    ),
                                  ),
                                ],
                              ),
                              if (_davServerExpanded ||
                                  (uiPrefs.webDavEnabled &&
                                      !uiPrefs.webDavConfig.isValid)) ...<Widget>[
                                const SizedBox(height: 14),
                                Divider(color: c.borderSubtle, height: 1),
                                const SizedBox(height: 12),
                                Text(
                                  'Провайдер WebDAV',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: <Widget>[
                                    for (final preset
                                        in WebDavProviderPreset.values) ...<Widget>[
                                      if (preset != WebDavProviderPreset.koofr)
                                        const SizedBox(width: 6),
                                      Expanded(
                                        child: _SettingValueChip(
                                          label: preset.label,
                                          centered: true,
                                          selected: preset.defaultUrl.isNotEmpty
                                              ? _davUrlCtrl.text.trim() ==
                                                  preset.defaultUrl
                                              : (preset ==
                                                      WebDavProviderPreset
                                                          .custom &&
                                                  _davUrlCtrl.text
                                                      .trim()
                                                      .isNotEmpty &&
                                                  !WebDavProviderPreset.values
                                                      .where(
                                                        (p) => p != preset,
                                                      )
                                                      .any(
                                                        (p) =>
                                                            p.defaultUrl ==
                                                            _davUrlCtrl.text
                                                                .trim(),
                                                      )),
                                          onTap: () => setState(() {
                                            if (preset.defaultUrl.isNotEmpty) {
                                              _davUrlCtrl.text =
                                                  preset.defaultUrl;
                                            }
                                          }),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'WebDAV URL',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 4),
                                AppInput(
                                  controller: _davUrlCtrl,
                                  compact: true,
                                  hintText: 'https://app.koofr.net/dav/Koofr',
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Логин / Email',
                                  style: AppTypography.meta(c),
                                ),
                                const SizedBox(height: 4),
                                AppInput(
                                  controller: _davUserCtrl,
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
                                  compact: true,
                                  obscureText: true,
                                  hintText: 'Пароль или App Password',
                                ),
                                const SizedBox(height: 12),
                                AppButton(
                                  label: 'Сохранить и подключить',
                                  variant: AppButtonVariant.primary,
                                  size: AppButtonSize.sm,
                                  onPressed: _busy
                                      ? null
                                      : () {
                                          ref
                                              .read(uiPrefsProvider.notifier)
                                              .setWebDavConfig(enabled: true);
                                          _saveWebDavConfig(syncNow: true);
                                        },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        _SettingsHeading('РЕЗЕРВНОЕ КОПИРОВАНИЕ И ЭКСПОРТ'),
                        const SizedBox(height: 10),
                        AppSurface(
                          level: AppSurfaceLevel.surface1,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Сохранить полную копию задач, проектов и привычек в папку exports.',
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
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        _SettingsHeading('ПРАВИЛА ЗАДАЧ И ПРИВЫЧЕК'),
                        const SizedBox(height: 10),
                        AppSurface(
                          level: AppSurfaceLevel.surface1,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Авто-срочность до дедлайна (дней)',
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  for (final d in <int>[1, 2, 3, 5, 7]) ...<Widget>[
                                    if (d != 1) const SizedBox(width: 6),
                                    Expanded(
                                      child: _SettingValueChip(
                                        label: '$d дн.',
                                        centered: true,
                                        selected: autoUrgentDays == d,
                                        onTap: () => _updateSyncedSetting(
                                          <String, Object?>{'autoUrgentDays': d},
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Подсветка невыполненных привычек («Под угрозой»)',
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  for (final h in <int>[17, 18, 19, 20, 21]) ...<Widget>[
                                    if (h != 17) const SizedBox(width: 6),
                                    Expanded(
                                      child: _SettingValueChip(
                                        label: '$h:00',
                                        centered: true,
                                        selected: habitAtRiskHour == h,
                                        onTap: () => _updateSyncedSetting(
                                          <String, Object?>{'habitAtRiskHour': h},
                                        ),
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
                                          'Напоминание о невыполненных привычках дня',
                                          style: AppTypography.bodyDesktop(c)
                                              .copyWith(
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Ежедневная сводка по привычкам этого дня (недельные вроде «N раз в неделю» не учитываются).',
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
                                        final picked =
                                            await TaskViewHelpers.pickTimeString(
                                          context,
                                          initialTime: dailyHabitsTime,
                                        );
                                        if (picked != null) {
                                          await _updateSyncedSetting(
                                            <String, Object?>{
                                              'dailyHabitsReminderTime': picked,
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
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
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
                                      label: TaskReminderHelper.formatOffsetLabel(
                                        offset,
                                      ),
                                      selected: defaultReminderOffsets.contains(
                                        offset,
                                      ),
                                      onTap: () {
                                        final next = Set<int>.from(
                                          defaultReminderOffsets,
                                        );
                                        if (!next.add(offset)) {
                                          next.remove(offset);
                                        }
                                        _updateSyncedSetting(
                                          <String, Object?>{
                                            'defaultTaskRemindersJson':
                                                TaskReminderHelper.encodeOffsets(
                                              next,
                                            ),
                                          },
                                        );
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
                                        _updateSyncedSetting(
                                          <String, Object?>{
                                            'defaultTaskRemindersJson':
                                                TaskReminderHelper.encodeOffsets(
                                              next,
                                            ),
                                          },
                                        );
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
                                      selected:
                                          _customReminderUnitFactor == unit.$1,
                                      onTap: () => setState(
                                        () =>
                                            _customReminderUnitFactor = unit.$1,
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
                                      _updateSyncedSetting(
                                        <String, Object?>{
                                          'defaultTaskRemindersJson':
                                              TaskReminderHelper.encodeOffsets(
                                            next,
                                          ),
                                        },
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        _SettingsHeading('ОФОРМЛЕНИЕ'),
                        const SizedBox(height: 10),
                        AppSurface(
                          level: AppSurfaceLevel.surface1,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Тема интерфейса',
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: _ThemeModeTile(
                                      icon: Icons.dark_mode_outlined,
                                      label: 'Тёмная',
                                      selected: !uiPrefs.isLightTheme,
                                      onTap: () => ref
                                          .read(uiPrefsProvider.notifier)
                                          .setThemeMode('dark'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _ThemeModeTile(
                                      icon: Icons.light_mode_outlined,
                                      label: 'Светлая',
                                      selected: uiPrefs.isLightTheme,
                                      onTap: () => ref
                                          .read(uiPrefsProvider.notifier)
                                          .setThemeMode('light'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Divider(color: c.borderSubtle, height: 1),
                              const SizedBox(height: 14),
                              Text(
                                'Акцентный цвет',
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 12),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final cols =
                                      constraints.maxWidth >= 500 ? 3 : 2;
                                  return BalancedCardGrid(
                                    columns: cols,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: <Widget>[
                                      for (final preset in AccentPreset.values)
                                        _AccentPresetChip(
                                          preset: preset,
                                          selected: preset == activeAccent,
                                          onTap: () async {
                                            ref
                                                .read(
                                                  accentPresetProvider.notifier,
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
                            ],
                          ),
                        ),
                        if (PlatformInfo.isWindows) ...<Widget>[
                          const SizedBox(height: AppSpacing.xl),
                          const _SettingsHeading('ИНТЕГРАЦИЯ WINDOWS'),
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
                                            'Сворачивать в системный трей при закрытии',
                                            style: AppTypography.bodyDesktop(c)
                                                .copyWith(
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
                                  style: AppTypography.bodyDesktop(c).copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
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
                                        selected:
                                            (settings?.globalHotkey ??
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
                              ],
                            ),
                          ),
                        ],
                        if (PlatformInfo.isAndroid) ...<Widget>[
                          const SizedBox(height: 24),
                          const _SettingsHeading('MI BAND И HEALTH CONNECT'),
                          const SizedBox(height: 10),
                          AppSurface(
                            level: AppSurfaceLevel.surface1,
                            padding: const EdgeInsets.all(16),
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
                                            'Автопарсинг сна и активности (раз в день)',
                                            style:
                                                AppTypography.bodyDesktop(c)
                                                    .copyWith(
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _hcAvail ==
                                                    HealthConnectAvailability
                                                        .available
                                                ? (_hcPermitted == true
                                                    ? 'Health Connect подключён${uiPrefs.lastHealthConnectSyncDate != null ? ' · синхр.: ${uiPrefs.lastHealthConnectSyncDate}' : ''}'
                                                    : 'Нужен доступ к чтению сна/тренировок')
                                                : 'Включите синхронизацию Health Connect в Mi Fitness или Zepp Life',
                                            style: AppTypography.meta(c),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Switch(
                                      value: uiPrefs.healthConnectEnabled,
                                      activeThumbColor: c.accentPrimary,
                                      onChanged: (val) => ref
                                          .read(uiPrefsProvider.notifier)
                                          .setHealthConnectEnabled(val),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: <Widget>[
                                    AppButton(
                                      label: _hcPermitted == true
                                          ? 'Синхронизировать сейчас'
                                          : 'Подключить Health Connect',
                                      variant: AppButtonVariant.primary,
                                      size: AppButtonSize.sm,
                                      onPressed: _hcChecking
                                          ? null
                                          : () async {
                                              final res = await ref
                                                  .read(
                                                    healthConnectServiceProvider,
                                                  )
                                                  .autoSyncIfNeeded(
                                                    force: true,
                                                  );
                                              await _refreshHealthConnectStatus();
                                              if (res.synced) {
                                                _showSnack(
                                                  'Обновлено дней: ${res.daysUpdated}',
                                                );
                                              } else if (res.errorMessage !=
                                                  null) {
                                                _showSnack(res.errorMessage!);
                                              }
                                            },
                                    ),
                                    AppButton(
                                      label: 'Проверить статус',
                                      variant: AppButtonVariant.ghost,
                                      size: AppButtonSize.sm,
                                      onPressed: _refreshHealthConnectStatus,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        const _SettingsHeading('ОБНОВЛЕНИЯ (GITHUB RELEASES)'),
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
                                        .setUpdatePrefs(autoUpdateEnabled: val),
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
                                            : AppUpdateService.defaultGitHubRepo;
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
                                          : AppUpdateService.defaultGitHubRepo;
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
                                                .read(uiPrefsProvider.notifier)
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
                                                .checkForUpdates(silent: false);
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
                        const _SettingsHeading('СБРОС ДАННЫХ'),
                        const SizedBox(height: 10),
                        AppSurface(
                          level: AppSurfaceLevel.surface1,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Очистить все данные приложения',
                                style: AppTypography.bodyDesktop(c).copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Удалит задачи, события, проекты, сферы, привычки, цели и дневник здоровья.',
                                style: AppTypography.meta(c),
                              ),
                              const SizedBox(height: 12),
                              if (_resetPending)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: c.semanticDanger
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.radiusControl,
                                    ),
                                    border: Border.all(
                                      color: c.semanticDanger
                                          .withValues(alpha: 0.55),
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
                                        onPressed: () => _cancelResetCountdown(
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
    return Text(
      text,
      style: AppTypography.meta(c).copyWith(
        letterSpacing: 0.6,
        color: c.textMuted,
      ),
    );
  }
}

class _SettingValueChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool centered;

  const _SettingValueChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.centered = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppChoiceChip(
      label: label,
      selected: selected,
      onTap: onTap,
      centered: centered,
      activeBorderColor: c.accentPrimary,
    );
  }
}

class _ThemeModeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeModeTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppSpacing.animFast,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? c.accentPrimary.withValues(alpha: 0.14)
              : c.bgSurface2,
          borderRadius: BorderRadius.circular(AppSpacing.radiusControl),
          border: Border.all(
            color: selected ? c.accentPrimary : c.borderSubtle,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              icon,
              size: 17,
              color: selected ? c.accentPrimary : c.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTypography.bodyDesktop(c).copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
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
    final swatchColor =
        widget.preset == AccentPreset.monochrome && c.isLight
            ? const Color(0xFF181A20)
            : widget.preset.color;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: AppSpacing.animFast,
          curve: AppSpacing.animCurve,
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.selected
                ? swatchColor.withValues(alpha: 0.14)
                : (_hovered ? c.bgSurface3 : c.bgSurface2),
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
                Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: swatchColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
