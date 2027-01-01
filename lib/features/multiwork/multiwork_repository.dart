import 'package:drift/drift.dart';

import '../../core/utils/uuid_v7.dart';
import '../../data/db/app_database.dart';
import '../../data/sync/sync_coordinator.dart';
import '../../data/sync/sync_event.dart';
import '../../data/sync/webdav_client.dart';
import 'multiwork_models.dart';
import 'project_webdav_service.dart';

class MultiworkOperationException implements Exception {
  final String messageRu;
  const MultiworkOperationException(this.messageRu);

  @override
  String toString() => messageRu;
}

class JoinProjectResult {
  final String projectId;
  final bool alreadyConnected;
  final String messageRu;

  const JoinProjectResult({
    required this.projectId,
    this.alreadyConnected = false,
    required this.messageRu,
  });
}

/// Repository managing Multiwork team projects, member rosters, permissions,
/// invite codes, and isolated per-project WebDAV configurations (§5).
class MultiworkRepository {
  final AppDatabase db;
  final SyncCoordinator sync;
  final ProjectWebDavService webDavService;
  final void Function(String projectId)? onProjectChanged;

  const MultiworkRepository({
    required this.db,
    required this.sync,
    this.webDavService = const ProjectWebDavService(),
    this.onProjectChanged,
  });

  // --- Reactive streams ---

  Stream<List<ProjectMemberModel>> watchProjectMembers(String projectId) {
    return (db.select(db.projectMembers)
          ..where((m) => m.projectId.equals(projectId))
          ..orderBy([(m) => OrderingTerm.desc(m.isOwner), (m) => OrderingTerm.asc(m.createdAt)]))
        .watch()
        .map((rows) => rows.map(ProjectMemberModel.fromRow).toList(growable: false));
  }

  Stream<List<ProjectMemberModel>> watchAllMembers() {
    return db.select(db.projectMembers).watch().map(
          (rows) => rows.map(ProjectMemberModel.fromRow).toList(growable: false),
        );
  }

  Stream<ProjectWebDavConfigModel?> watchWebDavConfig(String projectId) {
    return (db.select(db.projectWebDavConfigs)
          ..where((c) => c.projectId.equals(projectId)))
        .watchSingleOrNull()
        .map((row) => row == null ? null : ProjectWebDavConfigModel.fromRow(row));
  }

  Future<List<ProjectMemberModel>> getProjectMembers(String projectId) async {
    final rows = await (db.select(db.projectMembers)
          ..where((m) => m.projectId.equals(projectId))
          ..orderBy([(m) => OrderingTerm.desc(m.isOwner), (m) => OrderingTerm.asc(m.createdAt)]))
        .get();
    return rows.map(ProjectMemberModel.fromRow).toList(growable: false);
  }

  Future<ProjectWebDavConfigModel?> getWebDavConfig(String projectId) async {
    final row = await (db.select(db.projectWebDavConfigs)
          ..where((c) => c.projectId.equals(projectId)))
        .getSingleOrNull();
    return row == null ? null : ProjectWebDavConfigModel.fromRow(row);
  }

  // --- Team lifecycle ---

