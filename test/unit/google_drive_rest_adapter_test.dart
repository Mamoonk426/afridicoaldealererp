import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/features/backup_restore/models/google_drive_models.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_adapter.dart';
import 'package:afridicoaldealererp/features/backup_restore/services/google_drive_backup_service.dart';

class MockGoogleDriveTransport implements GoogleDriveTransport {
  int callCount = 0;
  final List<GoogleDriveTransportRequest> requests = [];

  int verifyStatusCode = 200;
  int uploadStatusCode = 200;
  int listStatusCode = 200;
  int downloadStatusCode = 200;

  Map<String, dynamic> uploadResponseJson = {
    'id': 'file-remote-gdrive-123',
    'name': 'backup_test.cdeb.enc',
    'size': '1024',
    'modifiedTime': '2026-10-30T10:00:00.000Z',
  };

  List<Map<String, dynamic>> listResponseFiles = [
    {
      'id': 'file-remote-gdrive-123',
      'name': 'backup_test.cdeb.enc',
      'size': '1024',
      'modifiedTime': '2026-10-30T10:00:00.000Z',
    },
  ];

  Uint8List downloadResponseBytes = Uint8List.fromList(
    utf8.encode('{"manifest":{"version":"1.0"},"payload":{}}'),
  );

  @override
  Future<GoogleDriveTransportResponse> send(
    GoogleDriveTransportRequest request,
  ) async {
    callCount++;
    requests.add(request);

    final path = request.uri.path;

    if (path.contains('/about')) {
      return GoogleDriveTransportResponse(
        statusCode: verifyStatusCode,
        bodyBytes: Uint8List.fromList(
          utf8.encode(
            verifyStatusCode == 200
                ? '{"user":{"displayName":"Afridi Coal Dealer"}}'
                : '{"error":"unauthorized"}',
          ),
        ),
      );
    } else if (path.contains('/upload/drive/v3/files')) {
      return GoogleDriveTransportResponse(
        statusCode: uploadStatusCode,
        bodyBytes: Uint8List.fromList(
          utf8.encode(
            uploadStatusCode == 200
                ? jsonEncode(uploadResponseJson)
                : '{"error":"upload failed"}',
          ),
        ),
      );
    } else if (path.endsWith('/files') && request.method == 'GET') {
      return GoogleDriveTransportResponse(
        statusCode: listStatusCode,
        bodyBytes: Uint8List.fromList(
          utf8.encode(
            listStatusCode == 200
                ? jsonEncode({'files': listResponseFiles})
                : '{"error":"list failed"}',
          ),
        ),
      );
    } else if (path.contains('/files/') &&
        request.uri.queryParameters['alt'] == 'media') {
      return GoogleDriveTransportResponse(
        statusCode: downloadStatusCode,
        bodyBytes: downloadResponseBytes,
      );
    }

    return GoogleDriveTransportResponse(
      statusCode: 404,
      bodyBytes: Uint8List(0),
    );
  }
}

