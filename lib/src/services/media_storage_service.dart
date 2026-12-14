import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;

class MediaStorageConfig {
  const MediaStorageConfig({
    this.provider = 'firebase',
    this.supabaseUrl = '',
    this.supabaseKey = '',
  });

  static const environment = MediaStorageConfig(
    provider: String.fromEnvironment(
      'STORAGE_PROVIDER',
      defaultValue: 'supabase',
    ),
    supabaseUrl: String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://ddgwxguxxbbtcqyilcpj.supabase.co',
    ),
    // A publishable key is client-side configuration, not an admin credential.
    supabaseKey: String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_p7spHkIvktZNyo9lbXgaYg_hPA6vnqB',
    ),
  );

  final String provider, supabaseUrl, supabaseKey;
  bool get usesSupabase => provider == 'supabase';
  int get maxVideoBytes => (usesSupabase ? 50 : 100) * 1024 * 1024;
  String get videoLimitLabel => usesSupabase ? '50 MB' : '100 MB';

  void validate() {
    if (provider != 'firebase' && provider != 'supabase') {
      throw const MediaStorageException(
        'Unknown storage provider. Use firebase or supabase.',
      );
    }
    if (!usesSupabase) return;
    final uri = Uri.tryParse(supabaseUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        supabaseKey.isEmpty) {
      throw const MediaStorageException(
        'Supabase storage is not configured. Add the project URL and publishable key to the build configuration.',
      );
    }
    if (supabaseKey.startsWith('sb_secret_')) {
      throw const MediaStorageException(
        'Use a publishable key, never a secret or service-role key in the app.',
      );
    }
    if (!supabaseKey.startsWith('sb_publishable_')) {
      try {
        final payload =
            jsonDecode(
                  utf8.decode(
                    base64Url.decode(
                      base64Url.normalize(supabaseKey.split('.')[1]),
                    ),
                  ),
                )
                as Map<String, dynamic>;
        if (payload['role'] != 'anon') throw const FormatException();
      } catch (_) {
        throw const MediaStorageException(
          'Use a Supabase publishable key or legacy anon key.',
        );
      }
    }
  }
}

class MediaStorageException implements Exception {
  const MediaStorageException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Firebase remains responsible for identity and Firestore data. Only file
/// storage changes. Existing URLs are deliberately left untouched.
class MediaStorageService {
  MediaStorageService({
    this.config = MediaStorageConfig.environment,
    http.Client Function()? clientFactory,
    Future<String> Function(String userId)? firebaseToken,
  }) : _clientFactory = clientFactory ?? http.Client.new,
       _firebaseToken = firebaseToken ?? _currentFirebaseToken;

  final MediaStorageConfig config;
  final http.Client Function() _clientFactory;
  final Future<String> Function(String userId) _firebaseToken;

  static Future<String> _currentFirebaseToken(String userId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != userId || user.isAnonymous) {
      throw const MediaStorageException('Sign in again before uploading.');
    }
    final result = await user.getIdTokenResult(true);
    if (result.token == null || result.token!.isEmpty) {
      throw const MediaStorageException(
        'Could not refresh your login. Sign in again before uploading.',
      );
    }
    // Supabase verifies this token. Storage RLS checks its Firebase project
    // and subject, so new registered users do not need a custom role claim.
    return result.token!;
  }

  static String uploadErrorMessage(int status, String body, String bucket) {
    String detail = '';
    try {
      final data = jsonDecode(body);
      if (data is Map) {
        detail =
            '${data['code'] ?? ''} ${data['error'] ?? ''} ${data['message'] ?? ''}'
                .toLowerCase();
      }
    } catch (_) {
      // Do not expose raw response bodies or credentials in user-facing errors.
    }
    if (detail.contains('nosuchbucket') ||
        detail.contains('bucket not found')) {
      return 'The upload storage is not ready. The $bucket bucket must be created in Supabase.';
    }
    if (status == 401 ||
        detail.contains('jwt') ||
        detail.contains('invalid token')) {
      return 'Supabase could not verify your login. Check the Firebase authentication integration for project lapareel.';
    }
    if (status == 413 ||
        detail.contains('entitytoolarge') ||
        detail.contains('maximum allowed size')) {
      return 'This video exceeds the storage upload limit. Choose a smaller file.';
    }
    if (status == 403 ||
        detail.contains('row-level security') ||
        detail.contains('unauthorized')) {
      return 'Supabase denied the upload. The storage owner permissions need to be configured.';
    }
    return 'Supabase upload failed ($status). Please try again or check the project storage logs.';
  }

