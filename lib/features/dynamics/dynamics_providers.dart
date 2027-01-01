import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/date/local_date.dart';
import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../multiwork/multiwork_models.dart';
import '../multiwork/multiwork_providers.dart';
import '../tasks/presentation/tasks_providers.dart';
import 'dynamics_aggregator.dart';
import 'dynamics_models.dart';

/// Remembers the selected [DynamicsPeriod] per open scope (default `days30`).
class DynamicsPeriodMapNotifier
    extends Notifier<Map<DynamicsScopeKey, DynamicsPeriod>> {
  @override
  Map<DynamicsScopeKey, DynamicsPeriod> build() =>
      const <DynamicsScopeKey, DynamicsPeriod>{};

  DynamicsPeriod getPeriod(DynamicsScopeKey key) =>
      state[key] ?? DynamicsPeriod.days30;

  void setPeriod(DynamicsScopeKey key, DynamicsPeriod period) {
    state = <DynamicsScopeKey, DynamicsPeriod>{
      ...state,
      key: period,
    };
  }
}

final dynamicsPeriodsProvider = NotifierProvider<DynamicsPeriodMapNotifier,
    Map<DynamicsScopeKey, DynamicsPeriod>>(
  DynamicsPeriodMapNotifier.new,
);

final dynamicsPeriodForProvider =
    Provider.family<DynamicsPeriod, DynamicsScopeKey>((ref, key) {
  return ref.watch(dynamicsPeriodsProvider)[key] ?? DynamicsPeriod.days30;
});

/// Reactive stream of raw activity logs ordered newest first (capped at 5000
/// rows in memory; UI display retention is strictly capped at 500 per scope).
final allActivityLogsProvider = StreamProvider<List<ActivityLog>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.activityLogs)
        ..orderBy([(l) => OrderingTerm.desc(l.occurredAt)])
        ..limit(5000))
      .watch();
});

/// Computed [ScopeDynamicsData] for a project or area scope.
final scopeDynamicsProvider =
    Provider.family<AsyncValue<ScopeDynamicsData>, DynamicsScopeKey>(
        (ref, scopeKey) {
  final tasksAsync = ref.watch(allTasksProvider);
  final projectsAsync = ref.watch(projectsProvider);
  final areasAsync = ref.watch(areasProvider);
  final sectionsAsync = ref.watch(allSectionsProvider);
  final logsAsync = ref.watch(allActivityLogsProvider);

  if (tasksAsync.hasError) {
    return AsyncValue.error(tasksAsync.error!, tasksAsync.stackTrace!);
  }
  if (projectsAsync.hasError) {
    return AsyncValue.error(projectsAsync.error!, projectsAsync.stackTrace!);
  }
  if (areasAsync.hasError) {
    return AsyncValue.error(areasAsync.error!, areasAsync.stackTrace!);
  }
  if (sectionsAsync.hasError) {
    return AsyncValue.error(sectionsAsync.error!, sectionsAsync.stackTrace!);
  }

  if (!tasksAsync.hasValue ||
      !projectsAsync.hasValue ||
      !areasAsync.hasValue ||
      !sectionsAsync.hasValue) {
    return const AsyncValue.loading();
  }

  final tasks = tasksAsync.value!;
  final projects = projectsAsync.value!;
  final areas = areasAsync.value!;
  final sections = sectionsAsync.value!;
  final logs = logsAsync.asData?.value ?? const <ActivityLog>[];
  final period = ref.watch(dynamicsPeriodForProvider(scopeKey));

  String scopeTitle = 'Динамика';
  var isMultiwork = false;
  var access = const MultiworkAccessEvaluator.solo();
  var members = const <ProjectMemberModel>[];

  if (scopeKey.kind == DynamicsScopeKind.project) {
    final project = projects.cast<Project?>().firstWhere(
          (p) => p != null && p.id == scopeKey.scopeId,
          orElse: () => null,
        );
    scopeTitle = project?.name ?? 'Проект';
    isMultiwork = project?.isMultiwork ?? false;
    if (isMultiwork) {
      members =
          ref.watch(projectMembersProvider(scopeKey.scopeId)).asData?.value ??
              const <ProjectMemberModel>[];
      access = MultiworkAccessEvaluator.forProject(
        project: project,
        members: members,
      );
    }
  } else {
    final area = areas.cast<Area?>().firstWhere(
          (a) => a != null && a.id == scopeKey.scopeId,
          orElse: () => null,
        );
    scopeTitle = area?.name ?? 'Сфера';
  }

  return AsyncValue.data(
    DynamicsAggregator.compute(
      scopeKey: scopeKey,
      scopeTitle: scopeTitle,
      period: period,
      today: LocalDate.today(),
      allTasks: tasks,
      allProjects: projects,
      allSections: sections,
      allActivityLogs: logs,
      projectMembers: members,
      access: access,
      isMultiwork: isMultiwork,
    ),
  );
});
