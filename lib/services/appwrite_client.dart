import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as appwrite_models;
import 'package:brutal_wallz/models/wallpaper_model.dart';

/// Shared Appwrite client configuration for Brutal Wallz.
class AppwriteClient {
  AppwriteClient._();

  static const String endpoint = 'https://sgp.cloud.appwrite.io/v1';
  static const String projectId = '6b280bb3003053c7a374';
  static const String wallpapersBucketId = 'wallpapers';

  static final Client client = Client()
    ..setEndpoint(endpoint)
    ..setProject(projectId);

  static final Storage storage = Storage(client);

  /// Builds the public view URL for a file in [wallpapersBucketId].
  static String fileViewUrl(String fileId) =>
      '$endpoint/storage/buckets/$wallpapersBucketId/files/$fileId/view?project=$projectId';

  /// Fetches all image files from [wallpapersBucketId], newest first.
  static Future<List<WallpaperModel>> fetchRemoteWallpapers({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final results = <WallpaperModel>[];
    String? cursor;
    const pageSize = 100;

    while (true) {
      final queries = <String>[
        Query.orderDesc('\$createdAt'),
        Query.limit(pageSize),
        if (cursor != null) Query.cursorAfter(cursor),
      ];

      final appwrite_models.FileList page = await storage
          .listFiles(bucketId: wallpapersBucketId, queries: queries)
          .timeout(timeout);

      if (page.files.isEmpty) break;

      for (final file in page.files) {
        if (file.mimeType.isNotEmpty && !file.mimeType.startsWith('image/')) {
          continue;
        }
        final url = fileViewUrl(file.$id);
        results.add(
          WallpaperModel(
            id: file.$id,
            title: _formatTitle(file.name, fallbackId: file.$id),
            cat: 'general',
            imageUrl: url,
            thumbnailUrl: url,
          ),
        );
      }

      if (page.files.length < pageSize) break;
      cursor = page.files.last.$id;
    }

    return results;
  }

  static String _formatTitle(String fileName, {required String fallbackId}) {
    final dotIndex = fileName.lastIndexOf('.');
    final base = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
    final cleaned = base.replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return cleaned.isEmpty ? fallbackId : cleaned;
  }
}
