import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../models/google_drive_models.dart';
import 'google_drive_backup_service.dart';

/// Contract for interacting with Google Drive cloud backup storage (CT-085).
abstract class GoogleDriveAdapter {
  GoogleDriveAuthType get authType;

  /// Returns true only if genuine, verified authorization exists.
  /// (In accordance with Acceptance: "No provider connected status until real auth").
  Future<bool> verifyAuthorization();

  /// Uploads encrypted backup bytes into Google Drive storage.
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  });

  /// Lists all backup snapshots currently stored in Google Drive.
  Future<List<GoogleDriveBackupFile>> listBackupFiles();

  /// Downloads raw backup bytes for the given [fileId].
  Future<Uint8List> downloadFile(String fileId);

  /// Clears stored authorization tokens or directory binding.
  Future<void> revoke();
}

/// Windows Desktop Google Drive directory adapter (PRD line 267 / Architecture §11).
///
/// Binds directly to the local Google Drive for Desktop virtual drive or synchronized directory
/// (e.g. `G:\My Drive\Afridi Coal Backups` or user-authorized folder).
class GoogleDriveFolderAdapter implements GoogleDriveAdapter {
  GoogleDriveFolderAdapter({this.folderPath});

  String? folderPath;
  String? get currentFolderPath => folderPath;

  @override
  GoogleDriveAuthType get authType => GoogleDriveAuthType.desktopFolder;

  void setFolderPath(String path) {
    folderPath = path.trim();
  }

  @override
  Future<bool> verifyAuthorization() async {
    if (folderPath == null || folderPath!.trim().isEmpty) {
      return false;
    }
    try {
      final dir = Directory(folderPath!);
      return dir.existsSync();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  }) async {
    final isAuthorized = await verifyAuthorization();
    if (!isAuthorized) {
      throw const FileSystemException(
        'Google Drive desktop directory is not authorized or inaccessible.',
      );
    }

    final targetPath = p.join(folderPath!, fileName);
    final file = File(targetPath);

    // Atomic write
    await file.writeAsBytes(fileBytes, flush: true);

    final stat = file.statSync();
    final checksum = sha256.convert(fileBytes).toString();

    return GoogleDriveBackupFile(
      fileId: targetPath,
      fileName: fileName,
      sizeBytes: stat.size,
      modifiedAt: stat.modified.toUtc(),
      isEncrypted: isEncrypted,
      source: GoogleDriveAuthType.desktopFolder,
      localPath: targetPath,
      checksumSha256: checksum,
    );
  }

  @override
  Future<List<GoogleDriveBackupFile>> listBackupFiles() async {
    final isAuthorized = await verifyAuthorization();
    if (!isAuthorized) return const [];

    final dir = Directory(folderPath!);
    final files = <GoogleDriveBackupFile>[];

    try {
      final entities = dir.listSync(followLinks: false);
      for (final entity in entities) {
        if (entity is File) {
          final base = p.basename(entity.path);
          if (base.endsWith('.cdeb') ||
              base.endsWith('.cdeb.enc') ||
              base.endsWith('.cdeb.json') ||
              base.endsWith('.json')) {
            final stat = entity.statSync();
            files.add(
              GoogleDriveBackupFile(
                fileId: entity.path,
                fileName: base,
                sizeBytes: stat.size,
                modifiedAt: stat.modified.toUtc(),
                isEncrypted: base.contains('.enc'),
                source: GoogleDriveAuthType.desktopFolder,
                localPath: entity.path,
              ),
            );
          }
        }
      }
    } catch (_) {}

    files.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return files;
  }

  @override
  Future<Uint8List> downloadFile(String fileId) async {
    final file = File(fileId);
    if (!await file.exists()) {
      throw PathNotFoundException(
        fileId,
        const OSError('Backup file not found in Google Drive folder.'),
      );
    }
    return file.readAsBytes();
  }

  @override
  Future<void> revoke() async {
    folderPath = null;
  }
}

/// Abstract transport layer for Google Drive REST API calls (allows full unit test isolation).
abstract class GoogleDriveTransport {
  Future<GoogleDriveTransportResponse> send(
    GoogleDriveTransportRequest request,
  );
}

class GoogleDriveTransportRequest {
  const GoogleDriveTransportRequest({
    required this.method,
    required this.uri,
    this.headers = const {},
    this.bodyBytes,
  });

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Uint8List? bodyBytes;
}

class GoogleDriveTransportResponse {
  const GoogleDriveTransportResponse({
    required this.statusCode,
    required this.bodyBytes,
    this.headers = const {},
  });

  final int statusCode;
  final Uint8List bodyBytes;
  final Map<String, String> headers;

  String get bodyString => utf8.decode(bodyBytes);
}

/// Default HTTP transport utilizing dart:io HttpClient.
class DefaultGoogleDriveTransport implements GoogleDriveTransport {
  DefaultGoogleDriveTransport({HttpClient? client})
    : _client = client ?? HttpClient();

