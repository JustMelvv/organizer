import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/app_database.dart';
import '../../data/db/database_provider.dart';
import '../../data/sync/sync_providers.dart';
import '../tasks/presentation/tasks_providers.dart';
import 'multiwork_models.dart';
import 'multiwork_repository.dart';
import 'project_webdav_service.dart';

final projectWebDavServiceProvider = Provider<ProjectWebDavService>((ref) {
  return const ProjectWebDavService();
});

final multiworkRepositoryProvider = Provider<MultiworkRepository>((ref) {
  return MultiworkRepository(
    db: ref.watch(databaseProvider),
    sync: ref.watch(syncCoordinatorProvider),
    webDavService: ref.watch(projectWebDavServiceProvider),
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
