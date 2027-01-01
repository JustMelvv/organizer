import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/db/app_database.dart';

/// Immutable selection state shared across Today, List, Table, and Kanban (§2).
@immutable
class TaskSelectionState {
  /// Ordered visible IDs supplied by the active renderer after authorization,
  /// filters, sort, grouping, and collapses (excluding events where specified).
  final List<String> visibleOrderedIds;

  /// Currently selected task IDs (insertion order preserved for anchor fallback).
  final List<String> selectedOrder;

  /// Range selection anchor ID.
  final String? anchorId;

  /// Currently keyboard-focused row ID.
  final String? focusId;

  /// When `true`, the BulkTaskEditor holds a frozen snapshot of selection.
  final bool isFrozen;

  /// Most recent screen-reader announcement (e.g. `'Выбрано: 3'`).
  final String? lastAnnouncement;

  /// Monotonic counter so identical announcements still re-trigger listeners.
  final int announcementSeq;

  const TaskSelectionState({
    this.visibleOrderedIds = const <String>[],
    this.selectedOrder = const <String>[],
    this.anchorId,
    this.focusId,
    this.isFrozen = false,
    this.lastAnnouncement,
    this.announcementSeq = 0,
  });

  static const TaskSelectionState empty = TaskSelectionState();

  Set<String> get selectedIds => selectedOrder.toSet();
  int get selectedCount => selectedOrder.length;
  bool get isActive => selectedOrder.isNotEmpty;
  bool isSelected(String id) => selectedOrder.contains(id);

  bool get allVisibleSelected =>
      visibleOrderedIds.isNotEmpty &&
      visibleOrderedIds.every(selectedOrder.contains);

  /// Returns selected tasks ordered as they currently appear on screen.
  List<Task> selectedTasksInOrder(Iterable<Task> allTasks) {
    final byId = <String, Task>{for (final t in allTasks) t.id: t};
    final selected = selectedIds;
    final ordered = <Task>[];
    final seen = <String>{};
    for (final id in visibleOrderedIds) {
      if (selected.contains(id) && byId.containsKey(id) && seen.add(id)) {
        ordered.add(byId[id]!);
      }
    }
    for (final id in selectedOrder) {
      if (byId.containsKey(id) && seen.add(id)) {
        ordered.add(byId[id]!);
      }
    }
    return ordered;
  }

  TaskSelectionState copyWith({
    List<String>? visibleOrderedIds,
    List<String>? selectedOrder,
    String? anchorId,
    bool clearAnchorId = false,
    String? focusId,
    bool clearFocusId = false,
    bool? isFrozen,
    String? lastAnnouncement,
    int? announcementSeq,
  }) {
    return TaskSelectionState(
      visibleOrderedIds: visibleOrderedIds ?? this.visibleOrderedIds,
      selectedOrder: selectedOrder ?? this.selectedOrder,
      anchorId: clearAnchorId ? null : (anchorId ?? this.anchorId),
      focusId: clearFocusId ? null : (focusId ?? this.focusId),
      isFrozen: isFrozen ?? this.isFrozen,
      lastAnnouncement: lastAnnouncement ?? this.lastAnnouncement,
      announcementSeq: announcementSeq ?? this.announcementSeq,
    );
  }
}

/// View-scoped Riverpod controller implementing the §2 selection state machine.
class TaskSelectionController extends Notifier<TaskSelectionState> {
  @override
  TaskSelectionState build() => TaskSelectionState.empty;

  /// Updates the visible ordered task list from the active renderer.
  ///
  /// Deduplicates IDs and intersects the active selection with eligible visible
  /// IDs (unless frozen by an open `BulkTaskEditor`).
  void setVisibleOrderedIds(
    List<String> ids, {
    Set<String>? eligibleIds,
  }) {
    final deduped = <String>[];
    final seen = <String>{};
    for (final id in ids) {
      if (eligibleIds != null && !eligibleIds.contains(id)) continue;
      if (seen.add(id)) deduped.add(id);
    }

    if (state.isFrozen) {
      state = state.copyWith(visibleOrderedIds: deduped);
      return;
    }

    final validSet = deduped.toSet();
    final prevCount = state.selectedOrder.length;
    final surviving = state.selectedOrder.where(validSet.contains).toList();
    final reduced = surviving.length < prevCount;
    final nextAnchor =
        state.anchorId != null && validSet.contains(state.anchorId)
            ? state.anchorId
            : (surviving.isNotEmpty ? surviving.last : null);
    final nextFocus = state.focusId != null && validSet.contains(state.focusId)
        ? state.focusId
        : nextAnchor;

    if (listEquals(deduped, state.visibleOrderedIds) && !reduced) {
      return;
    }

    state = state.copyWith(
      visibleOrderedIds: deduped,
      selectedOrder: surviving,
      anchorId: nextAnchor,
      clearAnchorId: nextAnchor == null,
      focusId: nextFocus,
      clearFocusId: nextFocus == null,
      lastAnnouncement:
          reduced ? (surviving.isEmpty ? 'Выделение снято' : 'Выбрано: ${surviving.length}') : state.lastAnnouncement,
      announcementSeq: reduced ? state.announcementSeq + 1 : state.announcementSeq,
    );
  }

