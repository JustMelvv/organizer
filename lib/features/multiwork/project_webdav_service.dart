import 'dart:io';

import '../../data/sync/webdav_client.dart';
import 'multiwork_models.dart';

/// Isolated WebDAV client scoped strictly to `OrganizerProjects/<projectId>/`.
///
/// Never mutates or references personal WebDAV preferences or `OrganizerSync`.
class ProjectWebDavService {
  const ProjectWebDavService();

  /// Validates and tests scoped access to `OrganizerProjects/<projectId>/`.
  Future<ProjectWebDavTestResult> testConnection(
    ProjectWebDavConfigModel config, {
    bool ensureFolder = true,
  }) async {
    final trimmedUrl = config.url.trim();
    if (trimmedUrl.isEmpty) {
      return const ProjectWebDavTestResult(
        ok: false,
        messageRu: 'Укажите URL сервера WebDAV',
      );
    }
    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        uri.host.isEmpty) {
      return const ProjectWebDavTestResult(
        ok: false,
        messageRu: 'Некорректный URL сервера WebDAV',
      );
    }
    if (config.username.trim().isEmpty || config.password.isEmpty) {
      return const ProjectWebDavTestResult(
        ok: false,
        messageRu: 'Проверьте логин и пароль',
      );
    }

    final scopedFolder =
        ProjectWebDavConfigModel.folderForProject(config.projectId);
    final client = WebDavClient(
      WebDavConfig(
        baseUrl: trimmedUrl,
        username: config.username.trim(),
        password: config.password,
        remoteRoot: scopedFolder,
      ),
    )..openSession();

    try {
      // 1. Check authentication & server reachability.
      final baseCheck = await client.testConnection();
      if (!baseCheck.ok) {
        if (baseCheck.statusCode == 401 || baseCheck.statusCode == 403) {
          return ProjectWebDavTestResult(
            ok: false,
            statusCode: baseCheck.statusCode,
            messageRu: 'Проверьте логин и пароль',
          );
        }
        return ProjectWebDavTestResult(
          ok: false,
          statusCode: baseCheck.statusCode,
          messageRu: 'Сервер не отвечает',
        );
      }

      // 2. Verify actual access to OrganizerProjects/<projectId>/ folder.
      if (ensureFolder) {
        await client.ensureDirectory('');
      }
      await client.listDirectory('');

      return const ProjectWebDavTestResult(
        ok: true,
        statusCode: 200,
        messageRu: 'Доступ есть',
      );
    } on WebDavException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        return ProjectWebDavTestResult(
          ok: false,
          statusCode: e.statusCode,
          messageRu: 'Нет доступа к папке проекта',
        );
      }
      return ProjectWebDavTestResult(
        ok: false,
        statusCode: e.statusCode,
        messageRu: 'Сервер не отвечает',
      );
    } on SocketException {
      return const ProjectWebDavTestResult(
        ok: false,
        messageRu: 'Сервер не отвечает',
      );
    } catch (_) {
      return const ProjectWebDavTestResult(
        ok: false,
        messageRu: 'Сервер не отвечает',
      );
    } finally {
      client.closeSession();
    }
  }

  /// Creates a scoped [WebDavClient] restricted to `OrganizerProjects/<projectId>/`.
  WebDavClient createScopedClient(ProjectWebDavConfigModel config) {
    final scopedFolder =
        ProjectWebDavConfigModel.folderForProject(config.projectId);
    return WebDavClient(
      WebDavConfig(
        baseUrl: config.url.trim(),
        username: config.username.trim(),
        password: config.password,
        remoteRoot: scopedFolder,
      ),
    );
  }
}
