/// Authorization and connection mechanisms supported for Google Drive.
enum GoogleDriveAuthType {
  /// Windows desktop synchronized folder (Google Drive for Desktop virtual drive).
  desktopFolder,

  /// Direct cloud REST API using least-privilege OAuth 2.0 (`drive.file` scope).
  oauthRest,
}

/// Current live connection state of the Google Drive adapter (CT-085).
enum GoogleDriveConnectionStatus {
  /// Default state: No active or verified authorization exists.
  disconnected,

  /// In the process of validating authorization credentials or folder access.
  connecting,

  /// Real authorization verified and active.
  connected,

  /// Authorization check or directory access failed.
  error,
}

/// Metadata representation of a backup file residing in Google Drive.
class GoogleDriveBackupFile {
  const GoogleDriveBackupFile({
    required this.fileId,
    required this.fileName,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isEncrypted,
    required this.source,
    this.localPath,
    this.checksumSha256,
  });

  final String fileId;
  final String fileName;
  final int sizeBytes;
  final DateTime modifiedAt;
  final bool isEncrypted;
  final GoogleDriveAuthType source;
  final String? localPath;
  final String? checksumSha256;

  Map<String, dynamic> toJson() {
    return {
      'fileId': fileId,
      'fileName': fileName,
      'sizeBytes': sizeBytes,
      'modifiedAt': modifiedAt.toUtc().toIso8601String(),
      'isEncrypted': isEncrypted,
      'source': source.name,
      if (localPath != null) 'localPath': localPath,
      if (checksumSha256 != null) 'checksumSha256': checksumSha256,
    };
  }

  factory GoogleDriveBackupFile.fromJson(Map<String, dynamic> json) {
    return GoogleDriveBackupFile(
      fileId: json['fileId'] as String? ?? '',
      fileName: json['fileName'] as String? ?? '',
      sizeBytes: json['sizeBytes'] as int? ?? 0,
      modifiedAt: json['modifiedAt'] != null
          ? DateTime.parse(json['modifiedAt'] as String)
          : DateTime.now().toUtc(),
      isEncrypted: json['isEncrypted'] as bool? ?? false,
      source: GoogleDriveAuthType.values.firstWhere(
        (e) => e.name == json['source'],
        orElse: () => GoogleDriveAuthType.desktopFolder,
      ),
      localPath: json['localPath'] as String?,
      checksumSha256: json['checksumSha256'] as String?,
    );
  }
}

/// Result of an upload operation to Google Drive (CT-085 Acceptance).
class GoogleDriveUploadResult {
  const GoogleDriveUploadResult({
    required this.isSuccess,
    this.uploadedFile,
    this.localBackupPreservedPath,
    this.errorMessage,
  });

  final bool isSuccess;
  final GoogleDriveBackupFile? uploadedFile;

  /// Absolute file path where the local backup was safely saved before or despite upload failure.
  final String? localBackupPreservedPath;
  final String? errorMessage;

  factory GoogleDriveUploadResult.success({
    required GoogleDriveBackupFile uploadedFile,
    required String localBackupPath,
  }) {
    return GoogleDriveUploadResult(
      isSuccess: true,
      uploadedFile: uploadedFile,
      localBackupPreservedPath: localBackupPath,
    );
  }

  factory GoogleDriveUploadResult.failure({
    required String errorMessage,
    required String localBackupPath,
  }) {
    return GoogleDriveUploadResult(
      isSuccess: false,
      errorMessage: errorMessage,
      localBackupPreservedPath: localBackupPath,
    );
  }
}