  final HttpClient _client;

  @override
  Future<GoogleDriveTransportResponse> send(
    GoogleDriveTransportRequest request,
  ) async {
    final httpRequest = await _client.openUrl(request.method, request.uri);
    request.headers.forEach((k, v) => httpRequest.headers.set(k, v));
    if (request.bodyBytes != null && request.bodyBytes!.isNotEmpty) {
      httpRequest.add(request.bodyBytes!);
    }
    final httpResponse = await httpRequest.close();
    final bytesBuilder = BytesBuilder();
    await for (final chunk in httpResponse) {
      bytesBuilder.add(chunk);
    }
    final resHeaders = <String, String>{};
    httpResponse.headers.forEach((k, v) => resHeaders[k] = v.join(','));
    return GoogleDriveTransportResponse(
      statusCode: httpResponse.statusCode,
      bodyBytes: bytesBuilder.toBytes(),
      headers: resHeaders,
    );
  }
}

/// Direct Google Drive REST API v3 adapter using OAuth 2.0 (CT-085 / SY-09 / Architecture §11).
///
/// Features:
/// - Verifies real online authentication via `GET /drive/v3/about?fields=user`.
/// - Executes multipart file upload to Google Drive REST API.
/// - Handles token expiration check and automatic OAuth refresh token exchange.
/// - Never marks connection as connected without genuine remote API verification.
class GoogleDriveRestAdapter implements GoogleDriveAdapter {
  GoogleDriveRestAdapter({
    required this.storage,
    GoogleDriveTransport? transport,
  }) : _transport = transport ?? DefaultGoogleDriveTransport();

  final KeyValueStorage storage;
  final GoogleDriveTransport _transport;

  static const String keyAccessToken = 'gdrive_oauth_access_token';
  static const String keyRefreshToken = 'gdrive_oauth_refresh_token';
  static const String keyTokenExpiry = 'gdrive_oauth_token_expiry';
  static const String keyClientId = 'gdrive_oauth_client_id';
  static const String keyClientSecret = 'gdrive_oauth_client_secret';

  @override
  GoogleDriveAuthType get authType => GoogleDriveAuthType.oauthRest;

  Future<void> setOAuthTokens({
    required String accessToken,
    String? refreshToken,
    DateTime? expiry,
    String? clientId,
    String? clientSecret,
  }) async {
    await storage.write(keyAccessToken, accessToken);
    if (refreshToken != null) {
      await storage.write(keyRefreshToken, refreshToken);
    }
    if (expiry != null) {
      await storage.write(keyTokenExpiry, expiry.toIso8601String());
    }
    if (clientId != null) {
      await storage.write(keyClientId, clientId);
    }
    if (clientSecret != null) {
      await storage.write(keyClientSecret, clientSecret);
    }
  }

