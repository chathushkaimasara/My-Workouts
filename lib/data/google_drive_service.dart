import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';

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

    if (_initialized) {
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
      return GoogleAuthResult(
        success: false,
        message: 'Google Sign-In failed: $e',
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
      debugPrint('GoogleDriveService.signOut error: $e');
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

  Future<String?> _cacheProfilePhoto(String? url) async {
    if (url == null || url.trim().isEmpty) return null;
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) return null;
      final List<int> bytes = await consolidateHttpClientResponseBytes(response);
      if (bytes.isEmpty) return null;
      final dir = await getApplicationDocumentsDirectory();
      final File target = File('${dir.path}/google_profile_avatar.jpg');
      await target.writeAsBytes(bytes, flush: true);
      return target.path;
    } catch (e) {
      debugPrint('GoogleDriveService._cacheProfilePhoto error: $e');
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
    final HttpClient client = HttpClient();
    try {
      final Uri uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
        'q': "name = '$backupFileName' and trashed = false",
        'spaces': 'drive',
        'fields': 'files(id,name,modifiedTime,size)',
        'orderBy': 'modifiedTime desc',
      });
      final req = await client.getUrl(uri);
      headers.forEach(req.headers.set);
      final resp = await req.close();
      final body = await utf8.decoder.bind(resp).join();
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return null;
      }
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
      debugPrint('GoogleDriveService._queryExistingBackupFile error: $e');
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
      final String boundary =
          '----myworkouts_drive_${DateTime.now().millisecondsSinceEpoch}';
      final String metadataJson = jsonEncode({
        'name': backupFileName,
        'mimeType': 'application/json',
      });

      final String multipartBody =
          '--$boundary\r\n'
          'Content-Type: application/json; charset=UTF-8\r\n\r\n'
          '$metadataJson\r\n'
          '--$boundary\r\n'
          'Content-Type: application/json\r\n\r\n'
          '$jsonPayload\r\n'
          '--$boundary--\r\n';
      final List<int> bodyBytes = utf8.encode(multipartBody);

      final HttpClient client = HttpClient();
      try {
        final Uri uri = existing == null
            ? Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
                'uploadType': 'multipart',
                'fields': 'id,name,modifiedTime,size',
              })
            : Uri.https(
                'www.googleapis.com',
                '/upload/drive/v3/files/${existing.fileId}',
                {
                  'uploadType': 'multipart',
                  'fields': 'id,name,modifiedTime,size',
                },
              );
        final req = existing == null
            ? await client.postUrl(uri)
            : await client.patchUrl(uri);
        headers.forEach(req.headers.set);
        req.headers.set(
          HttpHeaders.contentTypeHeader,
          'multipart/related; boundary=$boundary',
        );
        req.headers.contentLength = bodyBytes.length;
        req.add(bodyBytes);

        final resp = await req.close();
        final respText = await utf8.decoder.bind(resp).join();
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          return GoogleDriveOpResult(
            success: false,
            message: 'Drive upload failed (${resp.statusCode}): $respText',
          );
        }
        final Map<String, dynamic> decoded =
            jsonDecode(respText) as Map<String, dynamic>;
        final info = GoogleDriveBackupInfo(
          fileId: decoded['id']?.toString() ?? existing?.fileId ?? '',
          fileName: decoded['name']?.toString() ?? backupFileName,
          modifiedTime: decoded['modifiedTime'] != null
              ? DateTime.tryParse(decoded['modifiedTime'].toString())
              : DateTime.now(),
          sizeBytes: int.tryParse(decoded['size']?.toString() ?? '') ??
              utf8.encode(jsonPayload).length,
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
      return GoogleDriveOpResult(
        success: false,
        message: 'Google Drive upload error: $e',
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

      final HttpClient client = HttpClient();
      try {
        final Uri uri = Uri.https(
          'www.googleapis.com',
          '/drive/v3/files/${existing.fileId}',
          {'alt': 'media'},
        );
        final req = await client.getUrl(uri);
        headers.forEach(req.headers.set);
        final resp = await req.close();
        final body = await utf8.decoder.bind(resp).join();
        if (resp.statusCode < 200 || resp.statusCode >= 300) {
          return GoogleDriveOpResult(
            success: false,
            message: 'Drive download failed (${resp.statusCode})',
          );
        }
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
      return GoogleDriveOpResult(
        success: false,
        message: 'Google Drive download error: $e',
      );
    }
  }
}
