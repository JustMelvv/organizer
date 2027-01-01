import 'package:flutter/foundation.dart';

import '../../core/date/local_date.dart';
import '../../data/db/app_database.dart';

/// Time window options for Dynamics (§6).
enum DynamicsPeriod {
  days7('7 дн', 7),
  days30('30 дн', 30),
  days90('90 дн', 90),
  all('Всё', null);

  final String label;
  final int? days;

  const DynamicsPeriod(this.label, this.days);
}

enum DynamicsScopeKind { project, area }

@immutable
class DynamicsScopeKey {
  final DynamicsScopeKind kind;
  final String scopeId;

  const DynamicsScopeKey({
    required this.kind,
    required this.scopeId,
  });

  const DynamicsScopeKey.project(String id)
      : this(kind: DynamicsScopeKind.project, scopeId: id);

  const DynamicsScopeKey.area(String id)
      : this(kind: DynamicsScopeKind.area, scopeId: id);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DynamicsScopeKey &&
          kind == other.kind &&
          scopeId == other.scopeId;

  @override
  int get hashCode => Object.hash(kind, scopeId);
}

/// Activity feed action categories (`all` resets type filter only).
enum DynamicsActionFilter {
  all(null, 'Все'),
  created('created', 'Создано'),
  completed('completed', 'Выполнено'),
  updated('updated', 'Изменено'),
  deleted('deleted', 'Удалено');

  final String? value;
  final String label;

  const DynamicsActionFilter(this.value, this.label);
}

@immutable
class DynamicsKpis {
  /// `round(100 * D / (D + A))`, or `null` when denominator is zero.
  final int? progressPercent;
  final int completedCount;
  final int activeCount;
  final int changesCount;
  final bool changesIsLowerBound;
  final LocalDate? coverageStartDate;
  final String? coverageNote;

  const DynamicsKpis({
    required this.progressPercent,
    required this.completedCount,
    required this.activeCount,
    required this.changesCount,
    this.changesIsLowerBound = false,
    this.coverageStartDate,
    this.coverageNote,
  });

  String get progressText =>
      progressPercent == null ? '—' : '$progressPercent%';

  String get changesText =>
      changesIsLowerBound ? '≥$changesCount' : '$changesCount';
}

@immutable
class DynamicsTrendBucket {
  final LocalDate start;
  final LocalDate end;
  final String label;
  final int createdCount;
  final int completedCount;
  final int? progressPercent;
  final bool hasCoverage;

  const DynamicsTrendBucket({
    required this.start,
    required this.end,
    required this.label,
    required this.createdCount,
    required this.completedCount,
    required this.progressPercent,
    this.hasCoverage = true,
  });
}

@immutable
class DynamicsBreakdownRow {
  final String id;
  final String label;
  final String? projectQualifier;
  final int doneCount;
  final int activeCount;

  const DynamicsBreakdownRow({
    required this.id,
    required this.label,
    this.projectQualifier,
    required this.doneCount,
    required this.activeCount,
  });

  int get totalCount => doneCount + activeCount;
  int get percent => totalCount == 0 ? 0 : ((doneCount * 100) / totalCount).round();
}

@immutable
class DynamicsMemberStat {
  final String? memberId;
  final String nickname;
  final bool isRemoved;
  final int completedCount;
  final int createdCount;
  final int inProgressCount;
  final int openAssignedCount;

  const DynamicsMemberStat({
    required this.memberId,
    required this.nickname,
    this.isRemoved = false,
    required this.completedCount,
    required this.createdCount,
    required this.inProgressCount,
    required this.openAssignedCount,
  });

  /// `completed / (completed + openAssigned)`, or `null` if denominator is 0.
  int? get closurePercent {
    final denom = completedCount + openAssignedCount;
    if (denom == 0) return null;
    return ((completedCount * 100) / denom).round();
  }
}

@immutable
class DynamicsPersonalRhythm {
  final double avgPerWeek;
  final double perDay;
  final int? mostActiveWeekday; // 1 = Monday .. 7 = Sunday
  final String mostActiveWeekdayLabel;
  final int coveredDays;
  final bool hasReliableCoverage;

