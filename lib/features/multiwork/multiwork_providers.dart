import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/sync_providers.dart';
import '../tasks/presentation/tasks_providers.dart';
import 'multiwork_models.dart';
import 'multiwork_repository.dart';
import 'project_notification_service.dart';
import 'project_notification_settings.dart';
import 'project_sync_service.dart';
import 'project_webdav_service.dart';

export 'project_notification_service.dart'
    show
        ProjectEventNotification,
        ProjectNotificationEvaluator,
        ProjectNotificationEventKind,
        ProjectNotificationFormatter,
        ProjectNotificationSink;
export 'project_notification_settings.dart'
    show ProjectNotificationSettings, ProjectNotificationSettingsStore;
export 'project_sync_service.dart'
    show ProjectSyncCoordinator, ProjectSyncStatusSnapshot;

/// Riverpod notifier holding the live aggregate Multiwork project sync status.
class ProjectSyncStatusNotifier extends Notifier<ProjectSyncStatusSnapshot> {
  @override
  ProjectSyncStatusSnapshot build() => const ProjectSyncStatusSnapshot();

  void update(ProjectSyncStatusSnapshot snapshot) {
    state = snapshot;
  }
}

final projectSyncStatusProvider =
    NotifierProvider<ProjectSyncStatusNotifier, ProjectSyncStatusSnapshot>(
  ProjectSyncStatusNotifier.new,
);

final projectNotificationSettingsStoreProvider =
    Provider<ProjectNotificationSettingsStore>((ref) {
  return ProjectNotificationSettingsStore(ref.watch(databaseProvider));
});

final projectNotificationSettingsProvider =
    StreamProvider.family<ProjectNotificationSettings, String>(
        (ref, projectId) {
  return ref.watch(projectNotificationSettingsStoreProvider).watch(projectId);
});

final projectNotificationSinkProvider = Provider<ProjectNotificationSink>((ref) {
  return defaultProjectNotificationSink;
});

/// Auto-started isolated Multiwork WebDAV CRDT sync coordinator.
final projectSyncCoordinatorProvider = Provider<ProjectSyncCoordinator>((ref) {
  final db = ref.watch(databaseProvider);
  final sync = ref.watch(syncCoordinatorProvider);
  final webDavService = ref.watch(projectWebDavServiceProvider);
  final statusNotifier = ref.read(projectSyncStatusProvider.notifier);
  final notifStore = ref.watch(projectNotificationSettingsStoreProvider);
  final notifSink = ref.watch(projectNotificationSinkProvider);

  final coordinator = ProjectSyncCoordinator(
    db: db,
    sync: sync,
    webDavService: webDavService,
    onStatusChanged: statusNotifier.update,
    notificationSettingsStore: notifStore,
    notificationSink: notifSink,
  );
  coordinator.start();
  ref.onDispose(() {
    coordinator.dispose();
  });
  return coordinator;
});

final projectWebDavServiceProvider = Provider<ProjectWebDavService>((ref) {
  return const ProjectWebDavService();
});

final multiworkRepositoryProvider = Provider<MultiworkRepository>((ref) {
  return MultiworkRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
    webDavService: ref.watch(projectWebDavServiceProvider),
    onProjectChanged: (_) {
      ref.read(projectSyncCoordinatorProvider).notifyProjectDataChanged();
    },
  );
});

final allProjectMembersProvider =
    StreamProvider<List<ProjectMemberModel>>((ref) {
  return ref.watch(multiworkRepositoryProvider).watchAllMembers();
});

final projectMembersProvider =
    StreamProvider.family<List<ProjectMemberModel>, String>((ref, projectId) {
  return ref.watch(multiworkRepositoryProvider).watchProjectMembers(projectId);
});

final projectWebDavConfigProvider =
    StreamProvider.family<ProjectWebDavConfigModel?, String>((ref, projectId) {
  return ref.watch(multiworkRepositoryProvider).watchWebDavConfig(projectId);
});

/// Effective access evaluator for any project ID (solo projects grant full access).
final projectAccessEvaluatorProvider =
    Provider.family<MultiworkAccessEvaluator, String?>((ref, projectId) {
  if (projectId == null || projectId.isEmpty) {
    return const MultiworkAccessEvaluator.solo();
  }
  final projects =
      ref.watch(projectsProvider).asData?.value ?? const <Project>[];
  Project? project;
  for (final p in projects) {
    if (p.id == projectId) {
      project = p;
      break;
    }
  }
  if (project == null || !project.isMultiwork) {
    return const MultiworkAccessEvaluator.solo();
  }
  final members = ref.watch(projectMembersProvider(projectId)).asData?.value ??
      const <ProjectMemberModel>[];
  return MultiworkAccessEvaluator.forProject(
    project: project,
    members: members,
  );
});

final projectTeamStateProvider =
    Provider.family<ProjectTeamState, String>((ref, projectId) {
  final projects =
      ref.watch(projectsProvider).asData?.value ?? const <Project>[];
  Project? project;
  for (final p in projects) {
    if (p.id == projectId) {
      project = p;
      break;
    }
  }
  final members = ref.watch(projectMembersProvider(projectId)).asData?.value ??
      const <ProjectMemberModel>[];
  final dav = ref.watch(projectWebDavConfigProvider(projectId)).asData?.value;
  final access = MultiworkAccessEvaluator.forProject(
    project: project,
    members: members,
  );
  return ProjectTeamState(
    isMultiwork: project?.isMultiwork ?? false,
    isOwner: access.isOwner,
    currentMemberId: access.currentMemberId,
    currentNickname: access.currentNickname,
    members: members,
    webDavConfig: dav,
    access: access,
  );
});

/// Authorized AND project-filtered tasks for a project scope (§4 & §5).
final authorizedFilteredProjectTasksProvider =
    Provider.family<List<Task>, String>((ref, projectId) {
  final access = ref.watch(projectAccessEvaluatorProvider(projectId));
  final filtered = ref.watch(filteredProjectTasksProvider(projectId));
  return access.filterVisibleTasks(filtered);
});
