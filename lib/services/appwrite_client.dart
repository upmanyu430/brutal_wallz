import 'package:appwrite/appwrite.dart';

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
}
