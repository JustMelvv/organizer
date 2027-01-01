import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import 'task_models.dart';

/// Russian declension for task counts (`1 задача`, `3 задачи`, `12 задач`).
String formatTasksCountRu(int count) {
  final abs = count.abs();
  final mod100 = abs % 100;
  final mod10 = abs % 10;
  if (mod100 >= 11 && mod100 <= 19) return '$count задач';
  if (mod10 == 1) return '$count задача';
  if (mod10 >= 2 && mod10 <= 4) return '$count задачи';
  return '$count задач';
}

enum MixedFieldKind { same, mixed, unavailable }

/// Observed state of a single field across a selected set of tasks (§2).
@immutable
class MixedFieldState<T> {
  final MixedFieldKind kind;
  final T? value;
  final String? unavailableReason;

  const MixedFieldState._({
    required this.kind,
    this.value,
    this.unavailableReason,
  });

  const MixedFieldState.same(T? value)
      : this._(kind: MixedFieldKind.same, value: value);

  const MixedFieldState.mixed() : this._(kind: MixedFieldKind.mixed);

  const MixedFieldState.unavailable([String? reason])
      : this._(
          kind: MixedFieldKind.unavailable,
          unavailableReason: reason,
        );

  bool get isSame => kind == MixedFieldKind.same;
  bool get isMixed => kind == MixedFieldKind.mixed;
  bool get isUnavailable => kind == MixedFieldKind.unavailable;
  bool get isEmpty => isSame && value == null;

  String displayLabel(String Function(T value) formatValue,
      {String emptyLabel = '—', String mixedLabel = 'Разные значения'}) {
    switch (kind) {
      case MixedFieldKind.mixed:
        return mixedLabel;
      case MixedFieldKind.unavailable:
        return unavailableReason ?? 'Недоступно';
      case MixedFieldKind.same:
        final v = value;
        if (v == null) return emptyLabel;
        return formatValue(v);
    }
  }

  static MixedFieldState<T> fromValues<T>(
    Iterable<T> values, {
    bool Function(T a, T b)? equals,
  }) {
    final iterator = values.iterator;
    if (!iterator.moveNext()) {
      return const MixedFieldState.unavailable();
    }
    final first = iterator.current;
    while (iterator.moveNext()) {
      final current = iterator.current;
      final same =
          equals != null ? equals(first, current) : first == current;
      if (!same) {
        return const MixedFieldState.mixed();
      }
    }
    return MixedFieldState.same(first);
  }
}

/// Tri-state control model for bulk flags and tag membership (§2).
enum TriToggleState {
  none('ни у кого'),
  some('у части'),
  all('у всех');

  final String spokenLabel;

  const TriToggleState(this.spokenLabel);

  /// Spec §2 cycle: some -> all, all -> none, none -> all.
  TriToggleState get nextOnTap {
    switch (this) {
      case TriToggleState.none:
      case TriToggleState.some:
        return TriToggleState.all;
      case TriToggleState.all:
        return TriToggleState.none;
    }
  }

  static TriToggleState fromCounts({
    required int selectedCount,
    required int totalCount,
  }) {
    if (totalCount <= 0 || selectedCount <= 0) return TriToggleState.none;
    if (selectedCount >= totalCount) return TriToggleState.all;
    return TriToggleState.some;
  }
}

@immutable
class MixedTagState {
  final String tagId;
  final String name;
  final String colorToken;
  final int selectedCount;
  final int totalCount;

  const MixedTagState({
    required this.tagId,
    required this.name,
    required this.colorToken,
    required this.selectedCount,
    required this.totalCount,
  });

  TriToggleState get state => TriToggleState.fromCounts(
        selectedCount: selectedCount,
        totalCount: totalCount,
      );

  String get spokenSummary =>
      state == TriToggleState.some
          ? 'у части, $selectedCount из $totalCount'
          : state.spokenLabel;
}

/// Proposed edit action for a single bulk field (kept separate from observed state).
enum BulkFieldEditKind { untouched, set, clear }

@immutable
class BulkFieldPatch<T> {
  final BulkFieldEditKind kind;
  final T? value;

  const BulkFieldPatch._(this.kind, [this.value]);

  const BulkFieldPatch.untouched() : this._(BulkFieldEditKind.untouched);
  const BulkFieldPatch.set(T value) : this._(BulkFieldEditKind.set, value);
  const BulkFieldPatch.clear() : this._(BulkFieldEditKind.clear);

  bool get isDirty => kind != BulkFieldEditKind.untouched;
  bool get isSet => kind == BulkFieldEditKind.set;
  bool get isClear => kind == BulkFieldEditKind.clear;
}