  static String? validateNickname(
    String raw, {
    List<ProjectMemberModel> existingMembers = const <ProjectMemberModel>[],
    String? excludeMemberId,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Введите никнейм';
    if (RegExp(r'[\x00-\x1F\x7F]').hasMatch(trimmed)) {
      return 'Никнейм не должен содержать управляющие символы';
    }
    final lower = trimmed.toLowerCase();
    final duplicate = existingMembers.any(
      (m) =>
          !m.isRemoved &&
          m.id != excludeMemberId &&
          m.nickname.trim().toLowerCase() == lower,
    );
    if (duplicate) return 'Участник с таким никнеймом уже есть';
    return null;
  }

  /// Enables Multiwork for an existing local project, creating the owner record
  /// and reserving the isolated `OrganizerProjects/<projectId>/` folder.
  Future<ProjectMemberModel> enableMultiwork({
    required String projectId,
    required String ownerNickname,
    ProjectWebDavConfigModel? webDavConfig,
  }) async {
    final nickError = validateNickname(ownerNickname);
    if (nickError != null) throw MultiworkOperationException(nickError);

    final project = await (db.select(db.projects)
          ..where((p) => p.id.equals(projectId) & p.deletedAt.isNull()))
        .getSingleOrNull();
    if (project == null) {
      throw const MultiworkOperationException('Проект не найден');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final ownerId = project.ownerMemberId ?? UuidV7.generate();
    final cleanNick = ownerNickname.trim();

    await db.transaction(() async {
      final existingOwner = await (db.select(db.projectMembers)
            ..where((m) => m.id.equals(ownerId)))
          .getSingleOrNull();
      if (existingOwner == null) {
        await db.into(db.projectMembers).insert(
              ProjectMembersCompanion.insert(
                id: ownerId,
                projectId: projectId,
                nickname: cleanNick,
                isOwner: const Value(true),
                canViewOthers: const Value(true),
                canCreate: const Value(true),
                canEdit: const Value(true),
                canDelete: const Value(true),
                canAssign: const Value(true),
                canManageSections: const Value(true),
                inviteVersion: const Value(1),
                isRemoved: const Value(false),
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        await (db.update(db.projectMembers)
              ..where((m) => m.id.equals(ownerId)))
            .write(
          ProjectMembersCompanion(
            nickname: Value(cleanNick),
            isOwner: const Value(true),
            isRemoved: const Value(false),
            updatedAt: Value(now),
          ),
        );
      }

      if (webDavConfig != null) {
        await _upsertWebDavConfig(webDavConfig, now: now);
      } else {
        final existingDav = await (db.select(db.projectWebDavConfigs)
              ..where((c) => c.projectId.equals(projectId)))
            .getSingleOrNull();
        if (existingDav == null) {
          await db.into(db.projectWebDavConfigs).insert(
                ProjectWebDavConfigsCompanion.insert(
                  projectId: projectId,
                  remoteFolder:
                      ProjectWebDavConfigModel.folderForProject(projectId),
                  updatedAt: now,
                ),
              );
        }
      }
    });

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: projectId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'isMultiwork': true,
        'ownerMemberId': ownerId,
        'currentMemberId': ownerId,
        'currentMemberNickname': cleanNick,
        'updatedAt': now,
      },
    );

    final row = await (db.select(db.projectMembers)
          ..where((m) => m.id.equals(ownerId)))
        .getSingle();
    return ProjectMemberModel.fromRow(row);
  }

  /// Disables active Multiwork locally without deleting remote data.
  Future<void> disableMultiwork(String projectId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: projectId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'isMultiwork': false,
        'updatedAt': now,
      },
    );
  }