  /// Toggles selection of [id] and updates anchor according to §2 rules.
  void toggle(String id) {
    if (state.isFrozen) return;
    final next = List<String>.from(state.selectedOrder);
    String? nextAnchor = state.anchorId;

    if (next.contains(id)) {
      next.remove(id);
      if (nextAnchor == id) {
        // Move anchor to the most recently selected surviving ID.
        nextAnchor = next.isNotEmpty ? next.last : null;
      }
    } else {
      next.add(id);
      nextAnchor = id;
    }

    state = state.copyWith(
      selectedOrder: next,
      anchorId: nextAnchor,
      clearAnchorId: nextAnchor == null,
      focusId: id,
      lastAnnouncement: next.isEmpty ? 'Выделение снято' : 'Выбрано: ${next.length}',
      announcementSeq: state.announcementSeq + 1,
    );
  }

  /// Selects a single [id], replacing any previous selection.
  void selectOnly(String id) {
    if (state.isFrozen) return;
    state = state.copyWith(
      selectedOrder: <String>[id],
      anchorId: id,
      focusId: id,
      lastAnnouncement: 'Выбрано: 1',
      announcementSeq: state.announcementSeq + 1,
    );
  }

  /// Selects an inclusive range from anchor/focus to [toId] in visible order.
  ///
  /// When [additive] is `true` (Ctrl/Cmd+Shift+Click), merges into the current selection.
  void selectRange(String toId, {bool additive = false}) {
    if (state.isFrozen) return;
    final order = state.visibleOrderedIds;
    final toIdx = order.indexOf(toId);
    if (toIdx < 0) {
      toggle(toId);
      return;
    }

    final anchorCandidate = state.anchorId ?? state.focusId;
    final fromIdx = anchorCandidate != null ? order.indexOf(anchorCandidate) : -1;
    if (fromIdx < 0) {
      selectOnly(toId);
      return;
    }

    final start = fromIdx < toIdx ? fromIdx : toIdx;
    final end = fromIdx < toIdx ? toIdx : fromIdx;
    final rangeIds = order.sublist(start, end + 1);

    final next = additive ? List<String>.from(state.selectedOrder) : <String>[];
    for (final rid in rangeIds) {
      if (!next.contains(rid)) next.add(rid);
    }

    state = state.copyWith(
      selectedOrder: next,
      anchorId: anchorCandidate,
      focusId: toId,
      lastAnnouncement: 'Выбрано: ${next.length}',
      announcementSeq: state.announcementSeq + 1,
    );
  }

  /// Selects all visible eligible tasks (excluding [excludedIds], e.g. events).
  void selectAll({Set<String>? excludedIds}) {
    if (state.isFrozen) return;
    final eligible = excludedIds == null
        ? state.visibleOrderedIds
        : state.visibleOrderedIds
            .where((id) => !excludedIds.contains(id))
            .toList(growable: false);
    if (eligible.isEmpty) return;

    final alreadyAll = listEquals(state.selectedOrder, eligible);
    state = state.copyWith(
      selectedOrder: eligible,
      anchorId: state.anchorId ?? eligible.first,
      focusId: state.focusId ?? eligible.last,
      lastAnnouncement: alreadyAll ? state.lastAnnouncement : 'Выбрано: ${eligible.length}',
      announcementSeq: alreadyAll ? state.announcementSeq : state.announcementSeq + 1,
    );
  }

  void setFocus(String? id) {
    if (state.focusId == id) return;
    state = state.copyWith(focusId: id, clearFocusId: id == null);
  }

  /// Freezes or unfreezes selection mutations while `BulkTaskEditor` is open.
  void setFrozen(bool frozen) {
    if (state.isFrozen == frozen) return;
    state = state.copyWith(isFrozen: frozen);
  }

  /// Intersects the current selection with [allowedIds] (e.g. after permission change).
  void intersectVisible(Set<String> allowedIds) {
    final prevCount = state.selectedOrder.length;
    final surviving = state.selectedOrder.where(allowedIds.contains).toList();
    if (surviving.length == prevCount) return;

    final nextAnchor =
        state.anchorId != null && allowedIds.contains(state.anchorId)
            ? state.anchorId
            : (surviving.isNotEmpty ? surviving.last : null);
    state = state.copyWith(
      selectedOrder: surviving,
      anchorId: nextAnchor,
      clearAnchorId: nextAnchor == null,
      lastAnnouncement:
          surviving.isEmpty ? 'Выделение снято' : 'Выбрано: ${surviving.length}',
      announcementSeq: state.announcementSeq + 1,
    );
  }

  /// Clears selection, optionally restoring focus to the previous anchor.
  void clear({bool restoreFocusToAnchor = true}) {
    final hadSelection = state.isActive;
    final nextFocus = restoreFocusToAnchor ? state.anchorId : null;
    state = state.copyWith(
      selectedOrder: const <String>[],
      clearAnchorId: true,
      focusId: nextFocus,
      clearFocusId: nextFocus == null,
      isFrozen: false,
      lastAnnouncement: hadSelection ? 'Выделение снято' : state.lastAnnouncement,
      announcementSeq: hadSelection ? state.announcementSeq + 1 : state.announcementSeq,
    );
  }
}

final taskSelectionControllerProvider =
    NotifierProvider<TaskSelectionController, TaskSelectionState>(
  TaskSelectionController.new,
);
