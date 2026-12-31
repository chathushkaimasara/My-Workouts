import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';
import 'map_tile_config.dart';

class GoogleAccountProfile {
  final String? displayName;
  final String email;
  final String? photoUrl;
  final String? localAvatarPath;

  const GoogleAccountProfile({
    this.displayName,
    required this.email,
    this.photoUrl,
    this.localAvatarPath,
  });
}

class GoogleDriveBackupInfo {
  final String fileId;
  final String fileName;
  final DateTime? modifiedTime;
  final int sizeBytes;

  const GoogleDriveBackupInfo({
    required this.fileId,
    required this.fileName,
    this.modifiedTime,
    required this.sizeBytes,
  });
}

class GoogleAuthResult {
  final bool success;
  final GoogleAccountProfile? profile;
  final bool needsOAuthConfig;
  final String message;

  const GoogleAuthResult({
    required this.success,
    this.profile,
    this.needsOAuthConfig = false,
    this.message = '',
  });
}

class GoogleDriveOpResult {
  final bool success;
  final GoogleDriveBackupInfo? info;
  final String? payloadJson;
  final bool needsOAuthConfig;
  final String message;

  const GoogleDriveOpResult({
    required this.success,
    this.info,
    this.payloadJson,
    this.needsOAuthConfig = false,
    this.message = '',
  });
}

/// Manages Google Sign-In (Android Credential Manager) & lossless JSON cloud backups
/// in the user's private Google Drive (`drive.file` app-created file scope).
class GoogleDriveService {
  GoogleDriveService._internal();
  static final GoogleDriveService instance = GoogleDriveService._internal();

  static const String backupFileName = 'MyWorkouts_Backup.json';
  static const int _maxBackupBytes = 25 * 1024 * 1024; // 25 MB
  static const int _maxMetadataBytes = 1024 * 1024; // 1 MB
  static const int _maxAvatarBytes = 5 * 1024 * 1024; // 5 MB
  static const Duration _requestTimeout = Duration(seconds: 30);
  static const Duration _connectTimeout = Duration(seconds: 10);
  static final Random _secureRandom = Random.secure();
  static const List<String> requiredScopes = <String>[
    'email',
    'profile',
    'https://www.googleapis.com/auth/drive.file',
  ];

  static const String _envWebClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const MethodChannel _channel =
      MethodChannel('com.chathushka.workouts/run_tracker');

  bool _initialized = false;
  String? _initializedServerClientId;
  GoogleSignInAccount? _currentAccount;

  Future<bool> hasBundledGoogleServicesConfig() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('hasGoogleServicesConfig');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _resolveEffectiveServerClientId(
    String? customWebClientId,
  ) async {
    final String custom = customWebClientId?.trim() ?? '';
    if (custom.isNotEmpty) return custom;
    if (_envWebClientId.trim().isNotEmpty) return _envWebClientId.trim();
    if (await hasBundledGoogleServicesConfig()) return null;
    return null;
  }

  Future<bool> ensureInitialized({String? customWebClientId}) async {
    final String? effectiveClientId =
        await _resolveEffectiveServerClientId(customWebClientId);
    final bool hasResourceConfig = await hasBundledGoogleServicesConfig();

    if (Platform.isAndroid && !hasResourceConfig && effectiveClientId == null) {
      return false;
    }

    if (_initialized && _initializedServerClientId == effectiveClientId) {
      return true;
    }

    await GoogleSignIn.instance.initialize(
      serverClientId: effectiveClientId,
    );
    _initializedServerClientId = effectiveClientId;
    _initialized = true;
    return true;
  }

  String? get initializedServerClientId => _initializedServerClientId;

