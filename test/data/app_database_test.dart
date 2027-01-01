import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/data/db/app_database.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('creates all 22 planned tables on initialization', () async {
    final rows = await db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    final tableNames = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      tableNames,
      containsAll(<String>{
        'areas',
        'tags',
        'entity_links',
        'app_settings',
        'projects',
        'sections',
        'tasks',
        'subtasks',
        'task_tags',
        'saved_filters',
        'habits',
        'habit_logs',
        'goals',
        'reviews',
        'health_daily_logs',
        'sync_cursors',
        'applied_events',
        'field_clocks',
        'project_members',
        'project_web_dav_configs',
        'activity_logs',
        'local_prefs',
      }),
    );
    expect(tableNames.length, 22);
  });

  test('supports basic insert and query round-trip across v1 and Life OS tables', () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.tasks).insert(
          TasksCompanion.insert(
            id: 'task-1',
            title: 'Проверить схему БД',
            sortOrder: 'V',
            createdAt: now,
            updatedAt: now,
          ),
        );

    final fetched = await (db.select(db.tasks)
          ..where((t) => t.id.equals('task-1')))
        .getSingle();

    expect(fetched.title, 'Проверить схему БД');
    expect(fetched.status, 'todo');
    expect(fetched.isImportant, isFalse);
    expect(fetched.isUrgent, isFalse);
    expect(fetched.suppressAutoUrgent, isFalse);

    await db.into(db.goals).insert(
          GoalsCompanion.insert(
            id: 'goal-1',
            title: 'Пробежать полумарафон',
            periodKey: '2026-Q4',
            startDate: const Value('2026-10-01'),
            targetDate: const Value('2026-12-31'),
            sortOrder: 'V',
            createdAt: now,
            updatedAt: now,
          ),
        );
    final goal = await (db.select(db.goals)
          ..where((g) => g.id.equals('goal-1')))
        .getSingle();
    expect(goal.horizon, 'quarter');
    expect(goal.progressMode, 'auto');
    expect(goal.startDate, '2026-10-01');
    expect(goal.targetDate, '2026-12-31');

    await db.into(db.entityLinks).insert(
          EntityLinksCompanion.insert(
            id: 'link-1',
            sourceType: 'goal',
            sourceId: 'goal-1',
            targetType: 'habit',
            targetId: 'habit-1',
            relation: 'goal_habit',
            weight: const Value(2.5),
            createdAt: now,
          ),
        );
    final link = await (db.select(db.entityLinks)
          ..where((l) => l.id.equals('link-1')))
        .getSingle();
    expect(link.weight, 2.5);

    await db.into(db.healthDailyLogs).insert(
          HealthDailyLogsCompanion.insert(
            dateKey: '2026-11-26',
            createdAt: now,
            updatedAt: now,
          ),
        );
    final health = await (db.select(db.healthDailyLogs)
          ..where((h) => h.dateKey.equals('2026-11-26')))
        .getSingle();
    expect(health.workoutFlag, isFalse);
  });

  test('migrates cleanly from schema v2 to v5 preserving existing rows', () async {
    final migratedDb = AppDatabase(
      NativeDatabase.memory(
        setup: (rawDb) {
          rawDb.execute('PRAGMA user_version = 2;');
          rawDb.execute('''
            CREATE TABLE app_settings (
              id TEXT NOT NULL PRIMARY KEY,
              auto_urgent_days INTEGER NOT NULL DEFAULT 2,
              habit_at_risk_hour INTEGER NOT NULL DEFAULT 19,
              accent_color_token TEXT NOT NULL DEFAULT 'slate_blue',
              sync_folder_path TEXT,
              device_id TEXT NOT NULL,
              global_hotkey TEXT NOT NULL DEFAULT 'ctrl+alt+space',
              minimize_to_tray INTEGER NOT NULL DEFAULT 1,
              updated_at INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            INSERT INTO app_settings (id, device_id, updated_at)
            VALUES ('singleton', 'win-legacy', 1000);
          ''');
          rawDb.execute('''
            CREATE TABLE projects (
              id TEXT NOT NULL PRIMARY KEY,
              area_id TEXT,
              name TEXT NOT NULL,
              description_md TEXT,
              icon TEXT,
              color_token TEXT,
              status TEXT NOT NULL DEFAULT 'active',
              sort_order TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL,
              deleted_at INTEGER
            );
          ''');
          rawDb.execute('''
            INSERT INTO projects (id, name, sort_order, created_at, updated_at)
            VALUES ('legacy-proj', 'Старый проект', 'V', 1000, 1000);
          ''');
          rawDb.execute('''
            CREATE TABLE tasks (
              id TEXT NOT NULL PRIMARY KEY,
              title TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'todo',
              is_important INTEGER NOT NULL DEFAULT 0,
              is_urgent INTEGER NOT NULL DEFAULT 0,
              suppress_auto_urgent INTEGER NOT NULL DEFAULT 0,
              sort_order TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              updated_at INTEGER NOT NULL
            );
          ''');
          rawDb.execute('''
            INSERT INTO tasks (id, title, sort_order, created_at, updated_at)
            VALUES ('legacy-task', 'Старая задача', 'V', 1000, 1000);
          ''');
        },
      ),
    );
    addTearDown(migratedDb.close);

    final settings = await (migratedDb.select(migratedDb.appSettings)
          ..where((s) => s.id.equals('singleton')))
        .getSingle();
    expect(settings.deviceId, 'win-legacy');
    expect(settings.defaultTaskRemindersJson, '[0]');

    final migratedProj = await (migratedDb.select(migratedDb.projects)
          ..where((p) => p.id.equals('legacy-proj')))
        .getSingle();
    expect(migratedProj.name, 'Старый проект');
    expect(migratedProj.useStatusSections, isFalse);
    expect(migratedProj.visibleStatusesJson, isNull);

    final migratedTask = await (migratedDb.select(migratedDb.tasks)
          ..where((t) => t.id.equals('legacy-task')))
        .getSingle();
    expect(migratedTask.title, 'Старая задача');
    expect(migratedTask.isEvent, isFalse);
    expect(migratedTask.reminderOffsetsJson, isNull);

    final rows = await migratedDb
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('goals', 'reviews', 'health_daily_logs')",
        )
        .get();
    expect(rows.length, 3);
  });
}