void main() {
  group('GoogleDriveRestAdapter Unit Tests (CT-085 / CT-086)', () {
    late InMemoryKeyValueStorage storage;
    late MockGoogleDriveTransport transport;
    late GoogleDriveRestAdapter adapter;

    setUp(() {
      storage = InMemoryKeyValueStorage();
      transport = MockGoogleDriveTransport();
      adapter = GoogleDriveRestAdapter(storage: storage, transport: transport);
    });

    test('verifyAuthorization returns false when no tokens are stored (CT-085 Acceptance)', () async {
      final isAuth = await adapter.verifyAuthorization();
      expect(isAuth, isFalse);
      expect(
        transport.callCount,
        equals(0),
      ); // Zero network calls when tokens absent
    });

    test('verifyAuthorization calls about endpoint and returns true when token is valid', () async {
      await adapter.setOAuthTokens(
        accessToken: 'ya29.test-valid-access-token',
        expiry: DateTime.now().add(const Duration(hours: 1)),
      );

      final isAuth = await adapter.verifyAuthorization();
      expect(isAuth, isTrue);
      expect(transport.callCount, equals(1));
      expect(transport.requests.first.uri.path, contains('/about'));
      expect(
        transport.requests.first.headers['Authorization'],
        equals('Bearer ya29.test-valid-access-token'),
      );
    });

    test('verifyAuthorization returns false if Google server responds with 401 Unauthorized', () async {
      transport.verifyStatusCode = 401;
      await adapter.setOAuthTokens(accessToken: 'ya29.expired-token');

      final isAuth = await adapter.verifyAuthorization();
      expect(isAuth, isFalse);
    });

    test(
      'uploadFile performs multipart upload with metadata and binary bytes',
      () async {
        await adapter.setOAuthTokens(accessToken: 'ya29.test-token');

        final sampleBytes = Uint8List.fromList(
          utf8.encode('Encrypted backup data bytes'),
        );
        final expectedHash = sha256.convert(sampleBytes).toString();

        final result = await adapter.uploadFile(
          fileName: 'backup_test.cdeb.enc',
          fileBytes: sampleBytes,
          isEncrypted: true,
        );

        expect(result.fileId, equals('file-remote-gdrive-123'));
        expect(result.fileName, equals('backup_test.cdeb.enc'));
        expect(result.isEncrypted, isTrue);
        expect(result.source, equals(GoogleDriveAuthType.oauthRest));
        expect(result.checksumSha256, equals(expectedHash));

        // Inspect sent request
        final uploadReq = transport.requests.firstWhere(
          (r) => r.uri.path.contains('/upload/drive/v3/files'),
        );
        expect(uploadReq.method, equals('POST'));
        expect(
          uploadReq.headers['Authorization'],
          equals('Bearer ya29.test-token'),
        );
        expect(
          uploadReq.headers['Content-Type'],
          contains('multipart/related'),
        );
        expect(uploadReq.bodyBytes, isNotNull);
        final bodyStr = utf8.decode(uploadReq.bodyBytes!);
        expect(bodyStr, contains('backup_test.cdeb.enc'));
        expect(bodyStr, contains('Encrypted backup data bytes'));
      },
    );

    test('listBackupFiles returns parsed GoogleDriveBackupFile list', () async {
      await adapter.setOAuthTokens(accessToken: 'ya29.test-token');

      final files = await adapter.listBackupFiles();
      expect(files.length, equals(1));
      expect(files.first.fileId, equals('file-remote-gdrive-123'));
      expect(files.first.fileName, equals('backup_test.cdeb.enc'));
      expect(files.first.sizeBytes, equals(1024));
      expect(files.first.isEncrypted, isTrue);
      expect(files.first.source, equals(GoogleDriveAuthType.oauthRest));
    });

    test(
      'downloadFile downloads remote binary backup bytes for given fileId',
      () async {
        await adapter.setOAuthTokens(accessToken: 'ya29.test-token');

        final downloaded = await adapter.downloadFile('file-remote-gdrive-123');
        expect(downloaded, equals(transport.downloadResponseBytes));

        final downloadReq = transport.requests.firstWhere(
          (r) => r.uri.path.contains('/file-remote-gdrive-123'),
        );
        expect(downloadReq.uri.queryParameters['alt'], equals('media'));
        expect(
          downloadReq.headers['Authorization'],
          equals('Bearer ya29.test-token'),
        );
      },
    );

    test('revoke deletes all stored OAuth credentials', () async {
      await adapter.setOAuthTokens(
        accessToken: 'token-123',
        refreshToken: 'refresh-456',
        expiry: DateTime.now().add(const Duration(hours: 1)),
        clientId: 'client-id-789',
        clientSecret: 'secret',
      );

      expect(
        await storage.read(GoogleDriveRestAdapter.keyAccessToken),
        equals('token-123'),
      );

      await adapter.revoke();

      expect(await storage.read(GoogleDriveRestAdapter.keyAccessToken), isNull);
      expect(
        await storage.read(GoogleDriveRestAdapter.keyRefreshToken),
        isNull,
      );
      expect(await storage.read(GoogleDriveRestAdapter.keyTokenExpiry), isNull);
      expect(await storage.read(GoogleDriveRestAdapter.keyClientId), isNull);
      expect(
        await storage.read(GoogleDriveRestAdapter.keyClientSecret),
        isNull,
      );
    });
  });
}
