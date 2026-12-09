import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables/core_tables.dart';
import 'tables/goals_tables.dart';
import 'tables/habits_tables.dart';
import 'tables/health_tables.dart';
import 'tables/sync_tables.dart';
import 'tables/tasks_tables.dart';

part 'app_database.g.dart';

/// Local SQLite cache and reactive query engine backed by Drift.
@DriftDatabase(
  tables: <Type>[
    Areas,
    Tags,
    EntityLinks,
    AppSettings,
    Projects,
    Sections,
    Tasks,
    Subtasks,
    TaskTags,
    SavedFilters,
    Habits,
    HabitLogs,
    Goals,
    Reviews,
    HealthDailyLogs,
    SyncCursors,
    AppliedEvents,
    FieldClocks,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openDefaultConnection());

  @override
  int get schemaVersion => 9;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          Future<void> addColumnIfMissing(
            String tableName,
            TableInfo table,
            GeneratedColumn col,
          ) async {
            final exists = await customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
              variables: <Variable<Object>>[Variable.withString(tableName)],
            ).getSingleOrNull();
            if (exists == null) return;
            final cols =
                await customSelect('PRAGMA table_info($tableName);').get();
            final hasCol = cols.any(
              (r) => r.read<String>('name') == col.$name,
            );
            if (!hasCol) {
              await m.addColumn(table, col);
            }
          }

          if (from < 2) {
            await m.addColumn(appSettings, appSettings.minimizeToTray);
          }
          if (from < 3) {
            await m.createTable(goals);
            await m.createTable(reviews);
            await m.createTable(healthDailyLogs);
          }
          if (from < 4) {
            final tasksExists = await customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'tasks'",
            ).getSingleOrNull();
            if (tasksExists != null) {
              final cols = await customSelect('PRAGMA table_info(tasks);').get();
              final hasIsEvent = cols.any(
                (r) => r.read<String>('name') == 'is_event',
              );
              if (!hasIsEvent) {
                await m.addColumn(tasks, tasks.isEvent);
              }
            }
          }
          if (from < 5) {
            await addColumnIfMissing('tasks', tasks, tasks.reminderOffsetsJson);
            await addColumnIfMissing(
              'projects',
              projects,
              projects.useStatusSections,
            );
            await addColumnIfMissing(
              'projects',
              projects,
              projects.visibleStatusesJson,
            );
            await addColumnIfMissing(
              'app_settings',
              appSettings,
              appSettings.defaultTaskRemindersJson,
            );
          }
          if (from < 6) {
            await addColumnIfMissing(
              'habits',
              habits,
              habits.reminderWeekdaysMask,
            );
            await addColumnIfMissing('habits', habits, habits.reminderDate);
            await addColumnIfMissing('tasks', tasks, tasks.linkedHabitId);
            await addColumnIfMissing(
              'app_settings',
              appSettings,
              appSettings.dailyHabitsReminderEnabled,
            );
            await addColumnIfMissing(
              'app_settings',
              appSettings,
              appSettings.dailyHabitsReminderTime,
            );
            final tasksExists = await customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'tasks'",
            ).getSingleOrNull();
            if (tasksExists != null) {
              await customStatement(
                "UPDATE tasks SET status = 'todo' WHERE status = 'backlog';",
              );
            }
          }
          if (from < 7) {
            await addColumnIfMissing('goals', goals, goals.startDate);
            await addColumnIfMissing(
              'entity_links',
              entityLinks,
              entityLinks.weight,
            );
          }
          if (from < 8) {
            await addColumnIfMissing('habits', habits, habits.courseStartDate);
            await addColumnIfMissing(
              'habits',
              habits,
              habits.courseDurationDays,
            );
          }
          if (from < 9) {
            await addColumnIfMissing('habits', habits, habits.description);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA journal_mode = WAL;');
        },
      );

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: 'personal_os');
  }
}
