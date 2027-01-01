import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../data/db/app_database.dart';
import '../../data/sync/webdav_client.dart';
import 'multiwork_crypto.dart';

/// Six granular Multiwork member permissions (§5).
@immutable
class MultiworkPermissions {
  final bool canViewOthers;
  final bool canCreate;
  final bool canEdit;
  final bool canDelete;
  final bool canAssign;
  final bool canManageSections;

  const MultiworkPermissions({
    this.canViewOthers = false,
    this.canCreate = false,
    this.canEdit = false,
    this.canDelete = false,
    this.canAssign = false,
    this.canManageSections = false,
  });

  /// Spec §5 default for a newly added member: all six switches off.
  const MultiworkPermissions.restricted() : this();

  const MultiworkPermissions.owner()
      : this(
          canViewOthers: true,
          canCreate: true,
          canEdit: true,
          canDelete: true,
          canAssign: true,
          canManageSections: true,
        );

  static const List<({String key, String label})> descriptors =
      <({String key, String label})>[
    (key: 'canViewOthers', label: 'Видит чужие задачи'),
    (key: 'canCreate', label: 'Создаёт'),
    (key: 'canEdit', label: 'Редактирует'),
    (key: 'canDelete', label: 'Удаляет'),
    (key: 'canAssign', label: 'Назначает исполнителя'),
    (key: 'canManageSections', label: 'Управляет секциями'),
  ];

  int get grantedCount =>
      (canViewOthers ? 1 : 0) +
      (canCreate ? 1 : 0) +
      (canEdit ? 1 : 0) +
      (canDelete ? 1 : 0) +
      (canAssign ? 1 : 0) +
      (canManageSections ? 1 : 0);

  List<String> get allowedNames => <String>[
        if (canViewOthers) 'Видит чужие задачи',
        if (canCreate) 'Создаёт',
        if (canEdit) 'Редактирует',
        if (canDelete) 'Удаляет',
        if (canAssign) 'Назначает исполнителя',
        if (canManageSections) 'Управляет секциями',
      ];

  List<String> get deniedNames => <String>[
        if (!canViewOthers) 'Видит чужие задачи',
        if (!canCreate) 'Создаёт',
        if (!canEdit) 'Редактирует',
        if (!canDelete) 'Удаляет',
        if (!canAssign) 'Назначает исполнителя',
        if (!canManageSections) 'Управляет секциями',
      ];

  String summaryShort() => '$grantedCount/6';
  String summaryRu() => '$grantedCount из 6';

  MultiworkPermissions copyWith({
    bool? canViewOthers,
    bool? canCreate,
    bool? canEdit,
    bool? canDelete,
    bool? canAssign,
    bool? canManageSections,
  }) {
    return MultiworkPermissions(
      canViewOthers: canViewOthers ?? this.canViewOthers,
      canCreate: canCreate ?? this.canCreate,
      canEdit: canEdit ?? this.canEdit,
      canDelete: canDelete ?? this.canDelete,
      canAssign: canAssign ?? this.canAssign,
      canManageSections: canManageSections ?? this.canManageSections,
    );
  }

  Map<String, bool> toJson() => <String, bool>{
        'canViewOthers': canViewOthers,
        'canCreate': canCreate,
        'canEdit': canEdit,
        'canDelete': canDelete,
        'canAssign': canAssign,
        'canManageSections': canManageSections,
      };

  static MultiworkPermissions fromJson(Map<String, dynamic>? json) {
    if (json == null) return const MultiworkPermissions.restricted();
    return MultiworkPermissions(
      canViewOthers: json['canViewOthers'] == true,
      canCreate: json['canCreate'] == true,
      canEdit: json['canEdit'] == true,
      canDelete: json['canDelete'] == true,
      canAssign: json['canAssign'] == true,
      canManageSections: json['canManageSections'] == true,
    );
  }

