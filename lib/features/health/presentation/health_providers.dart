import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import '../../../data/sync/sync_providers.dart';
import '../data/health_repository.dart';
import '../domain/health_analytics.dart';

final healthRepositoryProvider = Provider<HealthRepository>((ref) {
  return HealthRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
  );
});

final allHealthLogsProvider = StreamProvider<List<HealthDailyLog>>((ref) {
  return ref.watch(healthRepositoryProvider).watchAllHealthLogs();
});

final healthLogsMapProvider = Provider<Map<LocalDate, HealthDailyLog>>((ref) {
  final list =
      ref.watch(allHealthLogsProvider).asData?.value ?? const <HealthDailyLog>[];
  final map = <LocalDate, HealthDailyLog>{};
  for (final item in list) {
    final date = LocalDate.tryParse(item.dateKey);
    if (date != null) {
      map[date] = item;
    }
  }
  return map;
});

enum HealthScreenMode {
  log('Дневник'),
  correlations('Корреляции');

  final String label;
  const HealthScreenMode(this.label);
}

class HealthScreenModeNotifier extends Notifier<HealthScreenMode> {
  @override
  HealthScreenMode build() => ref.read(initialUiPrefsProvider).healthScreenMode;

  void setMode(HealthScreenMode mode) {
    state = mode;
    ref.read(uiPrefsProvider.notifier).setHealthMode(mode);
  }
}

final healthScreenModeProvider =
    NotifierProvider<HealthScreenModeNotifier, HealthScreenMode>(
  HealthScreenModeNotifier.new,
);

class SelectedHealthDateNotifier extends Notifier<LocalDate> {
  @override
  LocalDate build() => LocalDate.today();

  void select(LocalDate date) => state = date;
  void shiftDays(int delta) => state = state.addDays(delta);
  void resetToToday() => state = LocalDate.today();
}

final selectedHealthDateProvider =
    NotifierProvider<SelectedHealthDateNotifier, LocalDate>(
  SelectedHealthDateNotifier.new,
);

class HealthRangeDaysNotifier extends Notifier<int> {
  @override
  int build() => 30;

  void select(int days) => state = days;
}

final healthRangeDaysProvider =
    NotifierProvider<HealthRangeDaysNotifier, int>(
  HealthRangeDaysNotifier.new,
);

class SelectedCorrelationMetricNotifier extends Notifier<HealthMetricKind> {
  @override
  HealthMetricKind build() => HealthMetricKind.sleepHours;

  void select(HealthMetricKind kind) => state = kind;
}

final selectedCorrelationMetricProvider =
    NotifierProvider<SelectedCorrelationMetricNotifier, HealthMetricKind>(
  SelectedCorrelationMetricNotifier.new,
);