  Future<String> uploadVideo({
    required String userId,
    required String videoId,
    required Uint8List bytes,
    required String fileName,
    void Function(double?)? onProgress,
  }) {
    final extension = fileName.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    return _upload(
      userId: userId,
      fileName: '$videoId.$extension',
      bytes: bytes,
      kind: 'videos',
      maxBytes: config.maxVideoBytes,
      contentType: extension == 'mov' ? 'video/quicktime' : 'video/mp4',
      onProgress: onProgress,
    );
  }

  // Covers share the existing image bucket and its owner-scoped permissions.
  Future<String> uploadVideoCover({
    required String userId,
    required Uint8List bytes,
    required String fileName,
  }) => uploadProfilePhoto(userId: userId, bytes: bytes, fileName: fileName);

  Future<String> uploadProfilePhoto({
    required String userId,
    required Uint8List bytes,
    required String fileName,
  }) {
    var extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    if (extension == 'jpeg') extension = 'jpg';
    if (!['jpg', 'png', 'webp', 'heic', 'heif'].contains(extension)) {
      throw const MediaStorageException(
        'Choose a JPG, PNG, WebP, HEIC or HEIF profile photo.',
      );
    }
    return _upload(
      userId: userId,
      fileName: '${DateTime.now().microsecondsSinceEpoch}.$extension',
      bytes: bytes,
      kind: 'profile_photos',
      maxBytes: 5 * 1024 * 1024,
      contentType: extension == 'jpg' ? 'image/jpeg' : 'image/$extension',
    );
  }

  Future<String> _upload({
    required String userId,
    required String fileName,
    required Uint8List bytes,
    required String kind,
    required int maxBytes,
    required String contentType,
    void Function(double?)? onProgress,
  }) async {
    config.validate();
    if (userId.isEmpty ||
        userId.contains('/') ||
        userId == '.' ||
        userId == '..' ||
        fileName.contains('/') ||
        fileName.contains('\\')) {
      throw const MediaStorageException('Invalid upload path.');
    }
    if (bytes.isEmpty || bytes.length >= maxBytes) {
      throw MediaStorageException(
        'Choose a non-empty file smaller than ${maxBytes ~/ (1024 * 1024)} MB.',
      );
    }
    if (!config.usesSupabase) {
      final ref = FirebaseStorage.instance.ref('$kind/$userId/$fileName');
      final task = ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      final subscription = task.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress?.call(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      });
      try {
        await task;
      } finally {
        await subscription.cancel();
      }
      return ref.getDownloadURL();
    }

    final token = await _firebaseToken(userId);
    final bucket = kind == 'videos' ? 'lapareel-videos' : 'lapareel-profiles';
    final base = config.supabaseUrl.replaceFirst(RegExp(r'/$'), '');
    final path =
        '$bucket/${Uri.encodeComponent(userId)}/${Uri.encodeComponent(fileName)}';
    final client = _clientFactory();
    onProgress?.call(null);
    try {
      final response = await client
          .post(
            Uri.parse('$base/storage/v1/object/$path'),
            headers: {
              'apikey': config.supabaseKey,
              'Authorization': 'Bearer $token',
              'Content-Type': contentType,
              'x-upsert': 'false',
            },
            body: bytes,
          )
          .timeout(const Duration(minutes: 3));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw MediaStorageException(
          uploadErrorMessage(response.statusCode, response.body, bucket),
        );
      }
      onProgress?.call(1);
      return '$base/storage/v1/object/public/$path';
    } on TimeoutException {
      throw const MediaStorageException(
        'Upload timed out. Check your connection and try a smaller video.',
      );
    } finally {
      client.close();
    }
  }
}
