import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io' show Platform, File, Directory;
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:brutal_wallz/services/wallpaper_service.dart';
import 'package:brutal_wallz/models/wallpaper_model.dart';
import 'package:brutal_wallz/globals/app_state.dart';
import 'package:brutal_wallz/components/brutal_button.dart';
import 'package:brutal_wallz/components/brutal_refresh_indicator.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:gal/gal.dart';
import 'package:brutal_wallz/services/haptic_service.dart';
import 'package:brutal_wallz/services/update_service.dart';
import 'dart:convert';
import 'package:brutal_wallz/main.dart';

/// Main screen of the Brutal Wallz application.
/// Houses the wallpaper gallery, interactive search, favorites collection,
/// settings dashboard, full-screen preview modal, and toast feedback alerts.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() {
    return _HomePageState();
  }
}

class _HomePageState extends State<HomePage> {
  // ─── Neo-brutalist Brand Color Palette ──────────────────────────────────────
  /// Off-white paper background tone
  final Color bg = const Color(0xFFF4F0E6);

  /// Vibrant yellow accent color
  final Color yellow = const Color(0xFFFDE047);

  /// Bright pink accent color (favorites & warnings)
  final Color pink = const Color(0xFFF9A8D4);

  /// Electric pastel blue accent color
  final Color blue = const Color(0xFF93C5FD);

  /// Neon green accent color (success & primary actions)
  final Color green = const Color(0xFF86EFAC);

  /// Warm orange accent color
  final Color orange = const Color(0xFFFDBA74);

  /// Punchy red accent color
  final Color red = const Color(0xFFF87171);

  // ─── UI Overlay States ──────────────────────────────────────────────────────
  /// Controls the visibility of the slide-up full-screen wallpaper detail modal
  bool isModalOpen = false;

  /// Controls the slide-down animated toast banner visibility
  bool isToastVisible = false;

  /// Controls whether simulated lock screen preview mode is active in the wallpaper detail modal
  bool isPreviewMode = false;

  /// Current active bottom navigation tab index (0: Explore, 1: Favorites, 2: Settings)
  int _currentIndex = 0;

  /// Current search filter query entered by the user
  String _searchQuery = '';

  /// The wallpaper currently inspected inside the modal preview
  WallpaperModel? selectedWallpaper;

  /// In-memory collection of wallpapers marked as favorite by the user
  List<WallpaperModel> favorites = [];

  /// True while a wallpaper apply operation is in progress.
  bool _isApplyingWallpaper = false;

  /// True while a wallpaper download-to-gallery operation is in progress.
  bool _isDownloading = false;

  /// True while the wallpaper apply target selection bottom sheet is visible.
  bool _isBottomSheetOpen = false;

  /// Timer controlling the auto-dismissal of the animated toast notification banner.
  Timer? _toastTimer;

  /// Service responsible for checking GitHub Releases and installing APK updates.
  final UpdateService _updateService = UpdateService();

  /// Installed app version loaded from native Android package info.
  AppVersion _installedVersion =
      const AppVersion(versionName: '1.0.0', buildNumber: 1);

  /// True while querying GitHub Releases for a newer version.
  bool _isCheckingUpdate = false;

  /// Scroll controller to detect scroll position near bottom for pagination.
  late final ScrollController _scrollController;

  /// Controller for the search input field so clear actions reset visible text.
  late final TextEditingController _searchController;

  /// Returns wallpaper models matching the current [_searchQuery] filter
  /// by matching color/aesthetic tags (prefix match) and title, deduplicated
  /// by image path and ranked with primary-color matches first.
  List<WallpaperModel> get filteredWallpapers {
    final appState = AppState.of(context);
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return appState.wallpapers;

    final terms = query.split(RegExp(r'\s+'));
    final seenImages = <String>{};
    final matches = <WallpaperModel>[];

    final source = appState.allWallpapers.isNotEmpty
        ? appState.allWallpapers
        : appState.wallpapers;
    for (final wall in source) {
      if (!seenImages.add(wall.imageUrl)) continue;
      final title = wall.title.toLowerCase();
      final lowerTags = wall.tags.map((t) => t.toLowerCase()).toList();
      final isMatch = terms.every((term) =>
          lowerTags.any((tag) => tag.startsWith(term)) ||
          title.contains(term));
      if (isMatch) {
        matches.add(wall);
      }
    }

    // Prioritize wallpapers where the primary (first) tag matches the first term
    final primaryTerm = terms.first;
    matches.sort((a, b) {
      final aPrimary =
          a.tags.isNotEmpty && a.tags.first.toLowerCase().startsWith(primaryTerm);
      final bPrimary =
          b.tags.isNotEmpty && b.tags.first.toLowerCase().startsWith(primaryTerm);
      if (aPrimary == bPrimary) return 0;
      return aPrimary ? -1 : 1;
    });

    return matches;
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _searchController = TextEditingController();
    _scrollController.addListener(_onScroll);
    try {
      final favString = sharedPrefs?.getString('favorites');
      if (favString != null) {
        final List<dynamic> jsonList = jsonDecode(favString);
        favorites =
            jsonList.map((json) => WallpaperModel.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Error decoding favorites: $e');
    }
    // Trigger wallpaper asset fetching after the initial widget frame is rendered
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppState.of(context, listen: false).fetchWallpapers();
    });
    _calculateCacheSize();
    _loadInstalledVersion();
  }