  factory MultiworkPermissions.fromMemberRow(ProjectMember row) {
    if (row.isOwner) return const MultiworkPermissions.owner();
    return MultiworkPermissions(
      canViewOthers: row.canViewOthers,
      canCreate: row.canCreate,
      canEdit: row.canEdit,
      canDelete: row.canDelete,
      canAssign: row.canAssign,
      canManageSections: row.canManageSections,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MultiworkPermissions &&
          canViewOthers == other.canViewOthers &&
          canCreate == other.canCreate &&
          canEdit == other.canEdit &&
          canDelete == other.canDelete &&
          canAssign == other.canAssign &&
          canManageSections == other.canManageSections;

  @override
  int get hashCode => Object.hash(
        canViewOthers,
        canCreate,
        canEdit,
        canDelete,
        canAssign,
        canManageSections,
      );
}

/// Effective member record for a Multiwork project.
@immutable
class ProjectMemberModel {
  final String id;
  final String projectId;
  final String nickname;
  final bool isOwner;
  final MultiworkPermissions permissions;
  final int inviteVersion;
  final bool isRemoved;
  final int createdAt;
  final int updatedAt;

  const ProjectMemberModel({
    required this.id,
    required this.projectId,
    required this.nickname,
    required this.isOwner,
    required this.permissions,
    this.inviteVersion = 1,
    this.isRemoved = false,
    required this.createdAt,
    required this.updatedAt,
  });

  String get roleLabel => isOwner ? 'Владелец' : 'Участник';
  String get displayName => isRemoved ? 'Бывший участник' : nickname;

  factory ProjectMemberModel.fromRow(ProjectMember row) => ProjectMemberModel(
        id: row.id,
        projectId: row.projectId,
        nickname: row.nickname,
        isOwner: row.isOwner,
        permissions: MultiworkPermissions.fromMemberRow(row),
        inviteVersion: row.inviteVersion,
        isRemoved: row.isRemoved,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );
}

/// Isolated per-project WebDAV configuration (§5).
@immutable
class ProjectWebDavConfigModel {
  final String projectId;
  final WebDavProviderPreset preset;
  final String url;
  final String username;
  final String password;
  final String remoteFolder;
  final bool? lastTestOk;
  final String? lastTestMessage;
  final int? lastTestedAt;
  final int updatedAt;

  const ProjectWebDavConfigModel({
    required this.projectId,
    this.preset = WebDavProviderPreset.custom,
    this.url = '',
    this.username = '',
    this.password = '',
    required this.remoteFolder,
    this.lastTestOk,
    this.lastTestMessage,
    this.lastTestedAt,
    required this.updatedAt,
  });

  /// Canonical isolated folder path derived strictly from immutable [projectId].
  static String folderForProject(String projectId) =>
      'OrganizerProjects/$projectId';

  static String displayFolderForProject(String projectId) =>
      'OrganizerProjects/$projectId/';

  bool get isComplete =>
      url.trim().isNotEmpty &&
      username.trim().isNotEmpty &&
      password.isNotEmpty;

  String get displayHost {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return url.trim();
    if (uri.hasPort &&
        !((uri.scheme == 'https' && uri.port == 443) ||
            (uri.scheme == 'http' && uri.port == 80))) {
      return '${uri.host}:${uri.port}';
    }
    return uri.host;
  }

  WebDavConfig toScopedWebDavConfig() => WebDavConfig(
        baseUrl: url.trim(),
        username: username.trim(),
        password: password,
        remoteRoot: remoteFolder,
      );

  factory ProjectWebDavConfigModel.fromRow(ProjectWebDavConfig row) {
    final preset = WebDavProviderPreset.values.firstWhere(
      (p) => p.name == row.preset,
      orElse: () => WebDavProviderPreset.custom,
    );
    return ProjectWebDavConfigModel(
      projectId: row.projectId,
      preset: preset,
      url: row.url,
      username: row.username,
      password: row.password,
      remoteFolder: row.remoteFolder.isNotEmpty
          ? row.remoteFolder
          : folderForProject(row.projectId),
      lastTestOk: row.lastTestOk,
      lastTestMessage: row.lastTestMessage,
      lastTestedAt: row.lastTestedAt,
      updatedAt: row.updatedAt,
    );
  }

  @override
  String toString() =>
      'ProjectWebDavConfigModel(projectId: $projectId, host: $displayHost, folder: $remoteFolder)';
}

/// Evaluates effective permissions for the current user inside a project (§5).
///
/// Solo projects grant full access unconditionally.
@immutable
class MultiworkAccessEvaluator {
  final bool isMultiwork;
  final bool isOwner;
  final String? currentMemberId;
  final String? currentNickname;
  final MultiworkPermissions permissions;
  final bool isRevoked;

  const MultiworkAccessEvaluator({
    required this.isMultiwork,
    required this.isOwner,
    this.currentMemberId,
    this.currentNickname,
    required this.permissions,
    this.isRevoked = false,
  });

  /// Full unrestricted access for personal (solo) projects.
  const MultiworkAccessEvaluator.solo()
      : isMultiwork = false,
        isOwner = true,
        currentMemberId = null,
        currentNickname = null,
        permissions = const MultiworkPermissions.owner(),
        isRevoked = false;

  bool get canViewOthers => !isMultiwork || (!isRevoked && (isOwner || permissions.canViewOthers));
  bool get canCreate => !isMultiwork || (!isRevoked && (isOwner || permissions.canCreate));
  bool get canEdit => !isMultiwork || (!isRevoked && (isOwner || permissions.canEdit));
  bool get canDelete => !isMultiwork || (!isRevoked && (isOwner || permissions.canDelete));
  bool get canAssign => !isMultiwork || (!isRevoked && (isOwner || permissions.canAssign));
  bool get canManageSections => !isMultiwork || (!isRevoked && (isOwner || permissions.canManageSections));
  bool get canManageTeam => isMultiwork && isOwner && !isRevoked;

  bool canViewTask(Task task) {
    if (!isMultiwork) return true;
    if (isRevoked) return false;
    if (isOwner || permissions.canViewOthers) return true;
    final me = currentMemberId;
    if (me == null || me.isEmpty) return false;
    return task.creatorMemberId == me || task.assigneeMemberId == me;
  }

  List<Task> filterVisibleTasks(Iterable<Task> tasks) {
    if (!isMultiwork) return tasks.toList(growable: false);
    return tasks.where(canViewTask).toList(growable: false);
  }

  static String denialReasonRu(String permissionLabel) =>
      'Нет права «$permissionLabel»';

  factory MultiworkAccessEvaluator.forProject({
    required Project? project,
    required List<ProjectMemberModel> members,
  }) {
    if (project == null || !project.isMultiwork) {
      return const MultiworkAccessEvaluator.solo();
    }
    final selfId = project.currentMemberId ?? project.ownerMemberId;
    final self = members.cast<ProjectMemberModel?>().firstWhere(
          (m) => m != null && m.id == selfId,
          orElse: () => null,
        );
    final isOwner = (self != null && self.isOwner) ||
        (selfId != null && selfId == project.ownerMemberId);
    if (self != null && self.isRemoved) {
      return MultiworkAccessEvaluator(
        isMultiwork: true,
        isOwner: false,
        currentMemberId: self.id,
        currentNickname: self.nickname,
        permissions: const MultiworkPermissions.restricted(),
        isRevoked: true,
      );
    }
    final perms = isOwner
        ? const MultiworkPermissions.owner()
        : (self?.permissions ?? const MultiworkPermissions.restricted());
    return MultiworkAccessEvaluator(
      isMultiwork: true,
      isOwner: isOwner,
      currentMemberId: self?.id ?? selfId,
      currentNickname: self?.nickname ?? project.currentMemberNickname,
      permissions: perms,
    );
  }
}

/// Safe preview DTO shown before joining a project (§5).
///
/// Explicitly omits raw passwords, credentials, and invite tokens.
@immutable
class MultiworkInvitePreview {
  final String projectId;
  final String projectName;
  final String memberId;
  final String nickname;
  final bool isOwner;
  final MultiworkPermissions permissions;
  final String webDavHost;
  final WebDavProviderPreset preset;
  final int version;
  final DateTime? expiresAt;

  const MultiworkInvitePreview({
    required this.projectId,
    required this.projectName,
    required this.memberId,
    required this.nickname,
    this.isOwner = false,
    required this.permissions,
    required this.webDavHost,
    required this.preset,
    required this.version,
    this.expiresAt,
  });

  String get roleLabel => isOwner ? 'Владелец' : 'Участник';
}

/// Full decoded invite payload used internally when connecting a project.
/// Never pass this DTO to tooltips, logs, snackbars, or analytics.
class MultiworkInvitePayload {
  final MultiworkInvitePreview preview;
  final String webDavUrl;
  final String webDavUsername;
  final String webDavPassword;
  final String remoteFolder;

  const MultiworkInvitePayload({
    required this.preview,
    required this.webDavUrl,
    required this.webDavUsername,
    required this.webDavPassword,
    required this.remoteFolder,
  });

  @override
  String toString() =>
      'MultiworkInvitePayload(project: ${preview.projectName}, member: ${preview.nickname}, host: ${preview.webDavHost})';
}

enum InviteDecodeErrorKind {
  empty,
  corrupted,
  unsupportedVersion,
  expired,
}

class InviteDecodeResult {
  final MultiworkInvitePayload? payload;
  final InviteDecodeErrorKind? errorKind;
  final String? errorMessageRu;

  const InviteDecodeResult._({
    this.payload,
    this.errorKind,
    this.errorMessageRu,
  });

  const InviteDecodeResult.success(MultiworkInvitePayload p)
      : this._(payload: p);

  const InviteDecodeResult.failure(
    InviteDecodeErrorKind kind,
    String messageRu,
  ) : this._(errorKind: kind, errorMessageRu: messageRu);

  bool get isSuccess => payload != null;
  MultiworkInvitePreview? get preview => payload?.preview;
}

/// Pure-Dart authenticated encrypted invite code encoder/decoder (`ORG1:...`).
abstract final class MultiworkInviteCodec {
  static const String prefix = 'ORG1:';
  static const int currentVersion = 1;
  // Built-in default envelope key enabling offline validation + tamper detection
  // without leaking plaintext JSON in clipboard strings.
  static final Uint8List _defaultMasterKey = PureDartCrypto.sha256(
    utf8.encode('personal_os.multiwork.invite.envelope.v1'),
  );

  static String encode({
    required String projectId,
    required String projectName,
    required String memberId,
    required String nickname,
    required MultiworkPermissions permissions,
    required ProjectWebDavConfigModel webDavConfig,
    int inviteVersion = 1,
    Duration ttl = const Duration(days: 30),
    DateTime? now,
    List<int>? customKey,
  }) {
    final issuedAt = (now ?? DateTime.now()).toUtc();
    final expiresAt = issuedAt.add(ttl);
    final payloadMap = <String, Object?>{
      'v': currentVersion,
      'iv': inviteVersion,
      'pid': projectId,
      'pname': projectName,
      'mid': memberId,
      'nick': nickname,
      'perms': permissions.toJson(),
      'wd': <String, Object?>{
        'preset': webDavConfig.preset.name,
        'url': webDavConfig.url.trim(),
        'user': webDavConfig.username.trim(),
        'pass': webDavConfig.password,
        'folder': ProjectWebDavConfigModel.folderForProject(projectId),
      },
      'iat': issuedAt.millisecondsSinceEpoch,
      'exp': expiresAt.millisecondsSinceEpoch,
    };
    final jsonBytes = utf8.encode(jsonEncode(payloadMap));
    final key = customKey ?? _defaultMasterKey;
    final sealed = PureDartCrypto.seal(
      plaintext: jsonBytes,
      masterKey: key,
      versionByte: currentVersion,
    );
    return '$prefix${base64Url.encode(sealed)}';
  }

  static InviteDecodeResult decode(
    String rawInput, {
    DateTime? now,
    List<int>? customKey,
  }) {
    final cleaned = rawInput.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.empty,
        'Вставьте код приглашения',
      );
    }

    // Detect unsupported version prefixes like ORG2:...
    final colonIdx = cleaned.indexOf(':');
    if (colonIdx > 0) {
      final header = cleaned.substring(0, colonIdx + 1);
      if (header != prefix && RegExp(r'^ORG\d+:$').hasMatch(header)) {
        return const InviteDecodeResult.failure(
          InviteDecodeErrorKind.unsupportedVersion,
          'Обновите Organizer, чтобы открыть код',
        );
      }
    }

    if (!cleaned.startsWith(prefix)) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    Uint8List bytes;
    try {
      bytes = base64Url.decode(base64Url.normalize(cleaned.substring(prefix.length)));
    } on FormatException {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    if (bytes.isEmpty) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }
    if (bytes[0] > currentVersion) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.unsupportedVersion,
        'Обновите Organizer, чтобы открыть код',
      );
    }

    final key = customKey ?? _defaultMasterKey;
    final opened = PureDartCrypto.open(packet: bytes, masterKey: key);
    if (opened == null) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    Map<String, dynamic> map;
    try {
      final decoded = jsonDecode(utf8.decode(opened.plaintext));
      if (decoded is! Map<String, dynamic>) {
        return const InviteDecodeResult.failure(
          InviteDecodeErrorKind.corrupted,
          'Код повреждён',
        );
      }
      map = decoded;
    } on FormatException {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    final version = (map['v'] as num?)?.toInt() ?? 0;
    if (version > currentVersion) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.unsupportedVersion,
        'Обновите Organizer, чтобы открыть код',
      );
    }

    final expMs = (map['exp'] as num?)?.toInt();
    final expiresAt = expMs != null
        ? DateTime.fromMillisecondsSinceEpoch(expMs, isUtc: true)
        : null;
    final currentTime = (now ?? DateTime.now()).toUtc();
    if (expiresAt != null && currentTime.isAfter(expiresAt)) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.expired,
        'Срок действия кода истёк',
      );
    }

    final projectId = map['pid'] as String?;
    final projectName = map['pname'] as String?;
    final memberId = map['mid'] as String?;
    final nickname = map['nick'] as String?;
    final wd = map['wd'];
    if (projectId == null ||
        projectId.isEmpty ||
        projectName == null ||
        projectName.isEmpty ||
        memberId == null ||
        memberId.isEmpty ||
        nickname == null ||
        nickname.isEmpty ||
        wd is! Map<String, dynamic>) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    final wdUrl = (wd['url'] as String?)?.trim() ?? '';
    final wdUser = (wd['user'] as String?)?.trim() ?? '';
    final wdPass = (wd['pass'] as String?) ?? '';
    final wdFolder = (wd['folder'] as String?)?.trim().isNotEmpty == true
        ? (wd['folder'] as String).trim()
        : ProjectWebDavConfigModel.folderForProject(projectId);
    final presetName = wd['preset'] as String?;
    final preset = WebDavProviderPreset.values.firstWhere(
      (p) => p.name == presetName,
      orElse: () => WebDavProviderPreset.custom,
    );

    if (wdUrl.isEmpty) {
      return const InviteDecodeResult.failure(
        InviteDecodeErrorKind.corrupted,
        'Код повреждён',
      );
    }

    final uri = Uri.tryParse(wdUrl);
    final hostDisplay = (uri != null && uri.host.isNotEmpty)
        ? (uri.hasPort &&
                !((uri.scheme == 'https' && uri.port == 443) ||
                    (uri.scheme == 'http' && uri.port == 80))
            ? '${uri.host}:${uri.port}'
            : uri.host)
        : wdUrl;

    final perms = MultiworkPermissions.fromJson(
      map['perms'] is Map<String, dynamic>
          ? map['perms'] as Map<String, dynamic>
          : null,
    );

    final preview = MultiworkInvitePreview(
      projectId: projectId,
      projectName: projectName,
      memberId: memberId,
      nickname: nickname,
      permissions: perms,
      webDavHost: hostDisplay,
      preset: preset,
      version: (map['iv'] as num?)?.toInt() ?? 1,
      expiresAt: expiresAt,
    );

    return InviteDecodeResult.success(
      MultiworkInvitePayload(
        preview: preview,
        webDavUrl: wdUrl,
        webDavUsername: wdUser,
        webDavPassword: wdPass,
        remoteFolder: wdFolder,
      ),
    );
  }
}

/// Result of testing a scoped Multiwork project WebDAV folder.
@immutable
class ProjectWebDavTestResult {
  final bool ok;
  final int? statusCode;
  final String messageRu;

  const ProjectWebDavTestResult({
    required this.ok,
    this.statusCode,
    required this.messageRu,
  });
}

/// Snapshot of a project's team settings and roster.
@immutable
class ProjectTeamState {
  final bool isMultiwork;
  final bool isOwner;
  final String? currentMemberId;
  final String? currentNickname;
  final List<ProjectMemberModel> members;
  final ProjectWebDavConfigModel? webDavConfig;
  final MultiworkAccessEvaluator access;

  const ProjectTeamState({
    required this.isMultiwork,
    required this.isOwner,
    this.currentMemberId,
    this.currentNickname,
    required this.members,
    this.webDavConfig,
    required this.access,
  });
}
