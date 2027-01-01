import '../../core/date/local_date.dart';
import '../../data/db/app_database.dart';
import '../multiwork/multiwork_models.dart';
import '../tasks/domain/task_models.dart';
import 'dynamics_models.dart';

/// Pure aggregator producing [ScopeDynamicsData] from authorized tasks,
/// sections, projects, members, and activity logs (§6).
abstract final class DynamicsAggregator {
  static const List<String> _weekdayFull = <String>[
    'Понедельник',
    'Вторник',
    'Среда',
    'Четверг',
    'Пятница',
    'Суббота',
    'Воскресенье',
  ];

  static ScopeDynamicsData compute({
    required DynamicsScopeKey scopeKey,
    required String scopeTitle,
    required DynamicsPeriod period,
    required LocalDate today,
    required List<Task> allTasks,
    required List<Project> allProjects,
    required List<Section> allSections,
    required List<ActivityLog> allActivityLogs,
    required List<ProjectMemberModel> projectMembers,
    required MultiworkAccessEvaluator access,
    bool isMultiwork = false,
  }) {
    final projectsById = <String, Project>{
      for (final p in allProjects) p.id: p,
    };
    final sectionsById = <String, Section>{
      for (final s in allSections) s.id: s,
    };

    bool taskInScope(Task t) {
      if (t.deletedAt != null) return false;
      if (scopeKey.kind == DynamicsScopeKind.project) {
        return t.projectId == scopeKey.scopeId;
      }
      if (t.areaId == scopeKey.scopeId) return true;
      if (t.projectId != null) {
        final parent = projectsById[t.projectId!];
        if (parent != null && parent.areaId == scopeKey.scopeId) return true;
      }
      return false;
    }

    // Filter to scope & authorization upstream.
    final scopedLiveTasks = allTasks
        .where((t) => taskInScope(t) && access.canViewTask(t))
        .toList(growable: false);
    final liveTasksById = <String, Task>{
      for (final t in scopedLiveTasks) t.id: t,
    };

    // Cohort for progress KPI/breakdown: exclude events and cancelled tasks.
    final progressTasks = scopedLiveTasks.where((t) {
      if (t.isEvent) return false;
      final st = TaskStatus.fromValue(t.status);
      return st != TaskStatus.cancelled;
    }).toList(growable: false);

    // Filter activity logs belonging to this scope.
    final scopedLogsRaw = allActivityLogs.where((log) {
      if (scopeKey.kind == DynamicsScopeKind.project) {
        if (log.scopeProjectId != scopeKey.scopeId) return false;
      } else {
        final matchesArea = log.scopeAreaId == scopeKey.scopeId;
        final matchesProjectInArea = log.scopeProjectId != null &&
            projectsById[log.scopeProjectId!]?.areaId == scopeKey.scopeId;
        if (!matchesArea && !matchesProjectInArea) return false;
      }
      if (!access.canViewOthers) {
        final live = liveTasksById[log.taskId];
        if (live != null) {
          return access.canViewTask(live);
        }
        return log.actorMemberId != null &&
            log.actorMemberId == access.currentMemberId;
      }
      return true;
    }).toList();

    // Sort newest first with stable ID tie-break.
    scopedLogsRaw.sort((a, b) {
      final cmp = b.occurredAt.compareTo(a.occurredAt);
      return cmp != 0 ? cmp : b.id.compareTo(a.id);
    });

    // Deduplicate logical changes per task.
    final seenLogical = <String>{};
    final scopedLogs = <ActivityLog>[];
    for (final log in scopedLogsRaw) {
      final key = '${log.logicalChangeId}|${log.taskId}';
      if (seenLogical.add(key)) scopedLogs.add(log);
    }

    // Determine period bounds (local calendar days inclusive through today).
    LocalDate? earliestRecord;
    for (final t in progressTasks) {
      final d = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(t.createdAt),
      );
      if (earliestRecord == null || d < earliestRecord) earliestRecord = d;
      if (t.completedAt != null) {
        final cd = LocalDate.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(t.completedAt!),
        );
        if (cd < earliestRecord) earliestRecord = cd;
      }
    }
    for (final log in scopedLogs) {
      final ld = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(log.occurredAt),
      );
      if (earliestRecord == null || ld < earliestRecord) earliestRecord = ld;
    }

    final LocalDate periodStart;
    if (period.days != null) {
      periodStart = today.subtractDays(period.days! - 1);
    } else {
      periodStart = earliestRecord ?? today.subtractDays(29);
    }
    final periodEnd = today;

    bool inPeriod(int epochMs) {
      final day = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(epochMs),
      );
      return day >= periodStart && day <= periodEnd;
    }

    // KPI counts: D = completed in period still done; A = currently open.
    var completedCount = 0;
    var activeCount = 0;
    for (final t in progressTasks) {
      final st = TaskStatus.fromValue(t.status);
      if (st == TaskStatus.done) {
        if (t.completedAt != null && inPeriod(t.completedAt!)) {
          completedCount++;
        }
      } else {
        activeCount++;
      }
    }

    final progressDenom = completedCount + activeCount;
    final progressPercent = progressDenom == 0
        ? null
        : ((completedCount * 100) / progressDenom).round();

    final periodLogs =
        scopedLogs.where((l) => inPeriod(l.occurredAt)).toList(growable: false);
    final distinctLogicalChanges =
        periodLogs.map((l) => l.logicalChangeId).toSet().length;
    final changesIsLowerBound =
        periodLogs.length >= ScopeDynamicsData.maxDisplayActivityItems;

    LocalDate? coverageStart;
    if (scopedLogs.isNotEmpty) {
      final oldestLog = scopedLogs.last;
      coverageStart = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(oldestLog.occurredAt),
      );
    } else {
      coverageStart = earliestRecord;
    }
    final coverageNote = (coverageStart != null && coverageStart > periodStart)
        ? 'Данные с ${coverageStart.formatDayMonthRussian()}'
        : null;

    // Build trend buckets.
    final trendBuckets = _buildTrendBuckets(
      period: period,
      periodStart: periodStart,
      periodEnd: periodEnd,
      progressTasks: progressTasks,
      periodLogs: periodLogs,
      coverageStart: coverageStart,
    );

    // Breakdown rows (reconciled with D + A cohort).
    final cohortTasks = progressTasks.where((t) {
      final st = TaskStatus.fromValue(t.status);
      if (st == TaskStatus.done) {
        return t.completedAt != null && inPeriod(t.completedAt!);
      }
      return true;
    }).toList(growable: false);

    final sectionBreakdown = _buildSectionBreakdown(
      tasks: cohortTasks,
      sectionsById: sectionsById,
      projectsById: projectsById,
      qualifyProject: scopeKey.kind == DynamicsScopeKind.area,
    );
    final statusBreakdown = _buildStatusBreakdown(cohortTasks);

    // Member stats (Multiwork) or Personal rhythm (Solo).
    final memberStats = isMultiwork
        ? _buildMemberStats(
            tasks: progressTasks,
            periodLogs: periodLogs,
            members: projectMembers,
            inPeriod: inPeriod,
          )
        : const <DynamicsMemberStat>[];

    final coveredDays =
        (periodEnd.differenceInDays(periodStart) + 1).clamp(1, 36500);
    final personalRhythm = isMultiwork
        ? null
        : _buildPersonalRhythm(
            tasks: progressTasks,
            inPeriod: inPeriod,
            coveredDays: coveredDays,
            hasReliableCoverage: coverageStart != null,
          );

    // Actor filter roster.
    final actorMap = <String, DynamicsActorOption>{};
    for (final m in projectMembers) {
      actorMap[m.id] = DynamicsActorOption(
        id: m.id,
        nickname: m.displayName,
        isRemoved: m.isRemoved,
      );
    }
    var hasUnknownActor = false;
    for (final l in scopedLogs) {
      if (l.actorMemberId == null || l.actorMemberId!.isEmpty) {
        hasUnknownActor = true;
      } else {
        actorMap.putIfAbsent(
          l.actorMemberId!,
          () => DynamicsActorOption(
            id: l.actorMemberId!,
            nickname: l.actorNickname ?? 'Бывший участник',
            isRemoved: true,
          ),
        );
      }
    }
    final actors = <DynamicsActorOption>[
      ...actorMap.values,
      if (hasUnknownActor && isMultiwork)
        const DynamicsActorOption(
          id: '__unknown__',
          nickname: 'Неизвестно',
        ),
    ];

    // Display-capped activity feed grouped by local calendar day.
    final displayLogs = periodLogs
        .take(ScopeDynamicsData.maxDisplayActivityItems)
        .toList(growable: false);
    final activityGroups = _groupLogsByDay(
      displayLogs,
      today: today,
      liveTasksById: liveTasksById,
      access: access,
    );

    return ScopeDynamicsData(
      scopeKey: scopeKey,
      scopeTitle: scopeTitle,
      isMultiwork: isMultiwork,
      period: period,
      periodStart: periodStart,
      periodEnd: periodEnd,
      kpis: DynamicsKpis(
        progressPercent: progressPercent,
        completedCount: completedCount,
        activeCount: activeCount,
        changesCount: distinctLogicalChanges,
        changesIsLowerBound: changesIsLowerBound,
        coverageStartDate: coverageStart,
        coverageNote: coverageNote,
      ),
      trendBuckets: trendBuckets,
      sectionBreakdown: sectionBreakdown,
      statusBreakdown: statusBreakdown,
      memberStats: memberStats,
      personalRhythm: personalRhythm,
      actors: actors,
      activityGroups: activityGroups,
      activityTotalCount: periodLogs.length,
      hasAnyTasksInScope: scopedLiveTasks.isNotEmpty,
    );
  }

  static List<DynamicsTrendBucket> _buildTrendBuckets({
    required DynamicsPeriod period,
    required LocalDate periodStart,
    required LocalDate periodEnd,
    required List<Task> progressTasks,
    required List<ActivityLog> periodLogs,
    required LocalDate? coverageStart,
  }) {
    final ranges = <({LocalDate start, LocalDate end, String label})>[];

    if (period == DynamicsPeriod.days7 || period == DynamicsPeriod.days30) {
      var cur = periodStart;
      while (cur <= periodEnd) {
        ranges.add((
          start: cur,
          end: cur,
          label: cur.formatShortRussian(),
        ));
        cur = cur.addDays(1);
      }
    } else if (period == DynamicsPeriod.days90) {
      var cur = periodStart;
      while (cur <= periodEnd) {
        final weekEnd = cur.endOfWeek;
        final clippedEnd = weekEnd < periodEnd ? weekEnd : periodEnd;
        final label = cur == clippedEnd
            ? cur.formatShortRussian()
            : '${cur.day}–${clippedEnd.formatShortRussian()}';
        ranges.add((start: cur, end: clippedEnd, label: label));
        cur = clippedEnd.addDays(1);
      }
    } else {
      // Monthly buckets for "Всё"
      var cur = periodStart;
      while (cur <= periodEnd) {
        final monthEnd = cur.endOfMonth;
        final clippedEnd = monthEnd < periodEnd ? monthEnd : periodEnd;
        ranges.add((
          start: cur,
          end: clippedEnd,
          label: cur.formatMonthYearRussian(),
        ));
        cur = clippedEnd.addDays(1);
      }
    }

    final buckets = <DynamicsTrendBucket>[];
    for (final r in ranges) {
      var createdInBucket = 0;
      var completedInBucket = 0;
      var cumulativeDone = 0;
      var activeAtEnd = 0;

      for (final t in progressTasks) {
        final createdDay = LocalDate.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(t.createdAt),
        );
        if (createdDay >= r.start && createdDay <= r.end) {
          createdInBucket++;
        }
        final st = TaskStatus.fromValue(t.status);
        final completedDay = t.completedAt == null
            ? null
            : LocalDate.fromDateTime(
                DateTime.fromMillisecondsSinceEpoch(t.completedAt!),
              );
        if (completedDay != null &&
            completedDay >= r.start &&
            completedDay <= r.end) {
          completedInBucket++;
        }
        if (st == TaskStatus.done && completedDay != null) {
          if (completedDay >= periodStart && completedDay <= r.end) {
            cumulativeDone++;
          }
        } else if (createdDay <= r.end) {
          activeAtEnd++;
        }
      }

      // Include historical completions recorded in ActivityLog even if task was deleted.
      final logCreated = periodLogs.where((l) {
        if (l.actionType != 'created') return false;
        final d = LocalDate.fromDateTime(
          DateTime.fromMillisecondsSinceEpoch(l.occurredAt),
        );
        return d >= r.start && d <= r.end;
      }).length;
      if (logCreated > createdInBucket) {
        createdInBucket = logCreated;
      }

      final denom = cumulativeDone + activeAtEnd;
      final pct = denom == 0 ? null : ((cumulativeDone * 100) / denom).round();
      final hasCov = coverageStart == null || r.end >= coverageStart;

      buckets.add(
        DynamicsTrendBucket(
          start: r.start,
          end: r.end,
          label: r.label,
          createdCount: createdInBucket,
          completedCount: completedInBucket,
          progressPercent: hasCov ? pct : null,
          hasCoverage: hasCov,
        ),
      );
    }

    return buckets;
  }

  static List<DynamicsBreakdownRow> _buildSectionBreakdown({
    required List<Task> tasks,
    required Map<String, Section> sectionsById,
    required Map<String, Project> projectsById,
    required bool qualifyProject,
  }) {
    final counts = <String, ({String label, String? qualifier, int done, int active})>{};
    final nameOccurrences = <String, int>{};
    for (final s in sectionsById.values) {
      nameOccurrences[s.name] = (nameOccurrences[s.name] ?? 0) + 1;
    }

    for (final t in tasks) {
      final sec = t.sectionId != null ? sectionsById[t.sectionId!] : null;
      final key = sec?.id ?? '__none__';
      final label = sec?.name ?? 'Без секции';
      String? qualifier;
      if (qualifyProject && sec != null && (nameOccurrences[sec.name] ?? 0) > 1) {
        qualifier = projectsById[sec.projectId]?.name;
      }
      final prev = counts[key] ?? (label: label, qualifier: qualifier, done: 0, active: 0);
      final isDone = TaskStatus.fromValue(t.status) == TaskStatus.done;
      counts[key] = (
        label: prev.label,
        qualifier: prev.qualifier,
        done: prev.done + (isDone ? 1 : 0),
        active: prev.active + (isDone ? 0 : 1),
      );
    }

    final rows = counts.entries
        .map(
          (e) => DynamicsBreakdownRow(
            id: e.key,
            label: e.value.label,
            projectQualifier: e.value.qualifier,
            doneCount: e.value.done,
            activeCount: e.value.active,
          ),
        )
        .toList();
    rows.sort((a, b) {
      final cmp = b.totalCount.compareTo(a.totalCount);
      if (cmp != 0) return cmp;
      if (a.id == '__none__') return 1;
      if (b.id == '__none__') return -1;
      return a.label.compareTo(b.label);
    });
    return rows;
  }

  static List<DynamicsBreakdownRow> _buildStatusBreakdown(List<Task> tasks) {
    final statuses = <TaskStatus>[
      TaskStatus.todo,
      TaskStatus.inProgress,
      TaskStatus.done,
    ];
    return statuses.map((st) {
      final count = tasks
          .where((t) => TaskStatus.fromValue(t.status) == st)
          .length;
      return DynamicsBreakdownRow(
        id: st.value,
        label: st.label,
        doneCount: st == TaskStatus.done ? count : 0,
        activeCount: st == TaskStatus.done ? 0 : count,
      );
    }).toList(growable: false);
  }

  static List<DynamicsMemberStat> _buildMemberStats({
    required List<Task> tasks,
    required List<ActivityLog> periodLogs,
    required List<ProjectMemberModel> members,
    required bool Function(int epochMs) inPeriod,
  }) {
    final byId = <String?, ({String nickname, bool removed, int done, int created, int inProg, int openAssigned})>{};

    for (final m in members) {
      byId[m.id] = (
        nickname: m.displayName,
        removed: m.isRemoved,
        done: 0,
        created: 0,
        inProg: 0,
        openAssigned: 0,
      );
    }

    for (final t in tasks) {
      final st = TaskStatus.fromValue(t.status);
      if (st == TaskStatus.done && t.completedAt != null && inPeriod(t.completedAt!)) {
        final actor = t.completedByMemberId;
        final prev = byId[actor] ??
            (
              nickname: actor == null ? 'Неизвестно' : 'Бывший участник',
              removed: actor != null,
              done: 0,
              created: 0,
              inProg: 0,
              openAssigned: 0,
            );
        byId[actor] = (
          nickname: prev.nickname,
          removed: prev.removed,
          done: prev.done + 1,
          created: prev.created,
          inProg: prev.inProg,
          openAssigned: prev.openAssigned,
        );
      }
      if (inPeriod(t.createdAt)) {
        final creator = t.creatorMemberId;
        final prev = byId[creator] ??
            (
              nickname: creator == null ? 'Неизвестно' : 'Бывший участник',
              removed: creator != null,
              done: 0,
              created: 0,
              inProg: 0,
              openAssigned: 0,
            );
        byId[creator] = (
          nickname: prev.nickname,
          removed: prev.removed,
          done: prev.done,
          created: prev.created + 1,
          inProg: prev.inProg,
          openAssigned: prev.openAssigned,
        );
      }
      if (!st.isClosed && t.assigneeMemberId != null) {
        final assignee = t.assigneeMemberId;
        final prev = byId[assignee] ??
            (
              nickname: 'Бывший участник',
              removed: true,
              done: 0,
              created: 0,
              inProg: 0,
              openAssigned: 0,
            );
        byId[assignee] = (
          nickname: prev.nickname,
          removed: prev.removed,
          done: prev.done,
          created: prev.created,
          inProg: prev.inProg + (st == TaskStatus.inProgress ? 1 : 0),
          openAssigned: prev.openAssigned + 1,
        );
      }
    }

    final result = byId.entries
        .map(
          (e) => DynamicsMemberStat(
            memberId: e.key,
            nickname: e.value.nickname,
            isRemoved: e.value.removed,
            completedCount: e.value.done,
            createdCount: e.value.created,
            inProgressCount: e.value.inProg,
            openAssignedCount: e.value.openAssigned,
          ),
        )
        .toList();
    result.sort((a, b) {
      final cmp = b.completedCount.compareTo(a.completedCount);
      if (cmp != 0) return cmp;
      if (a.memberId == null) return 1;
      if (b.memberId == null) return -1;
      return a.nickname.compareTo(b.nickname);
    });
    return result;
  }

  static DynamicsPersonalRhythm _buildPersonalRhythm({
    required List<Task> tasks,
    required bool Function(int epochMs) inPeriod,
    required int coveredDays,
    required bool hasReliableCoverage,
  }) {
    final weekdayCounts = List<int>.filled(7, 0);
    var totalDone = 0;

    for (final t in tasks) {
      if (TaskStatus.fromValue(t.status) == TaskStatus.done &&
          t.completedAt != null &&
          inPeriod(t.completedAt!)) {
        totalDone++;
        final dt = DateTime.fromMillisecondsSinceEpoch(t.completedAt!);
        weekdayCounts[dt.weekday - 1]++;
      }
    }

    final safeDays = coveredDays < 1 ? 1 : coveredDays;
    final avgPerWeek = totalDone * 7.0 / safeDays;
    final perDay = totalDone / safeDays;

    int? bestWeekday;
    var bestCount = 0;
    for (var i = 0; i < 7; i++) {
      if (weekdayCounts[i] > bestCount) {
        bestCount = weekdayCounts[i];
        bestWeekday = i + 1;
      }
    }

    return DynamicsPersonalRhythm(
      avgPerWeek: avgPerWeek,
      perDay: perDay,
      mostActiveWeekday: bestWeekday,
      mostActiveWeekdayLabel:
          bestWeekday == null ? '—' : _weekdayFull[bestWeekday - 1],
      coveredDays: safeDays,
      hasReliableCoverage: hasReliableCoverage,
    );
  }

  static List<ActivityFeedDayGroup> _groupLogsByDay(
    List<ActivityLog> logs, {
    required LocalDate today,
    required Map<String, Task> liveTasksById,
    required MultiworkAccessEvaluator access,
  }) {
    final grouped = <LocalDate, List<ActivityFeedItem>>{};
    final yesterday = today.subtractDays(1);

    for (final log in logs) {
      final day = LocalDate.fromDateTime(
        DateTime.fromMillisecondsSinceEpoch(log.occurredAt),
      );
      final liveTask = liveTasksById[log.taskId];
      final item = ActivityFeedItem.fromRow(
        log,
        isTaskAccessible: liveTask != null && access.canViewTask(liveTask),
        isTaskLive: liveTask != null,
      );
      grouped.putIfAbsent(day, () => <ActivityFeedItem>[]).add(item);
    }

    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return days.map((d) {
      String header;
      if (d == today) {
        header = 'Сегодня';
      } else if (d == yesterday) {
        header = 'Вчера';
      } else {
        header = '${d.formatDayMonthRussian()} ${d.year}';
      }
      return ActivityFeedDayGroup(
        day: d,
        headerLabel: header,
        items: List<ActivityFeedItem>.unmodifiable(grouped[d]!),
      );
    }).toList(growable: false);
  }
}