/// Canonical bulk editor draft separate from observed [TaskBulkSnapshot].
@immutable
class TaskBulkFieldDraft {
  final BulkFieldPatch<TaskStatus> status;
  final BulkFieldPatch<LocalDate> scheduledDate;
  final BulkFieldPatch<String> scheduledTime;
  final BulkFieldPatch<LocalDate> deadline;
  final BulkFieldPatch<String> projectId;
  final BulkFieldPatch<String> sectionId;
  final BulkFieldPatch<String> areaId;
  final BulkFieldPatch<String> assigneeMemberId;
  final BulkFieldPatch<String> linkedHabitId;
  final BulkFieldPatch<bool> isImportant;
  final BulkFieldPatch<bool> isUrgent;
  final BulkFieldPatch<bool> suppressAutoUrgent;
  final BulkFieldPatch<String> recurrenceJson;

  /// `null` = inherit global defaults, `[]` = off, `[...]` = explicit offsets.
  final BulkFieldPatch<List<int>?> reminderOffsets;

  /// Per-tag delta: `true` = attach to all, `false` = remove from all.
  final Map<String, bool> tagDeltas;

  const TaskBulkFieldDraft({
    this.status = const BulkFieldPatch.untouched(),
    this.scheduledDate = const BulkFieldPatch.untouched(),
    this.scheduledTime = const BulkFieldPatch.untouched(),
    this.deadline = const BulkFieldPatch.untouched(),
    this.projectId = const BulkFieldPatch.untouched(),
    this.sectionId = const BulkFieldPatch.untouched(),
    this.areaId = const BulkFieldPatch.untouched(),
    this.assigneeMemberId = const BulkFieldPatch.untouched(),
    this.linkedHabitId = const BulkFieldPatch.untouched(),
    this.isImportant = const BulkFieldPatch.untouched(),
    this.isUrgent = const BulkFieldPatch.untouched(),
    this.suppressAutoUrgent = const BulkFieldPatch.untouched(),
    this.recurrenceJson = const BulkFieldPatch.untouched(),
    this.reminderOffsets = const BulkFieldPatch.untouched(),
    this.tagDeltas = const <String, bool>{},
  });

  static const TaskBulkFieldDraft empty = TaskBulkFieldDraft();

  bool get hasChanges =>
      status.isDirty ||
      scheduledDate.isDirty ||
      scheduledTime.isDirty ||
      deadline.isDirty ||
      projectId.isDirty ||
      sectionId.isDirty ||
      areaId.isDirty ||
      assigneeMemberId.isDirty ||
      linkedHabitId.isDirty ||
      isImportant.isDirty ||
      isUrgent.isDirty ||
      suppressAutoUrgent.isDirty ||
      recurrenceJson.isDirty ||
      reminderOffsets.isDirty ||
      tagDeltas.isNotEmpty;

  Set<String> get touchedFieldKeys => <String>{
        if (status.isDirty) 'status',
        if (scheduledDate.isDirty) 'scheduledDate',
        if (scheduledTime.isDirty) 'scheduledTime',
        if (deadline.isDirty) 'deadline',
        if (projectId.isDirty) 'projectId',
        if (sectionId.isDirty) 'sectionId',
        if (areaId.isDirty) 'areaId',
        if (assigneeMemberId.isDirty) 'assigneeMemberId',
        if (linkedHabitId.isDirty) 'linkedHabitId',
        if (isImportant.isDirty) 'isImportant',
        if (isUrgent.isDirty) 'isUrgent',
        if (suppressAutoUrgent.isDirty) 'suppressAutoUrgent',
        if (recurrenceJson.isDirty) 'recurrenceJson',
        if (reminderOffsets.isDirty) 'reminderOffsetsJson',
        if (tagDeltas.isNotEmpty) 'tags',
      };

