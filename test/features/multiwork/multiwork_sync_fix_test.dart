import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/data/db/app_database.dart';
import 'package:personal_os/data/sync/sync_coordinator.dart';
import 'package:personal_os/data/sync/webdav_client.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';
import 'package:personal_os/features/multiwork/multiwork_repository.dart';

void main() {
  test('WebDavClient splits multi-segment remoteRoot without encoding slash as %2F', () async {
    final recordedRequests = <({String method, String path})>[];
    final createdDirs = <String>{};

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((HttpRequest req) async {
      final rawPath = req.uri.path;
      recordedRequests.add((method: req.method, path: rawPath));
      if (req.method == 'MKCOL') {
        expect(rawPath, isNot(contains('%2F')),
            reason: 'MKCOL path must keep real slashes, never %2F');
        expect(rawPath, isNot(contains('%2f')));
        createdDirs.add(rawPath);
        req.response.statusCode = HttpStatus.created;
      } else if (req.method == 'PROPFIND') {
        expect(rawPath, isNot(contains('%2F')));
        req.response.statusCode = 207;
        req.response.write(
          '<?xml version="1.0"?><d:multistatus xmlns:d="DAV:">'
          '<d:response><d:href>$rawPath</d:href>'
          '<d:propstat><d:prop><d:resourcetype><d:collection/></d:resourcetype></d:prop>'
          '<d:status>HTTP/1.1 200 OK</d:status></d:propstat></d:response>'
          '</d:multistatus>',
        );
      } else if (req.method == 'PUT') {
        expect(rawPath, isNot(contains('%2F')));
        await req.drain<void>();
        req.response.statusCode = HttpStatus.created;
      } else {
        req.response.statusCode = HttpStatus.ok;
      }
      await req.response.close();
    });

    final client = WebDavClient(
      WebDavConfig(
        baseUrl: 'http://127.0.0.1:${server.port}/dav',
        username: 'u',
        password: 'p',
        remoteRoot: ProjectWebDavConfigModel.folderForProject('proj-123'),
      ),
    )..openSession();
    addTearDown(client.closeSession);

    await client.ensureDirectory('events/dev-1');
    await client.uploadBytes('events/dev-1/2027-01.jsonl', [123, 125]);

    expect(
      createdDirs,
      containsAll(<String>[
        '/dav/OrganizerProjects/',
        '/dav/OrganizerProjects/proj-123/',
        '/dav/OrganizerProjects/proj-123/events/',
        '/dav/OrganizerProjects/proj-123/events/dev-1/',
      ]),
    );
    expect(
      recordedRequests.any(
        (r) =>
            r.method == 'PUT' &&
            r.path == '/dav/OrganizerProjects/proj-123/events/dev-1/2027-01.jsonl',
      ),
      isTrue,
    );
  });

  test('MultiworkRepository.removeProjectLocally deletes only local rows without sync event', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final sync = SyncCoordinator(db: db);
    addTearDown(sync.dispose);
    final repo = MultiworkRepository(db: db, sync: sync);

    final now = DateTime.now().millisecondsSinceEpoch;
    await db.into(db.projects).insert(
          ProjectsCompanion.insert(
            id: 'mw-1',
            name: 'Team Project',
            isMultiwork: const Value(true),
            ownerMemberId: const Value('owner-1'),
            currentMemberId: const Value('member-2'),
            currentMemberNickname: const Value('Alex'),
            createdAt: now,
            updatedAt: now,
            sortOrder: 'a0',
          ),
        );
    await db.into(db.tasks).insert(
          TasksCompanion.insert(
            id: 't-1',
            title: 'Shared task',
            projectId: const Value('mw-1'),
            createdAt: now,
            updatedAt: now,
            sortOrder: 'a0',
          ),
        );
    await db.into(db.projectWebDavConfigs).insert(
          ProjectWebDavConfigsCompanion.insert(
            projectId: 'mw-1',
            remoteFolder: 'OrganizerProjects/mw-1',
            updatedAt: now,
          ),
        );

    final row = await (db.select(db.projects)..where((p) => p.id.equals('mw-1')))
        .getSingle();
    expect(MultiworkRepository.isNonOwnerMember(row), isTrue);

    await repo.removeProjectLocally('mw-1');

    expect(await db.select(db.projects).get(), isEmpty);
    expect(await db.select(db.tasks).get(), isEmpty);
    expect(await db.select(db.projectWebDavConfigs).get(), isEmpty);
    expect(await db.select(db.appliedEvents).get(), isEmpty);
  });
}
