import 'dart:convert';
import 'dart:io';

import 'package:brutal_wallz/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('AppVersion', () {
    test('parses v-prefixed SemVer with build number', () {
      final v = AppVersion.tryParse('v1.2.3+42');
      expect(v, isNotNull);
      expect(v!.versionName, '1.2.3');
      expect(v.buildNumber, 42);
      expect(v.displayString, 'v1.2.3+42');
    });

    test('parses v-prefixed SemVer without build number', () {
      final v = AppVersion.tryParse('v2.0.1');
      expect(v, isNotNull);
      expect(v!.versionName, '2.0.1');
      expect(v.buildNumber, 0);
      expect(v.displayString, 'v2.0.1');
    });

    test('parses -b build suffix', () {
      final v = AppVersion.tryParse('v1.0.0-b15');
      expect(v, isNotNull);
      expect(v!.versionName, '1.0.0');
      expect(v.buildNumber, 15);
    });

    test('returns null for malformed tags', () {
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('latest'), isNull);
      expect(AppVersion.tryParse('release-abc'), isNull);
    });

    test('compares semantic version and build numbers correctly', () {
      const v100b1 = AppVersion(versionName: '1.0.0', buildNumber: 1);
      const v100b2 = AppVersion(versionName: '1.0.0', buildNumber: 2);
      const v101b0 = AppVersion(versionName: '1.0.1', buildNumber: 0);
      const v200b0 = AppVersion(versionName: '2.0.0', buildNumber: 0);

      expect(v100b2.isNewerThan(v100b1), isTrue);
      expect(v100b1.isNewerThan(v100b2), isFalse);
      expect(v101b0.isNewerThan(v100b2), isTrue);
      expect(v200b0.isNewerThan(v101b0), isTrue);
      expect(v100b1.isNewerThan(v100b1), isFalse);
    });
  });

  group('UpdateService.checkForUpdate', () {
    test('returns available when remote release has newer build and APK', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.0+12',
            'body': 'Fix splash icon clipping',
            'assets': [
              {
                'name': 'brutal_wallz-v1.0.0+12.apk',
                'browser_download_url':
                    'https://github.com/upmanyu430/brutal_wallz/releases/download/v1.0.0+12/brutal_wallz.apk',
                'size': 20971520,
              }
            ],
          }),
          200,
        );
      });

      final service = UpdateService(
        client: mockClient,
        currentVersionLoader: () async =>
            const AppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateCheckStatus.available);
      expect(result.update, isNotNull);
      expect(result.update!.version,
          const AppVersion(versionName: '1.0.0', buildNumber: 12));
      expect(result.update!.releaseNotes, 'Fix splash icon clipping');
      expect(result.update!.fileSizeMb, closeTo(20.0, 0.01));
    });

    test('returns upToDate when installed version matches latest release', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.0.0+5',
            'body': 'Current release',
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url': 'https://example.com/app-release.apk',
                'size': 1024,
              }
            ],
          }),
          200,
        );
      });

      final service = UpdateService(
        client: mockClient,
        currentVersionLoader: () async =>
            const AppVersion(versionName: '1.0.0', buildNumber: 5),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateCheckStatus.upToDate);
      expect(result.currentVersion,
          const AppVersion(versionName: '1.0.0', buildNumber: 5));
    });

    test('returns error when release has no APK asset', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.1.0',
            'body': 'Source only',
            'assets': [],
          }),
          200,
        );
      });

      final service = UpdateService(
        client: mockClient,
        currentVersionLoader: () async =>
            const AppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateCheckStatus.error);
      expect(result.errorMessage, contains('APK'));
    });

    test('returns rate limit error on HTTP 403', () async {
      final mockClient = MockClient((_) async => http.Response('Forbidden', 403));

      final service = UpdateService(
        client: mockClient,
        currentVersionLoader: () async =>
            const AppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateCheckStatus.error);
      expect(result.errorMessage, contains('rate limit'));
    });

    test('returns error on HTTP 404 when no releases exist', () async {
      final mockClient = MockClient((_) async => http.Response('Not Found', 404));

      final service = UpdateService(
        client: mockClient,
        currentVersionLoader: () async =>
            const AppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      final result = await service.checkForUpdate();
      expect(result.status, UpdateCheckStatus.error);
      expect(result.errorMessage, contains('No published releases'));
    });
  });

  group('UpdateService.downloadApk', () {
    test('streams APK bytes and reports progress', () async {
      final tempDir = await Directory.systemTemp.createTemp('brutal_wallz_test_');
      addTearDown(() {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final payload = List<int>.generate(1024, (i) => i % 256);
      final mockClient = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream.fromIterable([
            payload.sublist(0, 512),
            payload.sublist(512),
          ]),
          200,
          contentLength: payload.length,
        );
      });

      final service = UpdateService(
        client: mockClient,
        cacheDirectoryLoader: () async => tempDir,
      );

      final progressEvents = <int>[];
      final file = await service.downloadApk(
        'https://example.com/app.apk',
        onProgress: (received, total) {
          progressEvents.add(received);
        },
      );

      expect(file.existsSync(), isTrue);
      expect(file.readAsBytesSync(), payload);
      expect(progressEvents, [512, 1024]);
    });
  });
}
