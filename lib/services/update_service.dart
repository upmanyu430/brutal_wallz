import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Semantic version paired with an Android build number (versionCode).
class AppVersion implements Comparable<AppVersion> {
  const AppVersion({
    required this.versionName,
    this.buildNumber = 0,
  });

  final String versionName;
  final int buildNumber;

  String get displayString =>
      buildNumber > 0 ? 'v$versionName+$buildNumber' : 'v$versionName';

  /// Parses tags such as `v1.0.1`, `1.0.1+42`, or `v1.0.0-b42`.
  static AppVersion? tryParse(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '');
    if (cleaned.isEmpty) return null;

    final match =
        RegExp(r'^(\d+\.\d+\.\d+)(?:(?:\+|-b|-B|b|B)(\d+))?').firstMatch(cleaned);
    if (match == null) return null;

    final name = match.group(1)!;
    final build = int.tryParse(match.group(2) ?? '') ?? 0;
    return AppVersion(versionName: name, buildNumber: build);
  }

  List<int> get _parts {
    final nums = versionName.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    while (nums.length < 3) {
      nums.add(0);
    }
    return nums;
  }

  @override
  int compareTo(AppVersion other) {
    final a = _parts;
    final b = other._parts;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i].compareTo(b[i]);
    }
    return buildNumber.compareTo(other.buildNumber);
  }

  bool isNewerThan(AppVersion other) => compareTo(other) > 0;

  @override
  String toString() => displayString;

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.versionName == versionName &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(versionName, buildNumber);
}

/// Metadata for an available GitHub Release APK update.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.fileSizeBytes,
  });

  final AppVersion version;
  final String tagName;
  final String releaseNotes;
  final String downloadUrl;
  final int fileSizeBytes;

  double get fileSizeMb => fileSizeBytes / (1024 * 1024);
}

enum UpdateCheckStatus {
  upToDate,
  available,
  error,
}

class UpdateCheckResult {
  const UpdateCheckResult._({
    required this.status,
    this.currentVersion,
    this.update,
    this.errorMessage,
  });

  const UpdateCheckResult.upToDate(AppVersion currentVersion)
      : this._(
          status: UpdateCheckStatus.upToDate,
          currentVersion: currentVersion,
        );

  const UpdateCheckResult.available({
    required AppVersion currentVersion,
    required UpdateInfo update,
  }) : this._(
          status: UpdateCheckStatus.available,
          currentVersion: currentVersion,
          update: update,
        );

  const UpdateCheckResult.error(String message)
      : this._(
          status: UpdateCheckStatus.error,
          errorMessage: message,
        );

  final UpdateCheckStatus status;
  final AppVersion? currentVersion;
  final UpdateInfo? update;
  final String? errorMessage;
}

/// Checks GitHub Releases for newer APKs, streams downloads with progress,
/// and delegates installation to the native Android `app_updater` channel.
class UpdateService {
  UpdateService({
    http.Client? client,
    Future<AppVersion> Function()? currentVersionLoader,
    Future<Directory> Function()? cacheDirectoryLoader,
  })  : _client = client ?? http.Client(),
        _currentVersionLoader = currentVersionLoader,
        _cacheDirectoryLoader = cacheDirectoryLoader ?? getTemporaryDirectory;

  static const String repoOwner = 'upmanyu430';
  static const String repoName = 'brutal_wallz';
  static const String latestReleaseUrl =
      'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';

  static const MethodChannel _channel = MethodChannel('app_updater');

  final http.Client _client;
  final Future<AppVersion> Function()? _currentVersionLoader;
  final Future<Directory> Function() _cacheDirectoryLoader;