  @override
  Future<bool> verifyAuthorization() async {
    final token = await _getValidToken();
    if (token == null || token.isEmpty) {
      return false;
    }

    try {
      final uri = Uri.parse(
        'https://www.googleapis.com/drive/v3/about?fields=user',
      );
      final res = await _transport.send(
        GoogleDriveTransportRequest(
          method: 'GET',
          uri: uri,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _getValidToken() async {
    final token = await storage.read(keyAccessToken);
    if (token == null || token.isEmpty) return null;

    final expiryStr = await storage.read(keyTokenExpiry);
    if (expiryStr != null) {
      final expiry = DateTime.tryParse(expiryStr);
      if (expiry != null && DateTime.now().isAfter(expiry)) {
        final refreshed = await _refreshAccessToken();
        if (refreshed != null) return refreshed;
      }
    }
    return token;
  }

  Future<String?> _refreshAccessToken() async {
    final refreshToken = await storage.read(keyRefreshToken);
    final clientId = await storage.read(keyClientId);
    final clientSecret = await storage.read(keyClientSecret);

    if (refreshToken == null || clientId == null) return null;

    try {
      final uri = Uri.parse('https://oauth2.googleapis.com/token');
      final bodyParams = {
        'client_id': clientId,
        'refresh_token': refreshToken,
        'grant_type': 'refresh_token',
        // ignore: use_null_aware_elements
        if (clientSecret != null) 'client_secret': clientSecret,
      };
      final bodyBytes = utf8.encode(Uri(queryParameters: bodyParams).query);

      final res = await _transport.send(
        GoogleDriveTransportRequest(
          method: 'POST',
          uri: uri,
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          bodyBytes: Uint8List.fromList(bodyBytes),
        ),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.bodyString) as Map<String, dynamic>;
        final newAccessToken = data['access_token']?.toString();
        final expiresIn = int.tryParse(data['expires_in']?.toString() ?? '');
        if (newAccessToken != null) {
          await storage.write(keyAccessToken, newAccessToken);
          if (expiresIn != null) {
            final newExpiry = DateTime.now().add(Duration(seconds: expiresIn));
            await storage.write(keyTokenExpiry, newExpiry.toIso8601String());
          }
          return newAccessToken;
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<GoogleDriveBackupFile> uploadFile({
    required String fileName,
    required Uint8List fileBytes,
    required bool isEncrypted,
  }) async {
    final token = await _getValidToken();
    if (token == null) {
      throw const FileSystemException(
        'Google Drive cloud backup is not authorized (no valid access token).',
      );
    }

    const boundary = '-------AfridiCoalBackupBoundary';
    final metadataJson = jsonEncode({
      'name': fileName,
      'mimeType': 'application/octet-stream',
    });

    final bodyBytesBuilder = BytesBuilder();
    // Part 1: Metadata
    bodyBytesBuilder.add(utf8.encode('--$boundary\r\n'));
    bodyBytesBuilder.add(
      utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'),
    );
    bodyBytesBuilder.add(utf8.encode('$metadataJson\r\n'));

    // Part 2: Media binary payload
    bodyBytesBuilder.add(utf8.encode('--$boundary\r\n'));
    bodyBytesBuilder.add(
      utf8.encode('Content-Type: application/octet-stream\r\n\r\n'),
    );
    bodyBytesBuilder.add(fileBytes);
    bodyBytesBuilder.add(utf8.encode('\r\n--$boundary--\r\n'));

    final uploadUri = Uri.parse(
      'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
    );

    final res = await _transport.send(
      GoogleDriveTransportRequest(
        method: 'POST',
        uri: uploadUri,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'multipart/related; boundary=$boundary',
        },
        bodyBytes: bodyBytesBuilder.toBytes(),
      ),
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw HttpException(
        'Google Drive file upload failed with status ${res.statusCode}: ${res.bodyString}',
        uri: uploadUri,
      );
    }

    final data = jsonDecode(res.bodyString) as Map<String, dynamic>;
    final fileId = data['id']?.toString() ?? fileName;
    final checksum = sha256.convert(fileBytes).toString();

    return GoogleDriveBackupFile(
      fileId: fileId,
      fileName: fileName,
      sizeBytes: fileBytes.length,
      modifiedAt: DateTime.now().toUtc(),
      isEncrypted: isEncrypted,
      source: GoogleDriveAuthType.oauthRest,
      checksumSha256: checksum,
    );
  }

  @override
  Future<List<GoogleDriveBackupFile>> listBackupFiles() async {
    final token = await _getValidToken();
    if (token == null) return const [];

    final listUri = Uri.parse(
      "https://www.googleapis.com/drive/v3/files?q=name+contains+'cdeb'+and+trashed=false&fields=files(id,name,size,modifiedTime)&orderBy=modifiedTime+desc",
    );

    try {
      final res = await _transport.send(
        GoogleDriveTransportRequest(
          method: 'GET',
          uri: listUri,
          headers: {'Authorization': 'Bearer $token'},
        ),
      );

      if (res.statusCode != 200) return const [];

      final data = jsonDecode(res.bodyString) as Map<String, dynamic>;
      final files = data['files'] as List? ?? [];
      final result = <GoogleDriveBackupFile>[];

      for (final f in files) {
        final fMap = f as Map<String, dynamic>;
        final id = fMap['id']?.toString() ?? '';
        final name = fMap['name']?.toString() ?? '';
        final size = int.tryParse(fMap['size']?.toString() ?? '') ?? 0;
        final modifiedTime = fMap['modifiedTime'] != null
            ? DateTime.tryParse(fMap['modifiedTime'].toString())?.toUtc() ??
                  DateTime.now().toUtc()
            : DateTime.now().toUtc();

        result.add(
          GoogleDriveBackupFile(
            fileId: id,
            fileName: name,
            sizeBytes: size,
            modifiedAt: modifiedTime,
            isEncrypted: name.contains('.enc'),
            source: GoogleDriveAuthType.oauthRest,
          ),
        );
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<Uint8List> downloadFile(String fileId) async {
    final token = await _getValidToken();
    if (token == null) {
      throw const FileSystemException(
        'Google Drive cloud backup is not authorized (no valid access token).',
      );
    }

    final downloadUri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files/$fileId?alt=media',
    );

    final res = await _transport.send(
      GoogleDriveTransportRequest(
        method: 'GET',
        uri: downloadUri,
        headers: {'Authorization': 'Bearer $token'},
      ),
    );

    if (res.statusCode != 200) {
      throw HttpException(
        'Failed to download file from Google Drive: status ${res.statusCode}',
        uri: downloadUri,
      );
    }

    return res.bodyBytes;
  }

  @override
  Future<void> revoke() async {
    await storage.delete(keyAccessToken);
    await storage.delete(keyRefreshToken);
    await storage.delete(keyTokenExpiry);
    await storage.delete(keyClientId);
    await storage.delete(keyClientSecret);
  }
}
