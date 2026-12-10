import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:brutal_wallz/main.dart';
import 'package:brutal_wallz/models/wallpaper_model.dart';
import 'package:brutal_wallz/services/haptic_service.dart';
import 'package:provider/provider.dart';

/// Global application state manager responsible for theme management,
/// haptic preference, wallpaper asset loading, and notifying listeners of state updates.
class AppState extends ChangeNotifier {
  /// Default constructor for [AppState].
  AppState() {
    _loadThemeMode();
    _loadHapticsPreference();
  }

  /// Convenience accessor to retrieve the [AppState] instance from the widget tree.
  /// Set [listen] to `false` when reading state outside of a widget's build method
  /// (e.g. inside event handlers or lifecycle callbacks).
  factory AppState.of(BuildContext context, {bool listen = true}) {
    return Provider.of<AppState>(context, listen: listen);
  }

  static const String _themeModePrefsKey = 'theme_mode';

  /// Active theme mode (system, light, or dark), defaulting to light.
  ThemeMode _themeMode = ThemeMode.light;

  /// Current active [ThemeMode] applied across the app.
  ThemeMode get themeMode => _themeMode;

  void _loadThemeMode() {
    try {
      final stored = sharedPrefs.getString(_themeModePrefsKey);
      _themeMode = switch (stored) {
        'system' => ThemeMode.system,
        'dark' => ThemeMode.dark,
        'light' || _ => ThemeMode.light,
      };
    } catch (_) {
      // sharedPrefs may be uninitialized in isolated unit tests.
      _themeMode = ThemeMode.light;
    }
  }

  /// Updates the active [ThemeMode], persists it, and notifies listeners.
  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    try {
      sharedPrefs.setString(_themeModePrefsKey, mode.name);
    } catch (_) {
      // Ignore persistence errors when sharedPrefs is uninitialized in tests.
    }
    notifyListeners();
  }

  static const String _hapticsPrefsKey = 'haptics_enabled';

  /// Whether tactile haptic feedback is enabled across the application.
  bool _hapticsEnabled = true;

  /// Current haptic feedback preference.
  bool get hapticsEnabled => _hapticsEnabled;

  void _loadHapticsPreference() {
    try {
      _hapticsEnabled = sharedPrefs.getBool(_hapticsPrefsKey) ?? true;
    } catch (_) {
      // sharedPrefs may be uninitialized in isolated unit tests.
      _hapticsEnabled = true;
    }
    HapticService.instance.enabled = _hapticsEnabled;
  }

  /// Updates the global haptic feedback preference and persists it.
  void setHapticsEnabled(bool value) {
    if (_hapticsEnabled == value) return;
    _hapticsEnabled = value;
    HapticService.instance.enabled = value;
    try {
      sharedPrefs.setBool(_hapticsPrefsKey, value);
    } catch (_) {
      // Ignore persistence errors when sharedPrefs is uninitialized in tests.
    }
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

  /// Loads bundled wallpaper metadata from local assets (`assets/wallpapers.json`).
  /// Prevents redundant fetches if data is already loaded or in progress.
  Future<void> fetchWallpapers() async {
    // Short-circuit if data has already been retrieved or an operation is in flight
    if (wallpapers.isNotEmpty || isLoading) return;

    isLoading = true;
    error = null;
    notifyListeners();

    try {
      // Read the bundled wallpapers JSON file from application asset bundle
      final jsonString = await rootBundle.loadString('assets/wallpapers.json');

      // Decode the raw JSON string into a list of dynamic map objects
      final List<dynamic> data = jsonDecode(jsonString) as List<dynamic>;

      // Map each JSON entry to a strongly typed WallpaperModel instance,
      // deduplicating by imageUrl to prevent repeated items.
      final seenImages = <String>{};
      _allWallpapers = data
          .map((json) => WallpaperModel.fromJson(json as Map<String, dynamic>))
          .where((wall) => seenImages.add(wall.imageUrl))
          .toList();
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