  Future<GoogleAuthResult> signIn({
    String? customWebClientId,
    bool forceAccountChooser = false,
  }) async {
    try {
      final bool ready =
          await ensureInitialized(customWebClientId: customWebClientId);
      if (!ready) {
        return const GoogleAuthResult(
          success: false,
          needsOAuthConfig: true,
          message:
              'Google Sign-In requires a Web OAuth Client ID (or google-services.json) configured for this app.',
        );
      }

      if (forceAccountChooser) {
        try {
          await GoogleSignIn.instance.signOut();
        } catch (_) {}
      }

      GoogleSignInAccount? account;
      if (!forceAccountChooser) {
        account = await GoogleSignIn.instance
            .attemptLightweightAuthentication();
      }
      account ??= await GoogleSignIn.instance.authenticate(
        scopeHint: requiredScopes,
      );

      _currentAccount = account;

      // Request Drive + profile scopes immediately so user sees clear consent once.
      await account.authorizationClient.authorizeScopes(requiredScopes);

      final String? localAvatar = await _cacheProfilePhoto(account.photoUrl);

      return GoogleAuthResult(
        success: true,
        profile: GoogleAccountProfile(
          displayName: account.displayName,
          email: account.email,
          photoUrl: account.photoUrl,
          localAvatarPath: localAvatar,
        ),
        message: 'Signed in as ${account.email}',
      );
    } on GoogleSignInException catch (e) {
      final bool isConfigErr =
          e.code == GoogleSignInExceptionCode.clientConfigurationError;
      return GoogleAuthResult(
        success: false,
        needsOAuthConfig: isConfigErr,
        message: isConfigErr
            ? 'Google Sign-In configuration missing: ${e.description ?? e.code.name}'
            : (e.description ?? 'Google Sign-In cancelled (${e.code.name})'),
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService.signIn error: ${MapTileConfig.redactApiKey(e.toString())}');
      }
      return const GoogleAuthResult(
        success: false,
        message: 'Google Sign-In failed. Please try again.',
      );
    }
  }

