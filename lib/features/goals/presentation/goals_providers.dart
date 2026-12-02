import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/state/ui_prefs_provider.dart';
import '../../../core/date/local_date.dart';
import '../../../data/db/app_database.dart';
import '../../../data/db/database_provider.dart';
import '../../../data/sync/sync_providers.dart';
import '../data/goal_repository.dart';
import '../domain/goal_models.dart';

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
  );
});

final goalsProvider = StreamProvider<List<Goal>>((ref) {
  return ref.watch(goalRepositoryProvider).watchGoals();
});

final deletedGoalsProvider = StreamProvider<List<Goal>>((ref) {
  return ref.watch(goalRepositoryProvider).watchDeletedGoals();
});

final reviewsProvider = StreamProvider<List<Review>>((ref) {
  return ref.watch(goalRepositoryProvider).watchReviews();
});

final entityLinksProvider = StreamProvider<List<EntityLink>>((ref) {
  return ref.watch(goalRepositoryProvider).watchEntityLinks();
});

enum GoalScreenMode {
  goals('Цели'),
  reviews('Ревью');

  final String label;
  const GoalScreenMode(this.label);
}

class GoalScreenModeNotifier extends Notifier<GoalScreenMode> {
  @override
  GoalScreenMode build() => ref.read(initialUiPrefsProvider).goalScreenMode;

  void setMode(GoalScreenMode mode) {
    state = mode;
    ref.read(uiPrefsProvider.notifier).setGoalMode(mode);
  }
}

final goalScreenModeProvider =
    NotifierProvider<GoalScreenModeNotifier, GoalScreenMode>(
  GoalScreenModeNotifier.new,
);

class SelectedGoalAreaFilterNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(initialUiPrefsProvider).selectedGoalAreaFilter;

  void select(String? areaId) {
    state = areaId;
    ref.read(uiPrefsProvider.notifier).setGoalAreaFilter(areaId);
  }
}

final selectedGoalAreaFilterProvider =
    NotifierProvider<SelectedGoalAreaFilterNotifier, String?>(
  SelectedGoalAreaFilterNotifier.new,
);

class SelectedGoalHorizonFilterNotifier extends Notifier<GoalHorizon?> {
  @override
  GoalHorizon? build() =>
      ref.read(initialUiPrefsProvider).selectedGoalHorizonFilter;

  void select(GoalHorizon? horizon) {
    state = horizon;
    ref.read(uiPrefsProvider.notifier).setGoalHorizonFilter(horizon);
  }
}

final selectedGoalHorizonFilterProvider =
    NotifierProvider<SelectedGoalHorizonFilterNotifier, GoalHorizon?>(
  SelectedGoalHorizonFilterNotifier.new,
);

class ShowClosedGoalsNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(initialUiPrefsProvider).showClosedGoals;

  void toggle() => set(!state);
  void set(bool value) {
    state = value;
    ref.read(uiPrefsProvider.notifier).setShowClosedGoals(value);
  }
}

final showClosedGoalsProvider =
    NotifierProvider<ShowClosedGoalsNotifier, bool>(
  ShowClosedGoalsNotifier.new,
);

class SelectedGoalIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? goalId) => state = goalId;
}

final selectedGoalIdProvider =
    NotifierProvider<SelectedGoalIdNotifier, String?>(
  SelectedGoalIdNotifier.new,
);

class SelectedReviewTypeNotifier extends Notifier<ReviewType> {
  @override
  ReviewType build() => ReviewType.weekly;

  void setType(ReviewType type) => state = type;
}

final selectedReviewTypeProvider =
    NotifierProvider<SelectedReviewTypeNotifier, ReviewType>(
  SelectedReviewTypeNotifier.new,
);

class SelectedReviewAnchorNotifier extends Notifier<LocalDate> {
  @override
  LocalDate build() => LocalDate.today();

  void shift(ReviewType type, int delta) {
    state = GoalPeriodHelper.shiftReviewAnchor(type, state, delta);
  }

  void resetToToday() => state = LocalDate.today();
  void setAnchor(LocalDate date) => state = date;
}

final selectedReviewAnchorProvider =
    NotifierProvider<SelectedReviewAnchorNotifier, LocalDate>(
  SelectedReviewAnchorNotifier.new,
);
