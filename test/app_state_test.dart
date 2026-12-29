import 'package:flutter_test/flutter_test.dart';
import 'package:brutal_wallz/globals/app_state.dart';
import 'package:brutal_wallz/models/wallpaper_model.dart';

/// Unit tests for [AppState] verifying wallpaper bundle loading,
/// error management, and caching mechanisms.
void main() {
  // Ensure test widget environment is initialized before accessing rootBundle assets
  TestWidgetsFlutterBinding.ensureInitialized();

  test('test fetchWallpapers loads offline wallpapers successfully', () async {
    final state = AppState(remoteFetcher: () async => []);

    // Trigger wallpaper fetch from bundled assets
    await state.fetchWallpapers();

    // Verify successful fetch state
    expect(state.error, isNull);
    expect(state.wallpapers.isNotEmpty, isTrue);
    expect(state.isLoading, isFalse);
    expect(state.wallpapers.length, greaterThanOrEqualTo(20));

    // Verify structure and paths of the first wallpaper item
    final first = state.wallpapers.first;
    expect(first.id, isNotEmpty);
    expect(first.title, isNotEmpty);
    expect(first.cat, isNotEmpty);
    expect(first.imageUrl, startsWith('https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/'));
    expect(first.thumbnailUrl, startsWith('https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/'));
  });

  test('fetchWallpapers does not reload if already populated', () async {
    final state = AppState(remoteFetcher: () async => []);

    // First fetch loads the initial wallpaper list
    await state.fetchWallpapers();
    final count = state.wallpapers.length;

    // Subsequent fetch should short-circuit and avoid duplicate loading
    await state.fetchWallpapers();
    expect(state.wallpapers.length, count);
  });

  test('loadMore and refreshWallpapers methods complete successfully', () async {
    final state = AppState(remoteFetcher: () async => []);
    await expectLater(state.loadMore(), completes);
    await expectLater(state.refreshWallpapers(), completes);
  });

  test('loadMore increments currentPage and appends unique slice of wallpapers',
      () async {
    final state = AppState(remoteFetcher: () async => []);
    await state.fetchWallpapers();
    final initialCount = state.wallpapers.length;
    expect(initialCount, 24);
    expect(state.allWallpapers.length, greaterThan(initialCount));
    expect(state.hasMore, isTrue);
    expect(state.currentPage, 1);
    expect(state.isFetchingMore, isFalse);

    final future = state.loadMore();
    expect(state.isFetchingMore, isTrue);
    await future;

    expect(state.isFetchingMore, isFalse);
    expect(state.currentPage, 2);
    expect(state.wallpapers.length, initialCount + 18);

    // Exhaust remaining pages and verify no duplicates are ever added
    while (state.hasMore) {
      await state.loadMore();
    }
    expect(state.wallpapers.length, state.allWallpapers.length);
    final uniqueUrls = state.wallpapers.map((w) => w.imageUrl).toSet();
    expect(uniqueUrls.length, state.wallpapers.length);

    // Subsequent loadMore when hasMore is false is a no-op
    final pageBefore = state.currentPage;
    await state.loadMore();
    expect(state.currentPage, pageBefore);
    expect(state.wallpapers.length, state.allWallpapers.length);
  });

  test('loadMore short-circuits when isLoading or isFetchingMore is true', () async {
    final state = AppState(remoteFetcher: () async => []);
    state.isLoading = true;
    await state.loadMore();
    expect(state.currentPage, 1);
    expect(state.isFetchingMore, isFalse);
  });

  test('refreshWallpapers resets currentPage and reloads initial wallpapers', () async {
    final state = AppState(remoteFetcher: () async => []);
    await state.fetchWallpapers();
    final initialCount = state.wallpapers.length;

    // Simulate paginated state
    await state.loadMore();
    expect(state.currentPage, 2);
    expect(state.wallpapers.length, initialCount + 18);

    // Refresh collection
    await state.refreshWallpapers();
    expect(state.currentPage, 1);
    expect(state.wallpapers.length, initialCount);
    expect(state.isLoading, isFalse);
    expect(state.isFetchingMore, isFalse);
  });

  test('fetchWallpapers merges remote Appwrite wallpapers newest-first with local tags',
      () async {
    const newRemote = WallpaperModel(
      id: 'brand_new_wall',
      title: 'brand new wall',
      cat: 'general',
      imageUrl:
          'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/brand_new_wall/view?project=6b280bb3003053c7a374',
      thumbnailUrl:
          'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/brand_new_wall/view?project=6b280bb3003053c7a374',
    );
    const knownRemote = WallpaperModel(
      id: '11164',
      title: '11164',
      cat: 'general',
      imageUrl:
          'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/11164/view?project=6b280bb3003053c7a374',
      thumbnailUrl:
          'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/11164/view?project=6b280bb3003053c7a374',
    );

    final state = AppState(
      remoteFetcher: () async => [newRemote, knownRemote],
    );

    await state.fetchWallpapers();

    expect(state.error, isNull);
    expect(state.wallpapers.first.id, 'brand_new_wall');
    expect(state.allWallpapers[1].id, '11164');
    // Local tags from assets/wallpapers.json are preserved for known entries.
    expect(state.allWallpapers[1].tags, contains('blue'));
    // Deduplication prevents 11164 from appearing twice.
    final matches11164 =
        state.allWallpapers.where((w) => w.id == '11164').toList();
    expect(matches11164.length, 1);
  });

  test('fetchWallpapers falls back to bundled manifest when remote fetch fails',
      () async {
    final state = AppState(
      remoteFetcher: () async => throw Exception('Network offline'),
    );

    await state.fetchWallpapers();

    expect(state.error, isNull);
    expect(state.isLoading, isFalse);
    expect(state.wallpapers.length, 24);
    expect(state.allWallpapers.length, 177);
  });

  test('refreshWallpapers picks up newly added remote wallpapers', () async {
    var remoteList = <WallpaperModel>[];
    final state = AppState(remoteFetcher: () async => remoteList);

    await state.fetchWallpapers();
    expect(state.allWallpapers.length, 177);

    remoteList = [
      const WallpaperModel(
        id: 'fresh_upload',
        title: 'fresh upload',
        cat: 'general',
        imageUrl:
            'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/fresh_upload/view?project=6b280bb3003053c7a374',
        thumbnailUrl:
            'https://sgp.cloud.appwrite.io/v1/storage/buckets/wallpapers/files/fresh_upload/view?project=6b280bb3003053c7a374',
      ),
    ];

    await state.refreshWallpapers();
    expect(state.allWallpapers.length, 178);
    expect(state.wallpapers.first.id, 'fresh_upload');
  });
}