  Future<void> signOut({bool disconnectTokens = false}) async {
    try {
      if (_initialized) {
        if (disconnectTokens) {
          await GoogleSignIn.instance.disconnect();
        } else {
          await GoogleSignIn.instance.signOut();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService.signOut error: ${e.runtimeType}');
      }
    } finally {
      _currentAccount = null;
    }
  }

  Future<Map<String, String>?> _getAuthHeaders({
    String? customWebClientId,
  }) async {
    final bool ready =
        await ensureInitialized(customWebClientId: customWebClientId);
    if (!ready) return null;

    _currentAccount ??= await GoogleSignIn.instance
        .attemptLightweightAuthentication();
    if (_currentAccount == null) {
      final res = await signIn(customWebClientId: customWebClientId);
      if (!res.success) return null;
    }
    final acct = _currentAccount;
    if (acct == null) return null;

    final headers = await acct.authorizationClient.authorizationHeaders(
      requiredScopes,
      promptIfNecessary: true,
    );
    return headers;
  }

  bool _isAllowedAvatarHost(String host) {
    final lower = host.toLowerCase();
    return lower == 'googleusercontent.com' ||
        lower.endsWith('.googleusercontent.com') ||
        lower == 'ggpht.com' ||
        lower.endsWith('.ggpht.com');
  }

  bool _looksLikeImageBytes(List<int> bytes) {
    if (bytes.length < 12) return false;
    // JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    // PNG
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // WebP (RIFF....WEBP)
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    return false;
  }

  Future<Uint8List?> _readResponseBytesCapped(
    HttpClientResponse response,
    int maxBytes,
  ) async {
    if (response.contentLength > maxBytes) {
      return null;
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    int total = 0;
    await for (final chunk in response.timeout(_requestTimeout)) {
      total += chunk.length;
      if (total > maxBytes) {
        return null;
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  String _generateMultipartBoundary(String payload) {
    for (int attempt = 0; attempt < 5; attempt++) {
      final token = List<int>.generate(16, (_) => _secureRandom.nextInt(256))
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      final candidate = '----myworkouts_drive_$token';
      if (!payload.contains(candidate)) return candidate;
    }
    return '----myworkouts_drive_${DateTime.now().microsecondsSinceEpoch}';
  }

  Future<String?> _cacheProfilePhoto(String? url) async {
    if (url == null || url.trim().isEmpty) return null;
    final Uri? parsed = Uri.tryParse(url.trim());
    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.host.isEmpty ||
        !_isAllowedAvatarHost(parsed.host)) {
      return null;
    }
    final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final request = await client.getUrl(parsed).timeout(_requestTimeout);
      request.followRedirects = false;
      final response = await request.close().timeout(_requestTimeout);
      if (response.statusCode != 200) return null;
      final Uint8List? bytes =
          await _readResponseBytesCapped(response, _maxAvatarBytes);
      if (bytes == null || bytes.isEmpty || !_looksLikeImageBytes(bytes)) {
        return null;
      }
      final dir = await getApplicationDocumentsDirectory();
      final File target = File('${dir.path}/google_profile_avatar.jpg');
      await target.writeAsBytes(bytes, flush: true);
      return target.path;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService._cacheProfilePhoto error: ${e.runtimeType}');
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<GoogleDriveBackupInfo?> findBackupMetadata({
    String? customWebClientId,
  }) async {
    final headers = await _getAuthHeaders(customWebClientId: customWebClientId);
    if (headers == null) return null;
    return _queryExistingBackupFile(headers);
  }

  Future<GoogleDriveBackupInfo?> _queryExistingBackupFile(
    Map<String, String> headers,
  ) async {
    final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final Uri uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': "name = '$backupFileName' and trashed = false",
        'spaces': 'drive',
        'fields': 'files(id,name,modifiedTime,size)',
        'orderBy': 'modifiedTime desc',
      });
      final req = await client.getUrl(uri).timeout(_requestTimeout);
      headers.forEach(req.headers.set);
      final resp = await req.close().timeout(_requestTimeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return null;
      }
      final Uint8List? rawBytes =
          await _readResponseBytesCapped(resp, _maxMetadataBytes);
      if (rawBytes == null) return null;
      final String body = utf8.decode(rawBytes);
      final Map<String, dynamic> data =
          jsonDecode(body) as Map<String, dynamic>;
      final List files = data['files'] as List? ?? [];
      if (files.isEmpty) return null;
      final Map<String, dynamic> first =
          Map<String, dynamic>.from(files.first as Map);
      return GoogleDriveBackupInfo(
        fileId: first['id'].toString(),
        fileName: first['name']?.toString() ?? backupFileName,
        modifiedTime: first['modifiedTime'] != null
            ? DateTime.tryParse(first['modifiedTime'].toString())
            : null,
        sizeBytes: int.tryParse(first['size']?.toString() ?? '0') ?? 0,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService._queryExistingBackupFile error: ${e.runtimeType}');
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<GoogleDriveOpResult> uploadBackup({
    required String jsonPayload,
    String? customWebClientId,
  }) async {
    try {
      final bool ready =
          await ensureInitialized(customWebClientId: customWebClientId);
      if (!ready) {
        return const GoogleDriveOpResult(
          success: false,
          needsOAuthConfig: true,
          message:
              'Google Sign-In Web OAuth Client ID (or google-services.json) is required first.',
        );
      }
      final headers =
          await _getAuthHeaders(customWebClientId: customWebClientId);
      if (headers == null) {
        return const GoogleDriveOpResult(
          success: false,
          message: 'Please sign in with Google to back up to Drive.',
        );
      }

      final existing = await _queryExistingBackupFile(headers);
      final List<int> payloadBytes = utf8.encode(jsonPayload);
      if (payloadBytes.length > _maxBackupBytes) {
        return const GoogleDriveOpResult(
          success: false,
          message: 'Backup payload exceeds the maximum allowed size.',
        );
      }
      final String boundary = _generateMultipartBoundary(jsonPayload);
      final String metadataJson = jsonEncode({
        'name': backupFileName,
        'mimeType': 'application/json',
      });

      final List<int> prefixBytes = utf8.encode(
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadataJson\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n',
      );
      final List<int> suffixBytes = utf8.encode('\r\n--$boundary--\r\n');
      final int totalLength =
          prefixBytes.length + payloadBytes.length + suffixBytes.length;

      final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
      try {
        final Uri uri = existing == null
            ? Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
                'uploadType': 'multipart',
                'fields': 'id,name,modifiedTime,size',
              })
            : Uri.https(
                'www.googleapis.com',
                '/upload/drive/v3/files/${Uri.encodeComponent(existing.fileId)}',
                {
                  'uploadType': 'multipart',
                  'fields': 'id,name,modifiedTime,size',
                },
              );
        final req = existing == null
            ? await client.postUrl(uri).timeout(_requestTimeout)
            : await client.patchUrl(uri).timeout(_requestTimeout);
        headers.forEach(req.headers.set);
        req.headers.set(
          HttpHeaders.contentTypeHeader,
          'multipart/related; boundary=$boundary',
        );
        req.headers.contentLength = totalLength;
        req.add(prefixBytes);
        req.add(payloadBytes);
        req.add(suffixBytes);

        final resp = await req.close().timeout(_requestTimeout);
        final Uint8List? rawResp =
            await _readResponseBytesCapped(resp, _maxMetadataBytes);
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          if (kDebugMode) {
            debugPrint('Drive upload failed HTTP ${resp.statusCode}');
          }
          return GoogleDriveOpResult(
            success: false,
            message: 'Drive upload failed (HTTP ${resp.statusCode}).',
          );
        }
        if (rawResp == null) {
          return const GoogleDriveOpResult(
            success: false,
            message: 'Unexpected Drive upload response.',
          );
        }
        final Map<String, dynamic> decoded =
            jsonDecode(utf8.decode(rawResp)) as Map<String, dynamic>;
        final info = GoogleDriveBackupInfo(
          fileId: decoded['id']?.toString() ?? existing?.fileId ?? '',
          fileName: decoded['name']?.toString() ?? backupFileName,
          modifiedTime: decoded['modifiedTime'] != null
              ? DateTime.tryParse(decoded['modifiedTime'].toString())
              : DateTime.now(),
          sizeBytes: int.tryParse(decoded['size']?.toString() ?? '') ??
              payloadBytes.length,
        );
        return GoogleDriveOpResult(
          success: true,
          info: info,
          message: 'Backed up to Google Drive',
        );
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService.uploadBackup error: ${MapTileConfig.redactApiKey(e.toString())}');
      }
      return const GoogleDriveOpResult(
        success: false,
        message: 'Google Drive upload failed. Check your connection and try again.',
      );
    }
  }

  Future<GoogleDriveOpResult> downloadLatestBackup({
    String? customWebClientId,
  }) async {
    try {
      final bool ready =
          await ensureInitialized(customWebClientId: customWebClientId);
      if (!ready) {
        return const GoogleDriveOpResult(
          success: false,
          needsOAuthConfig: true,
          message:
              'Google Sign-In Web OAuth Client ID (or google-services.json) is required first.',
        );
      }
      final headers =
          await _getAuthHeaders(customWebClientId: customWebClientId);
      if (headers == null) {
        return const GoogleDriveOpResult(
          success: false,
          message: 'Please sign in with Google to restore from Drive.',
        );
      }

      final existing = await _queryExistingBackupFile(headers);
      if (existing == null) {
        return const GoogleDriveOpResult(
          success: false,
          message: 'No $backupFileName found on this Google Drive account.',
        );
      }

      final HttpClient client = HttpClient()..connectionTimeout = _connectTimeout;
      try {
        final Uri uri = Uri.https(
          'www.googleapis.com',
          '/drive/v3/files/${Uri.encodeComponent(existing.fileId)}',
          {'alt': 'media'},
        );
        final req = await client.getUrl(uri).timeout(_requestTimeout);
        headers.forEach(req.headers.set);
        final resp = await req.close().timeout(_requestTimeout);
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          return GoogleDriveOpResult(
            success: false,
            message: 'Drive download failed (HTTP ${resp.statusCode}).',
          );
        }
        final Uint8List? rawBytes =
            await _readResponseBytesCapped(resp, _maxBackupBytes);
        if (rawBytes == null) {
          return const GoogleDriveOpResult(
            success: false,
            message: 'Drive backup file exceeds the maximum allowed size.',
          );
        }
        final String body = utf8.decode(rawBytes);
        return GoogleDriveOpResult(
          success: true,
          info: existing,
          payloadJson: body,
          message: 'Restored backup from Google Drive',
        );
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('GoogleDriveService.downloadLatestBackup error: ${MapTileConfig.redactApiKey(e.toString())}');
      }
      return const GoogleDriveOpResult(
        success: false,
        message: 'Google Drive download failed. Check your connection and try again.',
      );
    }
  }
}