  /// Loads the currently installed Android app version for Settings and About UI.
  Future<void> _loadInstalledVersion() async {
    final version = await _updateService.getInstalledVersion();
    if (!mounted) return;
    setState(() {
      _installedVersion = version;
    });
  }

  /// Listener on [_scrollController] that triggers loading more wallpapers
  /// when the user scrolls near the bottom of the grid.
  void _onScroll() {
    if (!_scrollController.hasClients || _searchQuery.trim().isNotEmpty) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      final appState = AppState.of(context, listen: false);
      if (appState.hasMore) {
        appState.loadMore();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _toastTimer?.cancel();
    super.dispose();
  }

  /// Calculates the total size of cached network image assets in megabytes.
  Future<void> _calculateCacheSize() async {
    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/libCachedImageData');
      int totalSize = 0;
      if (await cacheDir.exists()) {
        await for (final file in cacheDir.list(recursive: true)) {
          if (file is File) {
            try {
              totalSize += await file.length();
            } catch (_) {}
          }
        }
      }
      if (mounted) {
        setState(() {
          cacheSizeMb = totalSize / (1024 * 1024);
        });
      }
    } catch (e) {
      debugPrint('Error calculating cache size: $e');
    }
  }

  /// Cached asset storage size in megabytes
  double cacheSizeMb = 0.0;

  /// Text displayed inside the animated toast banner
  String toastMessage = 'WALLPAPER APPLIED!';

