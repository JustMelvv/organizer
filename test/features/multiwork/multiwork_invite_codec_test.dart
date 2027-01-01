import 'package:flutter_test/flutter_test.dart';
import 'package:personal_os/data/sync/webdav_client.dart';
import 'package:personal_os/features/multiwork/multiwork_models.dart';

void main() {
  final baseNow = DateTime.utc(2026, 5, 10, 12, 0);
  const superSecretPass = 'TopSecretPass!987654';
  const webDavConfig = ProjectWebDavConfigModel(
    projectId: 'proj-42',
    preset: WebDavProviderPreset.koofr,
    url: 'https://app.koofr.net/dav/Koofr',
    username: 'alice@example.com',
    password: superSecretPass,
    remoteFolder: 'OrganizerProjects/proj-42',
    updatedAt: 1000,
  );
  const perms = MultiworkPermissions(
    canViewOthers: true,
    canCreate: true,
    canEdit: true,
    canDelete: false,
    canAssign: false,
    canManageSections: true,
  );

  group('MultiworkInviteCodec', () {
    test('round-trips valid invite and preview never exposes password', () {
      final code = MultiworkInviteCodec.encode(
        projectId: 'proj-42',
        projectName: 'Командный проект',
        memberId: 'mem-7',
        nickname: 'Борис',
        permissions: perms,
        webDavConfig: webDavConfig,
        inviteVersion: 3,
        ttl: const Duration(days: 7),
        now: baseNow,
      );

      expect(code.startsWith('ORG1:'), isTrue);
      // Plaintext password must not appear in the invite code string
      expect(code.contains(superSecretPass), isFalse);

      final result = MultiworkInviteCodec.decode(
        code,
        now: baseNow.add(const Duration(days: 1)),
      );
      expect(result.isSuccess, isTrue);

      final preview = result.preview!;
      expect(preview.projectId, 'proj-42');
      expect(preview.projectName, 'Командный проект');
      expect(preview.memberId, 'mem-7');
      expect(preview.nickname, 'Борис');
      expect(preview.permissions, perms);
      expect(preview.webDavHost, 'app.koofr.net');
      expect(preview.version, 3);
      expect(preview.toString().contains(superSecretPass), isFalse);
      expect(result.payload!.toString().contains(superSecretPass), isFalse);

      expect(result.payload!.webDavPassword, superSecretPass);
      expect(result.payload!.remoteFolder, 'OrganizerProjects/proj-42');
    });

    test('rejects empty, corrupted, and tampered codes', () {
      expect(
        MultiworkInviteCodec.decode('   ').errorKind,
        InviteDecodeErrorKind.empty,
      );
      expect(
        MultiworkInviteCodec.decode('not-an-invite').errorKind,
        InviteDecodeErrorKind.corrupted,
      );

      final valid = MultiworkInviteCodec.encode(
        projectId: 'proj-42',
        projectName: 'Командный проект',
        memberId: 'mem-7',
        nickname: 'Борис',
        permissions: perms,
        webDavConfig: webDavConfig,
        now: baseNow,
      );
      final tampered =
          '${valid.substring(0, valid.length - 4)}${valid.endsWith('AAAA') ? 'BBBB' : 'AAAA'}';
      expect(
        MultiworkInviteCodec.decode(tampered, now: baseNow).errorKind,
        InviteDecodeErrorKind.corrupted,
      );
    });

    test('rejects unsupported version prefix', () {
      expect(
        MultiworkInviteCodec.decode('ORG2:eyJ2IjoyfQ==').errorKind,
        InviteDecodeErrorKind.unsupportedVersion,
      );
    });

    test('rejects expired invite code', () {
      final code = MultiworkInviteCodec.encode(
        projectId: 'proj-42',
        projectName: 'Командный проект',
        memberId: 'mem-7',
        nickname: 'Борис',
        permissions: perms,
        webDavConfig: webDavConfig,
        ttl: const Duration(hours: 2),
        now: baseNow,
      );
      final result = MultiworkInviteCodec.decode(
        code,
        now: baseNow.add(const Duration(hours: 3)),
      );
      expect(result.isSuccess, isFalse);
      expect(result.errorKind, InviteDecodeErrorKind.expired);
    });
  });
}