  /// Updates the current member's display nickname without changing member ID.
  Future<void> updateCurrentNickname({
    required String projectId,
    required String memberId,
    required String nickname,
  }) async {
    final members = await getProjectMembers(projectId);
    final err = validateNickname(
      nickname,
      existingMembers: members,
      excludeMemberId: memberId,
    );
    if (err != null) throw MultiworkOperationException(err);

    final clean = nickname.trim();
    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.projectMembers)..where((m) => m.id.equals(memberId)))
        .write(
      ProjectMembersCompanion(
        nickname: Value(clean),
        updatedAt: Value(now),
      ),
    );
    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: projectId,
      op: SyncOp.patch,
      fields: <String, Object?>{
        'currentMemberNickname': clean,
        'updatedAt': now,
      },
    );
  }

  /// Returns `true` when [project] is a Multiwork project and the current user
  /// is a regular member (not the owner).
  static bool isNonOwnerMember(Project project) {
    if (!project.isMultiwork) return false;
    final ownerId = project.ownerMemberId;
    final currentId = project.currentMemberId;
    if (ownerId == null || currentId == null) return false;
    return currentId != ownerId;
  }

  /// Removes a Multiwork project and all of its records from this device ONLY.
  ///
  /// Deliberately bypasses [SyncCoordinator] so no deletion event is ever sent
  /// to personal sync or the project's shared WebDAV server — the project stays
  /// intact for the owner and other members.
  Future<void> removeProjectLocally(String projectId) async {
    await db.transaction(() async {
      final taskRows = await (db.select(db.tasks)
            ..where((t) => t.projectId.equals(projectId)))
          .get();
      final taskIds = taskRows.map((t) => t.id).toList(growable: false);
      if (taskIds.isNotEmpty) {
        await (db.delete(db.subtasks)..where((s) => s.taskId.isIn(taskIds))).go();
        await (db.delete(db.taskTags)..where((tt) => tt.taskId.isIn(taskIds))).go();
        await (db.delete(db.tasks)..where((t) => t.id.isIn(taskIds))).go();
      }
      await (db.delete(db.sections)..where((s) => s.projectId.equals(projectId))).go();
      await (db.delete(db.activityLogs)
            ..where((l) => l.scopeProjectId.equals(projectId)))
          .go();
      await (db.delete(db.projectMembers)
            ..where((m) => m.projectId.equals(projectId)))
          .go();
      await (db.delete(db.projectWebDavConfigs)
            ..where((c) => c.projectId.equals(projectId)))
          .go();
      await (db.delete(db.projects)..where((p) => p.id.equals(projectId))).go();
    });
  }

  /// Saves isolated per-project WebDAV settings (never touches personal WebDAV).
  Future<ProjectWebDavConfigModel> saveWebDavConfig({
    required String projectId,
    required WebDavProviderPreset preset,
    required String url,
    required String username,
    required String password,
    bool? lastTestOk,
    String? lastTestMessage,
    int? lastTestedAt,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final model = ProjectWebDavConfigModel(
      projectId: projectId,
      preset: preset,
      url: url.trim(),
      username: username.trim(),
      password: password,
      remoteFolder: ProjectWebDavConfigModel.folderForProject(projectId),
      lastTestOk: lastTestOk,
      lastTestMessage: lastTestMessage,
      lastTestedAt: lastTestedAt,
      updatedAt: now,
    );
    await _upsertWebDavConfig(model, now: now);
    onProjectChanged?.call(projectId);
    return model;
  }

  Future<void> _upsertWebDavConfig(
    ProjectWebDavConfigModel config, {
    required int now,
  }) async {
    await db.into(db.projectWebDavConfigs).insertOnConflictUpdate(
          ProjectWebDavConfigsCompanion.insert(
            projectId: config.projectId,
            preset: Value(config.preset.name),
            url: Value(config.url.trim()),
            username: Value(config.username.trim()),
            password: Value(config.password),
            remoteFolder: ProjectWebDavConfigModel.folderForProject(
              config.projectId,
            ),
            lastTestOk: Value(config.lastTestOk),
            lastTestMessage: Value(config.lastTestMessage),
            lastTestedAt: Value(config.lastTestedAt),
            updatedAt: now,
          ),
        );
  }

  /// Tests scoped WebDAV access and persists the result on the project config.
  Future<ProjectWebDavTestResult> testWebDavConfig(
    ProjectWebDavConfigModel config, {
    bool ensureFolder = true,
  }) async {
    final result = await webDavService.testConnection(
      config,
      ensureFolder: ensureFolder,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.projectWebDavConfigs)
          ..where((c) => c.projectId.equals(config.projectId)))
        .write(
      ProjectWebDavConfigsCompanion(
        lastTestOk: Value(result.ok),
        lastTestMessage: Value(result.messageRu),
        lastTestedAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    return result;
  }

  /// Adds a new member with restricted default permissions (all 6 off per §5).
  Future<ProjectMemberModel> addMember({
    required String projectId,
    required String nickname,
    MultiworkPermissions permissions = const MultiworkPermissions.restricted(),
  }) async {
    final existing = await getProjectMembers(projectId);
    final err = validateNickname(nickname, existingMembers: existing);
    if (err != null) throw MultiworkOperationException(err);

    final id = UuidV7.generate();
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanNick = nickname.trim();

    await db.into(db.projectMembers).insert(
          ProjectMembersCompanion.insert(
            id: id,
            projectId: projectId,
            nickname: cleanNick,
            isOwner: const Value(false),
            canViewOthers: Value(permissions.canViewOthers),
            canCreate: Value(permissions.canCreate),
            canEdit: Value(permissions.canEdit),
            canDelete: Value(permissions.canDelete),
            canAssign: Value(permissions.canAssign),
            canManageSections: Value(permissions.canManageSections),
            inviteVersion: const Value(1),
            isRemoved: const Value(false),
            createdAt: now,
            updatedAt: now,
          ),
        );

    final row = await (db.select(db.projectMembers)
          ..where((m) => m.id.equals(id)))
        .getSingle();
    onProjectChanged?.call(projectId);
    return ProjectMemberModel.fromRow(row);
  }

  /// Updates a member's permissions and optionally nickname.
  Future<void> updateMemberPermissions({
    required String memberId,
    required MultiworkPermissions permissions,
    String? nickname,
  }) async {
    final existing = await (db.select(db.projectMembers)
          ..where((m) => m.id.equals(memberId)))
        .getSingleOrNull();
    if (existing == null) {
      throw const MultiworkOperationException('Участник не найден');
    }
    if (existing.isOwner) {
      throw const MultiworkOperationException(
        'Права владельца нельзя ограничить',
      );
    }

    String nextNick = existing.nickname;
    if (nickname != null) {
      final roster = await getProjectMembers(existing.projectId);
      final err = validateNickname(
        nickname,
        existingMembers: roster,
        excludeMemberId: memberId,
      );
      if (err != null) throw MultiworkOperationException(err);
      nextNick = nickname.trim();
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.projectMembers)..where((m) => m.id.equals(memberId)))
        .write(
      ProjectMembersCompanion(
        nickname: Value(nextNick),
        canViewOthers: Value(permissions.canViewOthers),
        canCreate: Value(permissions.canCreate),
        canEdit: Value(permissions.canEdit),
        canDelete: Value(permissions.canDelete),
        canAssign: Value(permissions.canAssign),
        canManageSections: Value(permissions.canManageSections),
        updatedAt: Value(now),
      ),
    );
    onProjectChanged?.call(existing.projectId);
  }

  /// Marks a member as removed (revoking access and invites while preserving
  /// historical attribution) and clears active assignments if requested.
  Future<void> removeMember({
    required String projectId,
    required String memberId,
    bool unassignOpenTasks = true,
  }) async {
    final existing = await (db.select(db.projectMembers)
          ..where((m) => m.id.equals(memberId)))
        .getSingleOrNull();
    if (existing == null) return;
    if (existing.isOwner) {
      throw const MultiworkOperationException(
        'Нельзя удалить владельца проекта',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    await (db.update(db.projectMembers)..where((m) => m.id.equals(memberId)))
        .write(
      ProjectMembersCompanion(
        isRemoved: const Value(true),
        inviteVersion: Value(existing.inviteVersion + 1),
        canViewOthers: const Value(false),
        canCreate: const Value(false),
        canEdit: const Value(false),
        canDelete: const Value(false),
        canAssign: const Value(false),
        canManageSections: const Value(false),
        updatedAt: Value(now),
      ),
    );

    if (unassignOpenTasks) {
      final assignedTasks = await (db.select(db.tasks)
            ..where(
              (t) =>
                  t.projectId.equals(projectId) &
                  t.deletedAt.isNull() &
                  t.assigneeMemberId.equals(memberId),
            ))
          .get();
      final openSpecs = <MutationSpec>[
        for (final t in assignedTasks)
          if (t.status != 'done' && t.status != 'cancelled')
            MutationSpec(
              module: SyncModule.tasks,
              entityType: SyncEntityType.task,
              entityId: t.id,
              op: SyncOp.patch,
              fields: <String, Object?>{
                'assigneeMemberId': null,
                'updatedAt': now,
              },
            ),
      ];
      if (openSpecs.isNotEmpty) {
        await sync.mutateBatch(openSpecs);
      }
    }
    onProjectChanged?.call(projectId);
  }

  /// Generates an authenticated encrypted invite code for a saved member.
  Future<String> generateInviteCode({
    required String projectId,
    required String memberId,
    Duration ttl = const Duration(days: 30),
  }) async {
    final project = await (db.select(db.projects)
          ..where((p) => p.id.equals(projectId) & p.deletedAt.isNull()))
        .getSingleOrNull();
    if (project == null) {
      throw const MultiworkOperationException('Проект не найден');
    }
    final member = await (db.select(db.projectMembers)
          ..where((m) => m.id.equals(memberId)))
        .getSingleOrNull();
    if (member == null || member.isRemoved) {
      throw const MultiworkOperationException('Участник недоступен');
    }
    final dav = await getWebDavConfig(projectId);
    if (dav == null || !dav.isComplete) {
      throw const MultiworkOperationException(
        'Сначала настройте и проверьте WebDAV проекта',
      );
    }
    return MultiworkInviteCodec.encode(
      projectId: project.id,
      projectName: project.name,
      memberId: member.id,
      nickname: member.nickname,
      permissions: MultiworkPermissions.fromMemberRow(member),
      webDavConfig: dav,
      inviteVersion: member.inviteVersion,
      ttl: ttl,
    );
  }

  InviteDecodeResult decodeInviteCode(String rawCode) {
    return MultiworkInviteCodec.decode(rawCode);
  }

  /// Connects a project from a verified invite payload after scoped WebDAV check.
  Future<JoinProjectResult> joinProjectByInvite(
    MultiworkInvitePayload payload, {
    bool verifyRemoteAccess = true,
  }) async {
    final preview = payload.preview;
    final existingProject = await (db.select(db.projects)
          ..where((p) => p.id.equals(preview.projectId) & p.deletedAt.isNull()))
        .getSingleOrNull();

    if (existingProject != null && existingProject.isMultiwork) {
      if (existingProject.currentMemberId == preview.memberId) {
        return JoinProjectResult(
          projectId: existingProject.id,
          alreadyConnected: true,
          messageRu: 'Проект уже подключён',
        );
      }
      throw const MultiworkOperationException(
        'Запросите новый код у владельца',
      );
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final davModel = ProjectWebDavConfigModel(
      projectId: preview.projectId,
      preset: preview.preset,
      url: payload.webDavUrl,
      username: payload.webDavUsername,
      password: payload.webDavPassword,
      remoteFolder: payload.remoteFolder,
      updatedAt: now,
    );

    if (verifyRemoteAccess) {
      final testResult = await webDavService.testConnection(
        davModel,
        ensureFolder: false,
      );
      if (!testResult.ok) {
        throw MultiworkOperationException(testResult.messageRu);
      }
    }

    await db.transaction(() async {
      await _upsertWebDavConfig(
        ProjectWebDavConfigModel(
          projectId: preview.projectId,
          preset: preview.preset,
          url: payload.webDavUrl,
          username: payload.webDavUsername,
          password: payload.webDavPassword,
          remoteFolder: payload.remoteFolder,
          lastTestOk: verifyRemoteAccess ? true : null,
          lastTestMessage: verifyRemoteAccess ? 'Доступ есть' : null,
          lastTestedAt: verifyRemoteAccess ? now : null,
          updatedAt: now,
        ),
        now: now,
      );

      await db.into(db.projectMembers).insertOnConflictUpdate(
            ProjectMembersCompanion.insert(
              id: preview.memberId,
              projectId: preview.projectId,
              nickname: preview.nickname,
              isOwner: Value(preview.isOwner),
              canViewOthers: Value(preview.permissions.canViewOthers),
              canCreate: Value(preview.permissions.canCreate),
              canEdit: Value(preview.permissions.canEdit),
              canDelete: Value(preview.permissions.canDelete),
              canAssign: Value(preview.permissions.canAssign),
              canManageSections: Value(preview.permissions.canManageSections),
              inviteVersion: Value(preview.version),
              isRemoved: const Value(false),
              createdAt: now,
              updatedAt: now,
            ),
          );
    });

    await sync.mutate(
      module: SyncModule.tasks,
      entityType: SyncEntityType.project,
      entityId: preview.projectId,
      op: SyncOp.upsert,
      fields: <String, Object?>{
        'name': preview.projectName,
        'colorToken': existingProject?.colorToken ?? 'indigo',
        'status': 'active',
        'sortOrder': existingProject?.sortOrder ?? 'V',
        'isMultiwork': true,
        'currentMemberId': preview.memberId,
        'currentMemberNickname': preview.nickname,
        'createdAt': existingProject?.createdAt ?? now,
        'updatedAt': now,
        'deletedAt': null,
      },
    );

    onProjectChanged?.call(preview.projectId);
    return JoinProjectResult(
      projectId: preview.projectId,
      messageRu: 'Проект подключён',
    );
  }
}