  /// Opens the full-screen preview modal displaying the given [wall].
  void openWallpaper(WallpaperModel wall) {
    setState(() {
      selectedWallpaper = wall;
      isModalOpen = true;
      isPreviewMode = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        if (isPreviewMode) {
          setState(() => isPreviewMode = false);
        } else if (isModalOpen) {
          closeWallpaper();
        } else if (selectedWallpaper != null) {
          // Modal closing animation is currently in flight; consume the back gesture
          // so it does not inadvertently exit the app or pop the root navigator.
          return;
        } else if (_isApplyingWallpaper) {
          showToast('APPLYING WALLPAPER, PLEASE WAIT…');
          return;
        } else if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
        } else {
          try {
            await const MethodChannel('app_lifecycle')
                .invokeMethod<bool>('moveToBackground');
          } catch (_) {
            // Safe no-op in widget tests or unsupported platforms.
          }
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          bottom: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Active tab page content (Gallery, Favorites, or Settings)
              _buildCurrentPage(),

              // Persistent bottom navigation bar (hidden when on-screen keyboard is active)
              if (MediaQuery.viewInsetsOf(context).bottom == 0)
                Positioned(
                  bottom: isTablet ? 20 : 16,
                  left: 0,
                  right: 0,
                  child: SafeArea(
                    top: false,
                    child: Center(child: _buildBottomNav(isTablet: isTablet)),
                  ),
                ),

              // Animated full-screen wallpaper inspection modal (composite-only slide)
              Positioned.fill(
                child: RepaintBoundary(
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOutCubic,
                    offset: isModalOpen ? Offset.zero : const Offset(0, 1),
                    onEnd: () {
                      if (!isModalOpen && mounted) {
                        setState(() {
                          selectedWallpaper = null;
                        });
                      }
                    },
                    child: IgnorePointer(
                      ignoring: !isModalOpen,
                      child: _buildModal(),
                    ),
                  ),
                ),
              ),

              // Top notification banner / toast (composite-only slide + fade)
              Positioned(
                top: 20,
                left: 20,
                right: 20,
                child: IgnorePointer(
                  ignoring: !isToastVisible,
                  child: RepaintBoundary(
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      offset:
                          isToastVisible ? Offset.zero : const Offset(0, -2.5),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: isToastVisible ? 1.0 : 0.0,
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: yellow,
                              border: Border.all(color: Colors.black, width: 4),
                              boxShadow: const [
                                BoxShadow(
                                    color: Colors.black, offset: Offset(4, 4)),
                              ],
                            ),
                            child: Text(
                              toastMessage,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the top-level view corresponding to the currently selected bottom nav tab.
  Widget _buildCurrentPage() {
    switch (_currentIndex) {
      case 0:
        // Tab 0: Wallpaper Gallery with Search Header
        final appState = AppState.of(context);
        return Column(
          children: [
            _buildHeader(),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _buildWallpaperGrid(filteredWallpapers),
                  ),
                  if (appState.isFetchingMore)
                    const Positioned(
                      bottom: 80,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: CircularProgressIndicator(
                          key: Key('load_more_indicator'),
                          color: Colors.black,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      case 1:
        // Tab 1: Saved Favorites Collection
        return Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Colors.black,
                    width: 4,
                  ),
                ),
              ),
              child: const Text(
                'FAVORITES',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
            ),
            Expanded(
              child: favorites.isEmpty
                  ? const Center(
                      child: Text(
                        'NO FAVORITES YET',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    )
                  : _buildWallpaperGrid(favorites),
            ),
          ],
        );
      case 2:
        // Tab 2: User Settings Dashboard
        return _buildSettingsPage();
      default:
        return const SizedBox();
    }
  }

  /// Builds the neo-brutalist header container featuring an interactive search input.
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.black,
            width: 4,
          ),
        ),
      ),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(
            color: Colors.black,
            width: 4,
          ),
          boxShadow: const [
            BoxShadow(color: Colors.black, offset: Offset(4, 4)),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              Icons.search,
              size: 20,
              color: Colors.black,
            ),
            Expanded(
              child: TextField(
                controller: _searchController,
                textAlignVertical: TextAlignVertical.center,
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'SEARCH AESTHETICS',
                  hintStyle: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 12),
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
            ),
            // Show clear button when query is present
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: () {
                  HapticService.instance.trigger(BrutalHapticType.selection);
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                  });
                },
                child: const Icon(
                  Icons.close,
                  color: Colors.black,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildResponsiveImage(String path, {int? cacheWidth, BoxFit? fit}) {
    if (path.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: path,
        memCacheWidth: cacheWidth,
        fit: fit,
        placeholder: (context, url) => const Center(
          child: CircularProgressIndicator(color: Colors.black),
        ),
        errorWidget: (context, url, error) =>
            const Icon(Icons.broken_image, size: 50),
      );
    }
    return Image.asset(
      path,
      cacheWidth: cacheWidth,
      fit: fit,
      errorBuilder: (c, o, s) => const Icon(Icons.broken_image, size: 50),
    );
  }

  Widget _buildWallpaperGrid(List<WallpaperModel> list) {
    final appState = AppState.of(context);

    Widget content;

    // Show spinner if wallpapers are still being fetched from asset bundle
    if (appState.isLoading && list.isEmpty) {
      content = const Center(
        child: CircularProgressIndicator(color: Colors.black),
      );
    } else if (appState.error != null && list.isEmpty) {
      // Display error message if asset loading failed
      content = Center(
        child: Text(
          appState.error!,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      );
    } else if (list.isEmpty) {
      // Empty state when filter yields no matches
      content = const Center(
        child: Text(
          'NO WALLPAPERS FOUND',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
      );
    } else {
      final width = MediaQuery.sizeOf(context).width;
      final crossAxisCount = width >= 1000
          ? 6
          : width >= 600
              ? 4
              : 3;

      // Responsive grid with 9:16 portrait aspect ratio
      content = GridView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding:
            const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 100),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 9 / 16,
        ),
        itemCount: list.length,
        itemBuilder: (context, index) => BrutalButton(
          key: ValueKey(list[index].id),
          color: Colors.white,
          shadowOffset: 4,
          hapticType: BrutalHapticType.light,
          hapticOnTapUp: true,
          onTap: () => openWallpaper(list[index]),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Downsampled thumbnail image rendering to conserve memory in grid view
              _buildResponsiveImage(list[index].thumbnailUrl,
                  cacheWidth: 300, fit: BoxFit.cover),
            ],
          ),
        ),
      );
    }

    return BrutalRefreshIndicator(
      onRefresh: () => AppState.of(context, listen: false).refreshWallpapers(),
      child: content is GridView
          ? content
          : LayoutBuilder(builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Container(
                  height: constraints.maxHeight,
                  alignment: Alignment.center,
                  child: content,
                ),
              );
            }),
    );
  }

  /// Builds the full-screen slide-over modal inspect window for the selected wallpaper.
  Widget _buildModal() {
    if (selectedWallpaper == null) {
      return const SizedBox();
    }
    final wall = selectedWallpaper!;
    final isFav = favorites.any((f) => f.id == wall.id);

    if (isPreviewMode) {
      return Material(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Interactive Image Viewer
            InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: _buildResponsiveImage(
                wall.imageUrl,
                fit: BoxFit.cover,
              ),
            ),

            // 2. Simulated Lock Screen Overlay
            _buildLockScreenOverlay(),

            // 3. Exit Preview Mode Button
            Positioned(
              bottom: 40,
              left: 0,
              right: 0,
              child: Center(
                child: SizedBox(
                  height: 50,
                  width: 200,
                  child: BrutalButton(
                    color: Colors.white,
                    borderColor: Colors.black,
                    shadowOffset: 4,
                    hapticType: BrutalHapticType.light,
                    onTap: () => setState(() => isPreviewMode = false),
                    child: const Center(
                      child: Text(
                        'EXIT PREVIEW',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          // Top action bar (no wallpaper overlap)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  width: 50,
                  height: 50,
                  child: BrutalButton(
                    color: Colors.white,
                    borderColor: Colors.black,
                    shadowOffset: 4,
                    hapticType: BrutalHapticType.light,
                    onTap: closeWallpaper,
                    child: const Icon(Icons.arrow_back, color: Colors.black),
                  ),
                ),
                Row(
                  spacing: 16,
                  children: [
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: BrutalButton(
                        color: Colors.white,
                        borderColor: Colors.black,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.light,
                        onTap: () => setState(() => isPreviewMode = true),
                        child: const Icon(Icons.remove_red_eye,
                            color: Colors.black),
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: BrutalButton(
                        color: isFav ? pink : Colors.white,
                        borderColor: Colors.black,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.none,
                        onTap: () => toggleFavorite(wall),
                        child: Icon(
                          isFav ? Icons.favorite : Icons.favorite_border,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Compact bordered wallpaper card matching the grid UI
          Expanded(
            child: Center(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.black, width: 4),
                      boxShadow: const [
                        BoxShadow(color: Colors.black, offset: Offset(6, 6)),
                      ],
                    ),
                    child: ClipRect(
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: _buildResponsiveImage(
                          wall.imageUrl,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Bottom action area matching the modal background with no separator
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Row(
              spacing: 16,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 60,
                    child: BrutalButton(
                      color: green,
                      shadowOffset: 6,
                      hapticType: _isApplyingWallpaper
                          ? BrutalHapticType.none
                          : BrutalHapticType.light,
                      onTap: _isApplyingWallpaper ? () {} : setWallpaper,
                      child: Center(
                        child: Text(
                          _isApplyingWallpaper
                              ? 'APPLYING…'
                              : 'SET AS WALLPAPER',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 60,
                  height: 60,
                  child: BrutalButton(
                    color: Colors.black,
                    shadowOffset: 6,
                    hapticType: _isDownloading
                        ? BrutalHapticType.none
                        : BrutalHapticType.medium,
                    onTap: _isDownloading ? () {} : downloadWallpaper,
                    child: const Center(
                      child: Icon(
                        Icons.arrow_downward,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the simulated lock screen overlay containing time, date, and mock status widgets.
  Widget _buildLockScreenOverlay() {
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.only(top: 80, left: 24, right: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.lock, color: Colors.white, size: 24),
            const SizedBox(height: 8),
            const Text(
              '09:41',
              style: TextStyle(
                color: Colors.white,
                fontSize: 72,
                fontWeight: FontWeight.w200,
                shadows: [Shadow(color: Colors.black54, blurRadius: 10)],
              ),
            ),
            const Text(
              'Wednesday, October 1',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                shadows: [Shadow(color: Colors.black54, blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 32),
            // Mock Widgets Row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 16,
              children: [
                _mockWidgetContainer(Icons.cloud, '22\u00B0'),
                _mockWidgetContainer(Icons.fitness_center, '452 kcal'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Builds a small rounded rectangular container simulating lock screen widgets.
  Widget _mockWidgetContainer(IconData icon, String text) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.5)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  /// Closes the currently opened wallpaper modal and slides it off-screen.
  void closeWallpaper() {
    setState(() {
      isModalOpen = false;
      isPreviewMode = false;
    });
  }

  /// Adds or removes [wall] from the [favorites] list.
  void toggleFavorite(WallpaperModel wall) {
    final isAlreadyFav = favorites.any((f) => f.id == wall.id);
    HapticService.instance.trigger(
      isAlreadyFav ? BrutalHapticType.light : BrutalHapticType.medium,
    );
    setState(() {
      if (isAlreadyFav) {
        favorites.removeWhere((f) => f.id == wall.id);
      } else {
        favorites.add(wall);
      }
    });
    sharedPrefs?.setString(
        'favorites', jsonEncode(favorites.map((e) => e.toJson()).toList()));
  }

  /// Displays the temporary toast notification banner with a specified [message].
  void showToast(String message) {
    _toastTimer?.cancel();
    setState(() {
      toastMessage = message;
      isToastVisible = true;
    });
    // Auto-dismiss the toast banner after 2 seconds
    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => isToastVisible = false);
      }
    });
  }

  /// Displays a bottom sheet to select where to apply the wallpaper.
  void setWallpaper() {
    if (_isBottomSheetOpen || _isApplyingWallpaper) return;
    _isBottomSheetOpen = true;
    bool optionSelected = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        void selectOption(int location) {
          if (optionSelected) return;
          optionSelected = true;
          if (sheetContext.mounted && Navigator.canPop(sheetContext)) {
            Navigator.pop(sheetContext);
          }
          _applyWallpaper(location);
        }

        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: bg,
            border: const Border(
              top: BorderSide(
                color: Colors.black,
                width: 4,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'APPLY TO:',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 60,
                child: BrutalButton(
                  color: yellow,
                  shadowOffset: 4,
                  onTap: () => selectOption(AsyncWallpaper.homeScreen),
                  child: const Center(
                    child: Text(
                      'HOME SCREEN',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 60,
                child: BrutalButton(
                  color: blue,
                  shadowOffset: 4,
                  onTap: () => selectOption(AsyncWallpaper.lockScreen),
                  child: const Center(
                    child: Text(
                      'LOCK SCREEN',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 60,
                child: BrutalButton(
                  color: green,
                  shadowOffset: 4,
                  onTap: () => selectOption(AsyncWallpaper.bothScreens),
                  child: const Center(
                    child: Text(
                      'BOTH',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    ).whenComplete(() {
      _isBottomSheetOpen = false;
    });
  }

  /// Resolves [imagePath] into a local filesystem path accessible by native platform services.
  /// Downloads remote URLs to local cache, copies Flutter assets to a temporary cache file,
  /// and returns verified local disk file paths.
  Future<String> _writeAssetToTempFile(String assetPath) async {
    final byteData = await rootBundle.load(assetPath);
    final tempDir = await getTemporaryDirectory();
    final fileName = assetPath.split('/').last;
    final tempFile = File('${tempDir.path}/$fileName');
    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      tempFile.writeAsBytesSync(bytes, flush: true);
    } else {
      await tempFile.writeAsBytes(bytes, flush: true);
    }
    return tempFile.path;
  }

  Future<String?> _resolveWallpaperFile(String imagePath) async {
    try {
      if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
        final file = await DefaultCacheManager().getSingleFile(imagePath);
        return file.path;
      }

      if (imagePath.startsWith('assets/')) {
        return await _writeAssetToTempFile(imagePath);
      }

      // Check if it's already a local file path
      final cleanPath = imagePath.startsWith('file://')
          ? imagePath.replaceFirst('file://', '')
          : imagePath;
      final file = File(cleanPath);
      if (await file.exists()) {
        return file.path;
      }

      // Fallback: If path does not start with assets/ but is an asset reference
      try {
        return await _writeAssetToTempFile(imagePath);
      } catch (_) {
        // Not an asset
      }

      return null;
    } catch (e) {
      debugPrint('Error resolving wallpaper file: $e');
      return null;
    }
  }

  /// Applies [selectedWallpaper] to the given [wallpaperLocation] screen(s)
  /// using [async_wallpaper]. Shows a loading toast immediately, then a
  /// success or failure toast once the platform call resolves.
  ///
  /// [wallpaperLocation] must be one of:
  /// - [AsyncWallpaper.homeScreen]
  /// - [AsyncWallpaper.lockScreen]
  /// - [AsyncWallpaper.bothScreens]
  Future<void> _applyWallpaper(int wallpaperLocation) async {
    final currentWallpaper = selectedWallpaper;
    if (currentWallpaper == null || _isApplyingWallpaper) return;
    final wallpaperUrl = currentWallpaper.imageUrl;

    final label = wallpaperLocation == AsyncWallpaper.homeScreen
        ? 'HOME SCREEN'
        : wallpaperLocation == AsyncWallpaper.lockScreen
            ? 'LOCK SCREEN'
            : 'BOTH';

    final isSupported =
        Platform.isAndroid || Platform.environment.containsKey('FLUTTER_TEST');
    if (!isSupported) {
      showToast('NOT SUPPORTED ON THIS PLATFORM');
      return;
    }

    setState(() => _isApplyingWallpaper = true);
    showToast('APPLYING…');

    bool result = false;
    try {
      final localFilePath = await _resolveWallpaperFile(wallpaperUrl);
      if (localFilePath != null) {
        result = await AsyncWallpaper.setWallpaperFromFile(
          filePath: localFilePath,
          wallpaperLocation: wallpaperLocation,
          goToHome: false,
        ).timeout(const Duration(seconds: 15), onTimeout: () => false);
      } else if (wallpaperUrl.startsWith('http://') ||
          wallpaperUrl.startsWith('https://')) {
        // Direct URL fallback if remote image file caching fails
        result = await AsyncWallpaper.setWallpaper(
          url: wallpaperUrl,
          wallpaperLocation: wallpaperLocation,
          goToHome: false,
        ).timeout(const Duration(seconds: 15), onTimeout: () => false);
      } else {
        result = false;
      }
    } catch (e) {
      debugPrint('Error applying wallpaper: $e');
      result = false;
    } finally {
      if (mounted) setState(() => _isApplyingWallpaper = false);
    }

    if (!mounted) return;

    if (result) {
      // Only dismiss the modal if the user hasn't already switched to a different wallpaper
      if (selectedWallpaper?.id == currentWallpaper.id) {
        closeWallpaper();
      }
      HapticService.instance
          .trigger(BrutalHapticType.success, bypassCooldown: true);
    } else {
      HapticService.instance
          .trigger(BrutalHapticType.error, bypassCooldown: true);
    }
    showToast(result ? 'APPLIED TO $label!' : 'FAILED — TRY AGAIN');
  }

  /// Downloads [selectedWallpaper]'s image (asset or remote URL) and saves
  /// it to the device's local photo gallery via [Gal].
  ///
  /// Delegates path resolution to [_resolveWallpaperFile], which handles both
  /// local asset paths and HTTP URLs — the same helper used by [_applyWallpaper].
  Future<void> downloadWallpaper() async {
    final wall = selectedWallpaper;
    if (wall == null || _isDownloading) return;

    setState(() => _isDownloading = true);
    showToast('DOWNLOADING…');

    try {
      // _resolveWallpaperFile handles both asset:// paths and http(s):// URLs,
      // writing remote images to the local cache and assets to a temp file.
      final localPath = await _resolveWallpaperFile(wall.imageUrl);
      if (localPath == null) {
        throw Exception('Could not resolve wallpaper file');
      }

      await Gal.putImage(localPath);

      if (mounted) {
        HapticService.instance
            .trigger(BrutalHapticType.success, bypassCooldown: true);
        showToast('SAVED TO GALLERY!');
      }
    } on GalException catch (e) {
      debugPrint('downloadWallpaper GalException: ${e.type}');
      if (mounted) {
        HapticService.instance
            .trigger(BrutalHapticType.error, bypassCooldown: true);
        showToast('SAVE FAILED — ${e.type.message.toUpperCase()}');
      }
    } catch (e) {
      debugPrint('downloadWallpaper error: $e');
      if (mounted) {
        HapticService.instance
            .trigger(BrutalHapticType.error, bypassCooldown: true);
        showToast('SAVE FAILED — TRY AGAIN');
      }
    } finally {
      if (mounted) setState(() => _isDownloading = false);
    }
  }

  /// Opens the About dialog presenting version details and aesthetic info.
  void _showAboutDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: Colors.black,
              width: 4,
            ),
            boxShadow: const [
              BoxShadow(color: Colors.black, offset: Offset(6, 6)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'ABOUT',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.black,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: yellow,
                      border: Border.all(color: Colors.black, width: 2),
                    ),
                    child: Text(
                      _installedVersion.displayString,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
              const Text(
                'Brutal Wallz delivers high-voltage, neo-brutalist wallpaper aesthetics for bold setups.',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: blue.withValues(alpha: 0.3),
                  border: Border.all(
                    color: Colors.black,
                    width: 2,
                  ),
                ),
                child: const Text(
                  'Curated geometric patterns, halftone gradients, and retro-futuristic visuals.',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black,
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: BrutalButton(
                  color: green,
                  shadowOffset: 4,
                  onTap: () => Navigator.of(ctx).pop(),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: Text(
                        'GOT IT',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the Settings page containing haptics, cache management,
  /// favorites reset, and about dialog triggers.
  Widget _buildSettingsPage() {
    final appState = AppState.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 24, right: 24, top: 24, bottom: 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          const Text(
            'SETTINGS',
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: Colors.black,
            ),
          ),
          // Haptic Feedback toggle row
          BrutalButton(
            color: Colors.white,
            borderColor: Colors.black,
            shadowOffset: 4,
            hapticType: BrutalHapticType.none,
            onTap: () {
              final currentAppState = AppState.of(context, listen: false);
              final next = !currentAppState.hapticsEnabled;
              currentAppState.setHapticsEnabled(next);
              if (next) {
                HapticService.instance.trigger(BrutalHapticType.selection);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text(
                  'Haptic Feedback',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                subtitle: Text(
                  appState.hapticsEnabled
                      ? 'Tactile feedback enabled'
                      : 'Tactile feedback muted',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                trailing: Switch(
                  value: appState.hapticsEnabled,
                  thumbColor: WidgetStateProperty.all(Colors.black),
                  activeTrackColor: green,
                  inactiveTrackColor: Colors.grey[300],
                  onChanged: (val) {
                    AppState.of(context, listen: false).setHapticsEnabled(val);
                    if (val) {
                      HapticService.instance.trigger(BrutalHapticType.selection);
                    }
                  },
                ),
              ),
            ),
          ),
          // Storage and cache details action row
          BrutalButton(
            color: Colors.white,
            borderColor: Colors.black,
            shadowOffset: 4,
            hapticType: BrutalHapticType.light,
            onTap: _showStorageDialog,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text(
                  'Storage & Cache',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                subtitle: Text(
                  'Cache: ${cacheSizeMb.toStringAsFixed(1)} MB',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                trailing: const Icon(Icons.storage, color: Colors.black),
              ),
            ),
          ),
          // Clear favorites action row
          BrutalButton(
            color: Colors.white,
            borderColor: Colors.black,
            shadowOffset: 4,
            hapticType: BrutalHapticType.none,
            onTap: () {
              if (favorites.isEmpty) {
                HapticService.instance.trigger(BrutalHapticType.warning);
                showToast('NO FAVORITES TO CLEAR');
                return;
              }
              HapticService.instance.trigger(BrutalHapticType.light);
              _showClearFavoritesDialog();
            },
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: ListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: 16),
                title: Text(
                  'Clear Favorites',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                subtitle: Text(
                  'Remove all saved wallpapers',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                trailing: Icon(
                  Icons.delete_outline,
                  color: Colors.black,
                ),
              ),
            ),
          ),
          // Check for GitHub Release updates action row
          BrutalButton(
            color: Colors.white,
            borderColor: Colors.black,
            shadowOffset: 4,
            hapticType: BrutalHapticType.light,
            onTap: _handleCheckForUpdates,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: const Text(
                  'Check for Updates',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                subtitle: Text(
                  _isCheckingUpdate
                      ? 'Checking GitHub Releases...'
                      : 'Current: ${_installedVersion.displayString}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                trailing: _isCheckingUpdate
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : const Icon(
                        Icons.system_update_outlined,
                        color: Colors.black,
                      ),
              ),
            ),
          ),
          // About application action row
          BrutalButton(
            color: orange,
            borderColor: Colors.black,
            shadowOffset: 4,
            hapticType: BrutalHapticType.light,
            onTap: _showAboutDialog,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: ListTile(
                contentPadding: EdgeInsets.symmetric(horizontal: 16),
                title: Text(
                  'About Brutal Wallz',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                subtitle: Text(
                  'Version, credits and info',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                ),
                trailing: Icon(
                  Icons.info_outline,
                  color: Colors.black,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Checks GitHub Releases for a newer APK and opens the update dialog if found.
  Future<void> _handleCheckForUpdates() async {
    if (_isCheckingUpdate) return;
    setState(() {
      _isCheckingUpdate = true;
    });

    final result = await _updateService.checkForUpdate();
    if (!mounted) return;

    setState(() {
      _isCheckingUpdate = false;
      if (result.currentVersion != null) {
        _installedVersion = result.currentVersion!;
      }
    });

    switch (result.status) {
      case UpdateCheckStatus.available:
        HapticService.instance.trigger(BrutalHapticType.success);
        _showUpdateAvailableDialog(result.update!, _installedVersion);
        break;
      case UpdateCheckStatus.upToDate:
        HapticService.instance.trigger(BrutalHapticType.selection);
        showToast("YOU'RE UP TO DATE (${_installedVersion.displayString})");
        break;
      case UpdateCheckStatus.error:
        HapticService.instance.trigger(BrutalHapticType.warning);
        showToast(result.errorMessage ?? 'UPDATE CHECK FAILED');
        break;
    }
  }

  /// Displays a Neo-Brutalist dialog to download, permit, and install an APK update.
  void _showUpdateAvailableDialog(
    UpdateInfo update,
    AppVersion currentVersion,
  ) {
    bool isDownloading = false;
    bool needsInstallPermission = false;
    double progress = 0.0;
    int receivedBytes = 0;
    int totalBytes = update.fileSizeBytes;
    String? downloadedPath;
    String? errorText;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> tryInstall(String apkPath) async {
            if (!Platform.isAndroid) {
              setDialogState(() {
                errorText = 'In-app APK installation is supported on Android only.';
              });
              return;
            }
            final allowed = await _updateService.canInstallPackages();
            if (!allowed) {
              setDialogState(() {
                needsInstallPermission = true;
                errorText = null;
              });
              return;
            }
            try {
              final started = await _updateService.installApk(apkPath);
              if (started && dialogContext.mounted) {
                Navigator.pop(dialogContext);
              } else if (!started) {
                setDialogState(() {
                  errorText = 'Could not open the Android package installer.';
                });
              }
            } catch (e) {
              setDialogState(() {
                errorText = 'Install failed: $e';
              });
            }
          }

          Future<void> startDownload() async {
            setDialogState(() {
              isDownloading = true;
              needsInstallPermission = false;
              errorText = null;
              progress = 0.0;
              receivedBytes = 0;
              totalBytes = update.fileSizeBytes;
            });

            try {
              final file = await _updateService.downloadApk(
                update.downloadUrl,
                expectedBytes: update.fileSizeBytes,
                onProgress: (received, total) {
                  if (!dialogContext.mounted) return;
                  setDialogState(() {
                    receivedBytes = received;
                    if (total > 0) {
                      totalBytes = total;
                      progress = (received / total).clamp(0.0, 1.0);
                    }
                  });
                },
              );
              if (!dialogContext.mounted) return;
              setDialogState(() {
                isDownloading = false;
                downloadedPath = file.path;
                progress = 1.0;
              });
              await tryInstall(file.path);
            } catch (e) {
              if (!dialogContext.mounted) return;
              setDialogState(() {
                isDownloading = false;
                errorText = 'Download failed: $e';
              });
            }
          }

          final receivedMb = (receivedBytes / (1024 * 1024)).toStringAsFixed(1);
          final totalMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);

          return PopScope(
            canPop: !isDownloading,
            child: Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.black, width: 4),
                  boxShadow: const [
                    BoxShadow(color: Colors.black, offset: Offset(6, 6)),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'UPDATE READY',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: green,
                            border: Border.all(color: Colors.black, width: 2),
                          ),
                          child: Text(
                            update.version.displayString,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Current: ${currentVersion.displayString}'
                      '${update.fileSizeBytes > 0 ? '  •  ${update.fileSizeMb.toStringAsFixed(1)} MB' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                    ),
                    if (update.releaseNotes.isNotEmpty && !isDownloading)
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 160),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: bg,
                          border: Border.all(color: Colors.black, width: 2),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            update.releaseNotes,
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                    if (isDownloading) ...[
                      Container(
                        height: 18,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: bg,
                          border: Border.all(color: Colors.black, width: 2.5),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: totalBytes > 0 ? progress : null,
                            child: Container(color: yellow),
                          ),
                        ),
                      ),
                      Text(
                        totalBytes > 0
                            ? 'Downloading... ${(progress * 100).round()}% ($receivedMb / $totalMb MB)'
                            : 'Downloading... $receivedMb MB',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Colors.black,
                        ),
                      ),
                    ],
                    if (needsInstallPermission)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: yellow.withValues(alpha: 0.45),
                          border: Border.all(color: Colors.black, width: 2),
                        ),
                        child: const Text(
                          'Allow "Install unknown apps" for Brutal Wallz in Settings, then return and tap INSTALL NOW.',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    if (errorText != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: red.withValues(alpha: 0.25),
                          border: Border.all(color: Colors.black, width: 2),
                        ),
                        child: Text(
                          errorText!,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 12,
                      children: [
                        if (!isDownloading)
                          BrutalButton(
                            color: Colors.white,
                            borderColor: Colors.black,
                            shadowOffset: 3,
                            hapticType: BrutalHapticType.light,
                            onTap: () => Navigator.pop(dialogContext),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                'LATER',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        if (needsInstallPermission && downloadedPath != null)
                          BrutalButton(
                            color: yellow,
                            borderColor: Colors.black,
                            shadowOffset: 3,
                            hapticType: BrutalHapticType.light,
                            onTap: () async {
                              await _updateService.openInstallPermissionSettings();
                              setDialogState(() {
                                needsInstallPermission = false;
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                'OPEN SETTINGS',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          )
                        else if (!isDownloading && downloadedPath != null)
                          BrutalButton(
                            color: green,
                            borderColor: Colors.black,
                            shadowOffset: 3,
                            hapticType: BrutalHapticType.medium,
                            onTap: () => tryInstall(downloadedPath!),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                'INSTALL NOW',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          )
                        else if (!isDownloading)
                          BrutalButton(
                            color: green,
                            borderColor: Colors.black,
                            shadowOffset: 3,
                            hapticType: BrutalHapticType.medium,
                            onTap: startDownload,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Text(
                                'UPDATE NOW',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Displays confirmation dialog to empty all wallpapers from the user's favorites list.
  void _showClearFavoritesDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: Colors.black,
              width: 4,
            ),
            boxShadow: const [
              BoxShadow(color: Colors.black, offset: Offset(6, 6)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              const Text(
                'CLEAR ALL FAVORITES?',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
              const Text(
                'Are you sure you want to delete all saved wallpapers from your favorites? This action cannot be undone.',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: BrutalButton(
                        color: Colors.white,
                        borderColor: Colors.black,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.light,
                        onTap: () => Navigator.of(ctx).pop(),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'CANCEL',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: BrutalButton(
                        color: pink,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.heavy,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          setState(() {
                            favorites.clear();
                          });
                          sharedPrefs?.remove('favorites');
                          HapticService.instance.trigger(
                            BrutalHapticType.success,
                            bypassCooldown: true,
                          );
                          showToast('FAVORITES CLEARED!');
                        },
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'CLEAR',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Displays storage management dialog with option to clear cached data.
  void _showStorageDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: Colors.black,
              width: 4,
            ),
            boxShadow: const [
              BoxShadow(color: Colors.black, offset: Offset(6, 6)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              const Text(
                'STORAGE DETAILS',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.black,
                ),
              ),
              Text(
                'Current cached wallpapers and assets: ${cacheSizeMb.toStringAsFixed(1)} MB',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.black87,
                ),
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: BrutalButton(
                        color: Colors.white,
                        borderColor: Colors.black,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.light,
                        onTap: () => Navigator.of(ctx).pop(),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'CLOSE',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: BrutalButton(
                        color: yellow,
                        shadowOffset: 4,
                        hapticType: BrutalHapticType.heavy,
                        onTap: () async {
                          Navigator.of(ctx).pop();
                          await DefaultCacheManager().emptyCache();
                          await _calculateCacheSize();
                          if (mounted) {
                            HapticService.instance.trigger(
                              BrutalHapticType.success,
                              bypassCooldown: true,
                            );
                            showToast('CACHE CLEARED!');
                          }
                        },
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'CLEAR CACHE',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the persistent neo-brutalist floating bottom navigation dock
  /// for both phone and tablet viewports.
  Widget _buildBottomNav({required bool isTablet}) {
    final dockWidth =
        (MediaQuery.sizeOf(context).width - 48).clamp(0.0, 280.0);

    return Container(
      key: const ValueKey('floating_bottom_nav'),
      width: dockWidth,
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border.all(
          color: Colors.black,
          width: 4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black,
            offset: Offset(6, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.only(right: 4, bottom: 4),
        child: Row(
          children: [
            _buildNavTab(Icons.home, yellow, 0, isTablet: isTablet),
            _buildNavTab(Icons.favorite, pink, 1, isTablet: isTablet),
            _buildNavTab(Icons.settings, green, 2, isTablet: isTablet),
          ],
        ),
      ),
    );
  }

  /// Builds an individual tab button in the bottom navigation bar.
  Widget _buildNavTab(
    IconData icon,
    Color color,
    int index, {
    required bool isTablet,
  }) {
    final isSelected = _currentIndex == index;
    return Expanded(
      child: BrutalButton(
        color: color,
        shadowOffset: 4,
        borderWidth: 2.0,
        hapticType: BrutalHapticType.selection,
        // Active visual state is pressed into shadow when unselected, popping out when selected
        isActive: !isSelected,
        onTap: () {
          setState(() {
            _currentIndex = index;
          });
        },
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: isTablet ? 10 : 12),
          child: Icon(icon, size: isTablet ? 20 : 24, color: Colors.black),
        ),
      ),
    );
  }
}
