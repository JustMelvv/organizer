import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import '../../../data/sync/sync_providers.dart';
import '../data/habit_repository.dart';

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
  );
});

final habitsProvider = StreamProvider<List<Habit>>((ref) {
  return ref.watch(habitRepositoryProvider).watchActiveHabits();
});

final archivedHabitsProvider = StreamProvider<List<Habit>>((ref) {
  return ref.watch(habitRepositoryProvider).watchArchivedHabits();
});

final deletedHabitsProvider = StreamProvider<List<Habit>>((ref) {
  return ref.watch(habitRepositoryProvider).watchDeletedHabits();
});

final allHabitLogsProvider = StreamProvider<List<HabitLog>>((ref) {
  return ref.watch(habitRepositoryProvider).watchAllHabitLogs();
});

/// Groups active [HabitLog]s by `habitId -> LocalDate -> HabitLog`.
final habitLogsMapProvider =
    Provider<Map<String, Map<LocalDate, HabitLog>>>((ref) {
  final logs = ref.watch(allHabitLogsProvider).asData?.value ?? const <HabitLog>[];
  final map = <String, Map<LocalDate, HabitLog>>{};
  for (final log in logs) {
    final date = LocalDate.tryParse(log.dateKey);
    if (date == null) continue;
    map.putIfAbsent(log.habitId, () => <LocalDate, HabitLog>{})[date] = log;
  }
  return map;
});

class SelectedWeekStartNotifier extends Notifier<LocalDate> {
  bool _pinnedToCurrentWeek = true;

  @override
  LocalDate build() {
    _pinnedToCurrentWeek = true;
    return LocalDate.today().startOfWeek;
  }

  void previousWeek() {
    final next = state.addWeeks(-1);
    _pinnedToCurrentWeek = next == LocalDate.today().startOfWeek;
    state = next;
  }

  void nextWeek() {
    final next = state.addWeeks(1);
    _pinnedToCurrentWeek = next == LocalDate.today().startOfWeek;
    state = next;
  }

  void goToCurrentWeek() {
    _pinnedToCurrentWeek = true;
    state = LocalDate.today().startOfWeek;
  }

  void selectWeek(LocalDate monday) {
    final normalized = monday.startOfWeek;
    _pinnedToCurrentWeek = normalized == LocalDate.today().startOfWeek;
    state = normalized;
  }

  /// Advances the displayed week automatically when midnight / Monday passes
  /// if the user was viewing the current week.
  void refreshForToday() {
    if (!_pinnedToCurrentWeek) return;
    final currentWeek = LocalDate.today().startOfWeek;
    if (state != currentWeek) {
      state = currentWeek;
    }
  }
}

final selectedWeekStartProvider =
    NotifierProvider<SelectedWeekStartNotifier, LocalDate>(
  SelectedWeekStartNotifier.new,
);

class SelectedHabitAreaFilterNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(initialUiPrefsProvider).selectedHabitAreaFilter;

  void select(String? areaId) {
    state = areaId;
    ref.read(uiPrefsProvider.notifier).setHabitAreaFilter(areaId);
  }
}

final selectedHabitAreaFilterProvider =
    NotifierProvider<SelectedHabitAreaFilterNotifier, String?>(
  SelectedHabitAreaFilterNotifier.new,
);

/// Submodes of the Habits screen (PLAN.md §7.4).
enum HabitScreenMode {
  tracker('Трекер'),
  statistics('Статистика');

  final String label;
  const HabitScreenMode(this.label);
}

class HabitScreenModeNotifier extends Notifier<HabitScreenMode> {
  @override
  HabitScreenMode build() => ref.read(initialUiPrefsProvider).habitScreenMode;

  void setMode(HabitScreenMode mode) {
    state = mode;
    ref.read(uiPrefsProvider.notifier).setHabitMode(mode);
  }
}

final habitScreenModeProvider =
    NotifierProvider<HabitScreenModeNotifier, HabitScreenMode>(
  HabitScreenModeNotifier.new,
);

class SelectedHabitIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? habitId) => state = habitId;
}

final selectedHabitIdProvider =
    NotifierProvider<SelectedHabitIdNotifier, String?>(
  SelectedHabitIdNotifier.new,
);