  /// Reads the currently installed app version from the Android package manager.
  Future<AppVersion> getInstalledVersion() async {
    if (_currentVersionLoader != null) {
      return _currentVersionLoader();
    }
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getAppVersion');
      final versionName = (result?['versionName'] as String?)?.trim();
      final versionCode = (result?['versionCode'] as int?) ?? 0;
      if (versionName != null && versionName.isNotEmpty) {
        return AppVersion(versionName: versionName, buildNumber: versionCode);
      }
    } on PlatformException {
      // Fall back to default below on unsupported platforms or test harnesses.
    } on MissingPluginException {
      // Non-Android environment or unit test.
    }
    return const AppVersion(versionName: '1.0.0', buildNumber: 1);
  }

  /// Queries GitHub Releases for the latest release containing an `.apk` asset.
  Future<UpdateCheckResult> checkForUpdate() async {
    final current = await getInstalledVersion();

    try {
      final response = await _client
          .get(
            Uri.parse(latestReleaseUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 404) {
        return const UpdateCheckResult.error(
          'No published releases found on GitHub yet.',
        );
      }
      if (response.statusCode == 403 || response.statusCode == 429) {
        return const UpdateCheckResult.error(
          'GitHub rate limit reached. Try again later.',
        );
      }
      if (response.statusCode != 200) {
        return UpdateCheckResult.error(
          'Could not check for updates (HTTP ${response.statusCode}).',
        );
      }

      final dynamic decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult.error('Invalid response from GitHub.');
      }

      final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
      final remoteVersion = AppVersion.tryParse(tagName);
      if (remoteVersion == null) {
        return const UpdateCheckResult.error(
          'Latest release has an unrecognized version tag.',
        );
      }

      final assets = decoded['assets'];
      Map<String, dynamic>? apkAsset;
      if (assets is List) {
        for (final item in assets) {
          if (item is Map<String, dynamic>) {
            final name = (item['name'] as String?)?.toLowerCase() ?? '';
            if (name.endsWith('.apk')) {
              apkAsset = item;
              break;
            }
          }
        }
      }

      if (apkAsset == null) {
        return const UpdateCheckResult.error(
          'Latest release does not contain an APK file.',
        );
      }

      final downloadUrl = (apkAsset['browser_download_url'] as String?)?.trim() ?? '';
      if (downloadUrl.isEmpty) {
        return const UpdateCheckResult.error(
          'Latest release APK URL is missing.',
        );
      }

      if (!remoteVersion.isNewerThan(current)) {
        return UpdateCheckResult.upToDate(current);
      }

      final releaseNotes = (decoded['body'] as String?)?.trim() ?? '';
      final fileSizeBytes = (apkAsset['size'] as int?) ?? 0;

      return UpdateCheckResult.available(
        currentVersion: current,
        update: UpdateInfo(
          version: remoteVersion,
          tagName: tagName,
          releaseNotes: releaseNotes,
          downloadUrl: downloadUrl,
          fileSizeBytes: fileSizeBytes,
        ),
      );
    } on SocketException {
      return const UpdateCheckResult.error('No internet connection.');
    } on FormatException {
      return const UpdateCheckResult.error('Failed to parse GitHub release data.');
    } catch (e) {
      return UpdateCheckResult.error('Update check failed: $e');
    }
  }

  /// Downloads the APK to `<cacheDir>/updates/brutal_wallz_update.apk`.
  Future<File> downloadApk(
    String downloadUrl, {
    int expectedBytes = 0,
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    final cacheDir = await _cacheDirectoryLoader();
    final updatesDir = Directory('${cacheDir.path}/updates');
    if (!updatesDir.existsSync()) {
      updatesDir.createSync(recursive: true);
    }

    final targetFile = File('${updatesDir.path}/brutal_wallz_update.apk');
    if (targetFile.existsSync()) {
      targetFile.deleteSync();
    }

    final request = http.Request('GET', Uri.parse(downloadUrl));
    final streamedResponse =
        await _client.send(request).timeout(const Duration(seconds: 30));

    if (streamedResponse.statusCode != 200) {
      throw HttpException(
        'Failed to download APK (HTTP ${streamedResponse.statusCode}).',
      );
    }

    final totalBytes = streamedResponse.contentLength ?? expectedBytes;
    var receivedBytes = 0;
    final sink = targetFile.openWrite();

    try {
      await for (final chunk in streamedResponse.stream) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        onProgress?.call(receivedBytes, totalBytes);
      }
      await sink.flush();
      await sink.close();
      return targetFile;
    } catch (e) {
      await sink.close();
      if (targetFile.existsSync()) {
        targetFile.deleteSync();
      }
      rethrow;
    }
  }

  /// Checks whether the app is allowed to request APK installations (Android 8+).
  Future<bool> canInstallPackages() async {
    try {
      final allowed = await _channel.invokeMethod<bool>('canInstallPackages');
      return allowed ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android's "Install unknown apps" settings page for this app.
  Future<bool> openInstallPermissionSettings() async {
    try {
      final opened =
          await _channel.invokeMethod<bool>('openInstallPermissionSettings');
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Launches the Android system package installer for [apkPath].
  Future<bool> installApk(String apkPath) async {
    final result = await _channel.invokeMethod<bool>(
      'installApk',
      {'path': apkPath},
    );
    return result ?? false;
  }
}
