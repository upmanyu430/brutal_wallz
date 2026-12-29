import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:brutal_wallz/main.dart';
import 'package:brutal_wallz/models/wallpaper_model.dart';
import 'package:brutal_wallz/services/appwrite_client.dart';
import 'package:brutal_wallz/services/haptic_service.dart';
import 'package:provider/provider.dart';

/// Signature for fetching remote wallpaper entries.
typedef RemoteWallpaperFetcher = Future<List<WallpaperModel>> Function();

/// Signature for loading local/bundled wallpaper entries.
typedef LocalWallpaperLoader = Future<List<WallpaperModel>> Function();

/// Global application state manager responsible for haptic preference,
/// wallpaper asset loading, and notifying listeners of state updates.
class AppState extends ChangeNotifier {
  /// Default constructor for [AppState].
  ///
  /// Optional [remoteFetcher] and [localLoader] callbacks can be injected for
  /// testing; by default they query Appwrite Cloud Storage and load
  /// `assets/wallpapers.json`.
  AppState({
    RemoteWallpaperFetcher? remoteFetcher,
    LocalWallpaperLoader? localLoader,
  })  : _remoteFetcher = remoteFetcher ?? AppwriteClient.fetchRemoteWallpapers,
        _localLoader = localLoader ?? _defaultLocalLoader {
    _loadHapticsPreference();
  }

  final RemoteWallpaperFetcher _remoteFetcher;
  final LocalWallpaperLoader _localLoader;

  static Future<List<WallpaperModel>> _defaultLocalLoader() async {
    final jsonString = await rootBundle.loadString('assets/wallpapers.json');
    final List<dynamic> data = jsonDecode(jsonString) as List<dynamic>;
    return data
        .map((json) => WallpaperModel.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Convenience accessor to retrieve the [AppState] instance from the widget tree.
  /// Set [listen] to `false` when reading state outside of a widget's build method
  /// (e.g. inside event handlers or lifecycle callbacks).
  factory AppState.of(BuildContext context, {bool listen = true}) {
    return Provider.of<AppState>(context, listen: listen);
  }

  static const String _hapticsPrefsKey = 'haptics_enabled';

  /// Whether tactile haptic feedback is enabled across the application.
  bool _hapticsEnabled = true;

  /// Current haptic feedback preference.
  bool get hapticsEnabled => _hapticsEnabled;

  void _loadHapticsPreference() {
    _hapticsEnabled = sharedPrefs?.getBool(_hapticsPrefsKey) ?? true;
    HapticService.instance.enabled = _hapticsEnabled;
  }

  /// Updates the global haptic feedback preference and persists it.
  void setHapticsEnabled(bool value) {
    if (_hapticsEnabled == value) return;
    _hapticsEnabled = value;
    HapticService.instance.enabled = value;
    sharedPrefs?.setBool(_hapticsPrefsKey, value);
    notifyListeners();
  }

  static const int _initialPageSize = 24;
  static const int _pageSize = 18;

  /// Full deduplicated catalog of bundled wallpapers.
  List<WallpaperModel> _allWallpapers = [];

  /// Read-only view of the full wallpaper catalog for search across all pages.
  List<WallpaperModel> get allWallpapers => _allWallpapers;

  /// In-memory slice of progressively loaded wallpaper models.
  List<WallpaperModel> wallpapers = [];

  /// Whether additional unloaded wallpapers remain in [_allWallpapers].
  bool get hasMore => wallpapers.length < _allWallpapers.length;

  /// Indicates whether wallpapers are actively being fetched or decoded.
  bool isLoading = false;

  /// Indicates whether additional wallpapers are actively being fetched for pagination.
  bool isFetchingMore = false;

  /// Current pagination page counter.
  int currentPage = 1;

  /// Holds an error description if the wallpaper fetching operation fails; otherwise null.
  String? error;

  /// Loads wallpaper metadata from Appwrite Cloud Storage and merges with
  /// bundled `assets/wallpapers.json` for tags/titles and offline fallback.
  /// Prevents redundant fetches if data is already loaded or in progress.
  Future<void> fetchWallpapers() async {
    // Short-circuit if data has already been retrieved or an operation is in flight
    if (wallpapers.isNotEmpty || isLoading) return;

    isLoading = true;
    error = null;
    notifyListeners();

    try {
      // Read the bundled wallpapers JSON file from application asset bundle
      final localWallpapers = await _localLoader();

      final localByUrl = <String, WallpaperModel>{
        for (final w in localWallpapers) w.imageUrl: w,
      };
      final localById = <String, WallpaperModel>{
        for (final w in localWallpapers) w.id.toLowerCase(): w,
      };

      List<WallpaperModel> remoteWallpapers = const [];
      try {
        remoteWallpapers = await _remoteFetcher();
      } catch (e) {
        // Fall back gracefully to bundled assets/wallpapers.json when offline
        debugPrint('Remote Appwrite fetch failed, using bundled manifest: $e');
      }

      final seenImages = <String>{};
      final merged = <WallpaperModel>[];

      for (final remote in remoteWallpapers) {
        if (!seenImages.add(remote.imageUrl)) continue;
        final localMatch =
            localByUrl[remote.imageUrl] ?? localById[remote.id.toLowerCase()];
        if (localMatch != null) {
          merged.add(
            WallpaperModel(
              id: localMatch.id,
              title: localMatch.title,
              cat: localMatch.cat,
              imageUrl: remote.imageUrl,
              thumbnailUrl: remote.thumbnailUrl,
              tags: localMatch.tags,
            ),
          );
        } else {
          merged.add(remote);
        }
      }

      for (final local in localWallpapers) {
        if (seenImages.add(local.imageUrl)) {
          merged.add(local);
        }
      }

      _allWallpapers = merged;
      wallpapers = _allWallpapers.take(_initialPageSize).toList();
    } catch (e) {
      // Log errors in debug mode and record a user-friendly error message
      debugPrint('Error fetching wallpapers: $e');
      error = "FAILED TO FETCH WALLS!";
    } finally {
      // Ensure loading state is reset and UI listeners are notified of completion
      isLoading = false;
      notifyListeners();
    }
  }

  /// Loads the next page of unique wallpapers without duplicating items.
  Future<void> loadMore() async {
    if (isFetchingMore || isLoading || !hasMore) return;

    isFetchingMore = true;
    notifyListeners();

    try {
      await Future.delayed(const Duration(milliseconds: 1500));
      currentPage++;
      final nextSlice = _allWallpapers.skip(wallpapers.length).take(_pageSize);
      wallpapers.addAll(nextSlice);
    } finally {
      isFetchingMore = false;
      notifyListeners();
    }
  }

  /// Refreshes wallpaper collection by resetting pagination and reloading bundled assets.
  Future<void> refreshWallpapers() async {
    if (isLoading || isFetchingMore) return;

    currentPage = 1;
    await Future.delayed(const Duration(milliseconds: 1500));
    wallpapers.clear();
    _allWallpapers.clear();
    await fetchWallpapers();
  }
}