  TaskBulkFieldDraft copyWith({
    BulkFieldPatch<TaskStatus>? status,
    BulkFieldPatch<LocalDate>? scheduledDate,
    BulkFieldPatch<String>? scheduledTime,
    BulkFieldPatch<LocalDate>? deadline,
    BulkFieldPatch<String>? projectId,
    BulkFieldPatch<String>? sectionId,
    BulkFieldPatch<String>? areaId,
    BulkFieldPatch<String>? assigneeMemberId,
    BulkFieldPatch<String>? linkedHabitId,
    BulkFieldPatch<bool>? isImportant,
    BulkFieldPatch<bool>? isUrgent,
    BulkFieldPatch<bool>? suppressAutoUrgent,
    BulkFieldPatch<String>? recurrenceJson,
    BulkFieldPatch<List<int>?>? reminderOffsets,
    Map<String, bool>? tagDeltas,
  }) {
    return TaskBulkFieldDraft(
      status: status ?? this.status,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      deadline: deadline ?? this.deadline,
      projectId: projectId ?? this.projectId,
      sectionId: sectionId ?? this.sectionId,
      areaId: areaId ?? this.areaId,
      assigneeMemberId: assigneeMemberId ?? this.assigneeMemberId,
      linkedHabitId: linkedHabitId ?? this.linkedHabitId,
      isImportant: isImportant ?? this.isImportant,
      isUrgent: isUrgent ?? this.isUrgent,
      suppressAutoUrgent: suppressAutoUrgent ?? this.suppressAutoUrgent,
      recurrenceJson: recurrenceJson ?? this.recurrenceJson,
      reminderOffsets: reminderOffsets ?? this.reminderOffsets,
      tagDeltas: tagDeltas ?? this.tagDeltas,
    );
  }
}

/// Frozen snapshot of selected tasks for mixed-value display and conflict checks.
@immutable
class TaskBulkSnapshot {
  final List<Task> tasks;
  final Map<String, int> expectedUpdatedAtByTaskId;
  final MixedFieldState<TaskStatus> status;
  final MixedFieldState<LocalDate?> scheduledDate;
  final MixedFieldState<String?> scheduledTime;
  final MixedFieldState<LocalDate?> deadline;
  final MixedFieldState<String?> projectId;
  final MixedFieldState<String?> sectionId;
  final MixedFieldState<String?> areaId;
  final MixedFieldState<String?> assigneeMemberId;
  final MixedFieldState<String?> creatorMemberId;
  final MixedFieldState<String?> completedByMemberId;
  final MixedFieldState<String?> linkedHabitId;
  final MixedFieldState<bool> isImportant;
  final MixedFieldState<bool> isUrgent;
  final MixedFieldState<bool> suppressAutoUrgent;
  final MixedFieldState<bool> isEffectiveUrgent;
  final MixedFieldState<String?> recurrenceJson;
  final MixedFieldState<List<int>?> reminderOffsets;
  final MixedFieldState<int?> createdAt;
  final MixedFieldState<int?> completedAt;
  final bool allClosed;
  final List<MixedTagState> tags;

  const TaskBulkSnapshot({
    required this.tasks,
    required this.expectedUpdatedAtByTaskId,
    required this.status,
    required this.scheduledDate,
    required this.scheduledTime,
    required this.deadline,
    required this.projectId,
    required this.sectionId,
    required this.areaId,
    required this.assigneeMemberId,
    required this.creatorMemberId,
    required this.completedByMemberId,
    required this.linkedHabitId,
    required this.isImportant,
    required this.isUrgent,
    required this.suppressAutoUrgent,
    required this.isEffectiveUrgent,
    required this.recurrenceJson,
    required this.reminderOffsets,
    required this.createdAt,
    required this.completedAt,
    required this.allClosed,
    required this.tags,
  });

  int get count => tasks.length;

  /// Effective single project ID when all tasks belong to the same project.
  String? get singleProjectId =>
      projectId.isSame ? projectId.value : null;

  bool get hasAnyTagDifferences =>
      tags.any((t) => t.state == TriToggleState.some);

  TriToggleState get importantTriState => TriToggleState.fromCounts(
        selectedCount: tasks.where((t) => t.isImportant).length,
        totalCount: tasks.length,
      );

  TriToggleState get urgentTriState => TriToggleState.fromCounts(
        selectedCount: tasks.where((t) => t.isUrgent).length,
        totalCount: tasks.length,
      );