  const DynamicsPersonalRhythm({
    required this.avgPerWeek,
    required this.perDay,
    required this.mostActiveWeekday,
    required this.mostActiveWeekdayLabel,
    required this.coveredDays,
    required this.hasReliableCoverage,
  });
}

@immutable
class DynamicsActorOption {
  final String id;
  final String nickname;
  final bool isRemoved;

  const DynamicsActorOption({
    required this.id,
    required this.nickname,
    this.isRemoved = false,
  });
}

@immutable
class ActivityFeedItem {
  final String id;
  final String taskId;
  final String taskTitle;
  final String? actorMemberId;
  final String? actorNickname;
  final String actionType;
  final String summaryRu;
  final int occurredAt;
  final String logicalChangeId;
  final bool isTaskAccessible;
  final bool isTaskLive;

  const ActivityFeedItem({
    required this.id,
    required this.taskId,
    required this.taskTitle,
    required this.actorMemberId,
    required this.actorNickname,
    required this.actionType,
    required this.summaryRu,
    required this.occurredAt,
    required this.logicalChangeId,
    required this.isTaskAccessible,
    required this.isTaskLive,
  });

  factory ActivityFeedItem.fromRow(
    ActivityLog row, {
    required bool isTaskAccessible,
    required bool isTaskLive,
  }) =>
      ActivityFeedItem(
        id: row.id,
        taskId: row.taskId,
        taskTitle: row.taskTitle,
        actorMemberId: row.actorMemberId,
        actorNickname: row.actorNickname,
        actionType: row.actionType,
        summaryRu: row.summaryRu,
        occurredAt: row.occurredAt,
        logicalChangeId: row.logicalChangeId,
        isTaskAccessible: isTaskAccessible,
        isTaskLive: isTaskLive,
      );
}

@immutable
class ActivityFeedDayGroup {
  final LocalDate day;
  final String headerLabel;
  final List<ActivityFeedItem> items;

  const ActivityFeedDayGroup({
    required this.day,
    required this.headerLabel,
    required this.items,
  });
}

@immutable
class ScopeDynamicsData {
  static const int maxDisplayActivityItems = 500;

  final DynamicsScopeKey scopeKey;
  final String scopeTitle;
  final bool isMultiwork;
  final DynamicsPeriod period;
  final LocalDate periodStart;
  final LocalDate periodEnd;
  final DynamicsKpis kpis;
  final List<DynamicsTrendBucket> trendBuckets;
  final List<DynamicsBreakdownRow> sectionBreakdown;
  final List<DynamicsBreakdownRow> statusBreakdown;
  final List<DynamicsMemberStat> memberStats;
  final DynamicsPersonalRhythm? personalRhythm;
  final List<DynamicsActorOption> actors;
  final List<ActivityFeedDayGroup> activityGroups;
  final int activityTotalCount;
  final bool hasAnyTasksInScope;

  const ScopeDynamicsData({
    required this.scopeKey,
    required this.scopeTitle,
    required this.isMultiwork,
    required this.period,
    required this.periodStart,
    required this.periodEnd,
    required this.kpis,
    required this.trendBuckets,
    required this.sectionBreakdown,
    required this.statusBreakdown,
    required this.memberStats,
    required this.personalRhythm,
    required this.actors,
    required this.activityGroups,
    required this.activityTotalCount,
    required this.hasAnyTasksInScope,
  });

  List<ActivityFeedItem> filterFeed({
    String? actorId,
    DynamicsActionFilter actionFilter = DynamicsActionFilter.all,
  }) {
    final flat = activityGroups.expand((g) => g.items);
    return flat.where((item) {
      if (actorId != null && actorId.isNotEmpty) {
        if (actorId == '__unknown__') {
          if (item.actorMemberId != null && item.actorMemberId!.isNotEmpty) {
            return false;
          }
        } else if (item.actorMemberId != actorId) {
          return false;
        }
      }
      if (actionFilter.value != null && item.actionType != actionFilter.value) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }
}
