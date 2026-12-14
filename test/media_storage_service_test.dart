import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lapareel/src/services/media_storage_service.dart';

void main() {
  test('Supabase HTTP 400 preserves the actual missing-bucket diagnosis', () {
    expect(
      MediaStorageService.uploadErrorMessage(
        400,
        '{"code":"NoSuchBucket","message":"Bucket not found"}',
        'lapareel-videos',
      ),
      contains('lapareel-videos bucket must be created'),
    );
    expect(
      MediaStorageService.uploadErrorMessage(
        400,
        '{"message":"new row violates row-level security policy"}',
        'lapareel-videos',
      ),
      contains('owner permissions'),
    );
    expect(
      MediaStorageService.uploadErrorMessage(
        500,
        'private upstream body',
        'lapareel-videos',
      ),
      isNot(contains('private upstream body')),
    );
  });

  const config = MediaStorageConfig(
    provider: 'supabase',
    supabaseUrl: 'https://example.supabase.co',
    supabaseKey: 'sb_publishable_test',
  );

  test('Firebase remains selectable with its original video limit', () {
    const firebase = MediaStorageConfig(provider: 'firebase');
    firebase.validate();
    expect(firebase.usesSupabase, isFalse);
    expect(firebase.maxVideoBytes, 100 * 1024 * 1024);
    expect(config.maxVideoBytes, 50 * 1024 * 1024);
  });

  test('invalid config and privileged keys fail closed', () {
    expect(
      () => const MediaStorageConfig(provider: 'other').validate(),
      throwsA(isA<MediaStorageException>()),
    );
    expect(
      () => const MediaStorageConfig(provider: 'supabase').validate(),
      throwsA(isA<MediaStorageException>()),
    );
    for (final key in [
      'sb_secret_admin',
      'header.${base64Url.encode(utf8.encode('{"role":"service_role"}'))}.signature',
    ]) {
      expect(
        () => MediaStorageConfig(
          provider: 'supabase',
          supabaseUrl: config.supabaseUrl,
          supabaseKey: key,
        ).validate(),
        throwsA(isA<MediaStorageException>()),
      );
    }
  });

  test(
    'uploads use Firebase bearer token and owner folder, returning a playback URL',
    () async {
      final progress = <double?>[];
      final service = MediaStorageService(
        config: config,
        firebaseToken: (uid) async {
          expect(uid, 'firebase-user');
          return 'firebase-token';
        },
        clientFactory: () => MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url.path,
            '/storage/v1/object/lapareel-videos/firebase-user/reel.mov',
          );
          expect(request.headers['Authorization'], 'Bearer firebase-token');
          expect(request.headers['apikey'], 'sb_publishable_test');
          expect(request.headers['Content-Type'], 'video/quicktime');
          expect(request.headers['x-upsert'], 'false');
          expect(request.bodyBytes, [1, 2, 3]);
          return http.Response('{}', 200);
        }),
      );
      final url = await service.uploadVideo(
        userId: 'firebase-user',
        videoId: 'reel',
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'camera.MOV',
        onProgress: progress.add,
      );
      expect(
        url,
        'https://example.supabase.co/storage/v1/object/public/lapareel-videos/firebase-user/reel.mov',
      );
      expect(progress, [null, 1.0]);
    },
  );

  test(
    'photo uploads go to profile bucket with normalized JPEG content type',
    () async {
      final service = MediaStorageService(
        config: config,
        firebaseToken: (_) async => 'token',
        clientFactory: () => MockClient((request) async {
          expect(
            request.url.path,
            startsWith('/storage/v1/object/lapareel-profiles/owner/'),
          );
          expect(request.url.path, endsWith('.jpg'));
          expect(request.headers['Content-Type'], 'image/jpeg');
          return http.Response('{}', 200);
        }),
      );
      await service.uploadProfilePhoto(
        userId: 'owner',
        bytes: Uint8List.fromList([1]),
        fileName: 'photo.jpeg',
      );
    },
  );

  test(
    'video covers use owner-scoped image storage and return a public URL',
    () async {
      final service = MediaStorageService(
        config: config,
        firebaseToken: (_) async => 'token',
        clientFactory: () => MockClient((request) async {
          expect(
            request.url.path,
            startsWith('/storage/v1/object/lapareel-profiles/owner/'),
          );
          expect(request.headers['Content-Type'], 'image/png');
          expect(request.headers['Authorization'], 'Bearer token');
          return http.Response('{}', 200);
        }),
      );
      final url = await service.uploadVideoCover(
        userId: 'owner',
        bytes: Uint8List.fromList([1]),
        fileName: 'cover.png',
      );
      expect(
        url,
        startsWith(
          'https://example.supabase.co/storage/v1/object/public/lapareel-profiles/owner/',
        ),
      );
    },
  );

  test('rejected uploads do not return successful URLs', () async {
    final service = MediaStorageService(
      config: config,
      firebaseToken: (_) async => 'token',
      clientFactory: () =>
          MockClient((_) async => http.Response('denied', 403)),
    );
    await expectLater(
      service.uploadVideo(
        userId: 'owner',
        videoId: 'reel',
        bytes: Uint8List.fromList([1]),
        fileName: 'clip.mp4',
      ),
      throwsA(isA<MediaStorageException>()),
    );
  });

  test(
    'empty, oversized and invalid paths are rejected before network requests',
    () async {
      final service = MediaStorageService(
        config: config,
        firebaseToken: (_) async =>
            throw StateError('Network should not be reached'),
      );
      for (final bytes in [Uint8List(0), Uint8List(config.maxVideoBytes)]) {
        await expectLater(
          service.uploadVideo(
            userId: 'owner',
            videoId: 'reel',
            bytes: bytes,
            fileName: 'clip.mp4',
          ),
          throwsA(isA<MediaStorageException>()),
        );
      }
      await expectLater(
        service.uploadVideo(
          userId: '../other',
          videoId: 'reel',
          bytes: Uint8List.fromList([1]),
          fileName: 'clip.mp4',
        ),
        throwsA(isA<MediaStorageException>()),
      );
    },
  );
}