  static TaskBulkSnapshot fromTasks(
    List<Task> tasks, {
    required List<Tag> allTags,
    required Map<String, Set<String>> tagIdsByTask,
    required LocalDate today,
    required int autoUrgentDays,
  }) {
    final revisions = <String, int>{
      for (final t in tasks) t.id: t.updatedAt,
    };

    final total = tasks.length;
    final tagStates = <MixedTagState>[
      for (final tag in allTags)
        MixedTagState(
          tagId: tag.id,
          name: tag.name,
          colorToken: tag.colorToken,
          selectedCount: tasks
              .where((t) => (tagIdsByTask[t.id] ?? const <String>{}).contains(tag.id))
              .length,
          totalCount: total,
        ),
    ];

    bool listEqualsNullable(List<int>? a, List<int>? b) {
      if (a == null && b == null) return true;
      if (a == null || b == null) return false;
      return listEquals(a, b);
    }

    return TaskBulkSnapshot(
      tasks: List<Task>.unmodifiable(tasks),
      expectedUpdatedAtByTaskId: Map<String, int>.unmodifiable(revisions),
      status: MixedFieldState.fromValues(
        tasks.map((t) => TaskStatus.fromValue(t.status)),
      ),
      scheduledDate: MixedFieldState.fromValues(
        tasks.map((t) => LocalDate.tryParse(t.scheduledDate)),
      ),
      scheduledTime: MixedFieldState.fromValues(
        tasks.map((t) => t.scheduledTime),
      ),
      deadline: MixedFieldState.fromValues(
        tasks.map((t) => LocalDate.tryParse(t.deadline)),
      ),
      projectId: MixedFieldState.fromValues(tasks.map((t) => t.projectId)),
      sectionId: MixedFieldState.fromValues(tasks.map((t) => t.sectionId)),
      areaId: MixedFieldState.fromValues(tasks.map((t) => t.areaId)),
      assigneeMemberId:
          MixedFieldState.fromValues(tasks.map((t) => t.assigneeMemberId)),
      creatorMemberId:
          MixedFieldState.fromValues(tasks.map((t) => t.creatorMemberId)),
      completedByMemberId:
          MixedFieldState.fromValues(tasks.map((t) => t.completedByMemberId)),
      linkedHabitId:
          MixedFieldState.fromValues(tasks.map((t) => t.linkedHabitId)),
      isImportant: MixedFieldState.fromValues(tasks.map((t) => t.isImportant)),
      isUrgent: MixedFieldState.fromValues(tasks.map((t) => t.isUrgent)),
      suppressAutoUrgent:
          MixedFieldState.fromValues(tasks.map((t) => t.suppressAutoUrgent)),
      isEffectiveUrgent: MixedFieldState.fromValues(
        tasks.map(
          (t) => TaskUrgencyHelper.isEffectiveUrgent(
            t,
            today,
            thresholdDays: autoUrgentDays,
          ),
        ),
      ),
      recurrenceJson: MixedFieldState.fromValues(
        tasks.map((t) {
          final r = RecurrenceRule.tryParse(t.recurrenceJson);
          return r?.toJsonString();
        }),
      ),
      reminderOffsets: MixedFieldState.fromValues<List<int>?>(
        tasks.map((t) => TaskReminderHelper.parseOffsets(t.reminderOffsetsJson)),
        equals: listEqualsNullable,
      ),
      createdAt: MixedFieldState.fromValues(tasks.map((t) => t.createdAt)),
      completedAt: MixedFieldState.fromValues(tasks.map((t) => t.completedAt)),
      allClosed: tasks.isNotEmpty &&
          tasks.every((t) => TaskStatus.fromValue(t.status).isClosed),
      tags: List<MixedTagState>.unmodifiable(tagStates),
    );
  }
}

/// Persisted store for "Больше не показывать" flags per bulk field (§2).
///
/// Backed by the local-only `local_prefs` Drift table so `ui_prefs_provider.dart`
/// stays untouched.
class MixedOverwritePrefsNotifier extends Notifier<Set<String>> {
  static const String storageKey = 'bulk_overwrite_suppressed_fields';

  @override
  Set<String> build() {
    _hydrate();
    return const <String>{};
  }

  Future<void> _hydrate() async {
    final db = ref.read(databaseProvider);
    final row = await (db.select(db.localPrefs)
          ..where((p) => p.key.equals(storageKey)))
        .getSingleOrNull();
    if (row == null) return;
    try {
      final decoded = jsonDecode(row.valueJson);
      if (decoded is List) {
        state = <String>{
          for (final item in decoded)
            if (item is String && item.isNotEmpty) item,
        };
      }
    } on FormatException {
      // Ignore malformed stored value.
    }
  }

  bool isSuppressed(String fieldKey) => state.contains(fieldKey);

  Future<void> suppress(String fieldKey) async {
    final next = <String>{...state, fieldKey};
    state = next;
    await _persist(next);
  }

  Future<void> resetAll() async {
    state = const <String>{};
    await _persist(const <String>{});
  }

  Future<void> _persist(Set<String> values) async {
    final db = ref.read(databaseProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    final list = values.toList()..sort();
    await db.into(db.localPrefs).insertOnConflictUpdate(
          LocalPrefsCompanion.insert(
            key: storageKey,
            valueJson: jsonEncode(list),
            updatedAt: now,
          ),
        );
  }
}

final mixedOverwritePrefsProvider =
    NotifierProvider<MixedOverwritePrefsNotifier, Set<String>>(
  MixedOverwritePrefsNotifier.new,
);
