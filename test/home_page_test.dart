import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:brutal_wallz/globals/app_state.dart';
import 'package:brutal_wallz/globals/themes.dart';
import 'package:brutal_wallz/pages/home_page.dart';
import 'package:brutal_wallz/components/brutal_refresh_indicator.dart';

/// Widget tests for [HomePage] verifying wallpaper grid rendering,
/// image caching configuration, full-screen detail modal interactions,
/// and navigation between modal and main views.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall methodCall) async => Directory.systemTemp.path,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('async_wallpaper'),
      (MethodCall methodCall) async => true,
    );
  });

  /// Helper function to wrap [HomePage] in required [ChangeNotifierProvider] and [MaterialApp].
  Widget buildTestWidget(AppState appState) {
    return ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: const MaterialApp(
        home: HomePage(),
      ),
    );
  }

  /// Helper function to configure the viewport, initialize state, and pump the initial widget.
  Future<AppState> setupHomePageTest(WidgetTester tester) async {
    // Set fixed virtual viewport dimensions to simulate a standard mobile screen
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Pre-populate AppState with wallpapers from asset bundle
    final appState = AppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    // Pump widget tree and settle pending frames/animations
    await tester.pumpWidget(buildTestWidget(appState));
    await tester.pumpAndSettle();

    return appState;
  }

  testWidgets('HomePage renders offline wallpaper assets in grid and modal',
      (WidgetTester tester) async {
    final appState = await setupHomePageTest(tester);

    // 1. Verify wallpapers grid items are rendered as Image.asset with cacheWidth
    final imageFinder = find.byType(Image);
    expect(imageFinder, findsWidgets);

    final imageWidget = tester.widget<Image>(imageFinder.first);
    expect(imageWidget.image, isA<ResizeImage>());
    final resizeImage = imageWidget.image as ResizeImage;
    expect(resizeImage.imageProvider, isA<AssetImage>());
    expect(resizeImage.width, 300);
    expect(imageWidget.fit, BoxFit.cover);

    // 2. Tap on the first wallpaper in the grid to open the modal
    final firstImageFinder = find.byType(Image).first;
    expect(firstImageFinder, findsOneWidget);
    await tester.tap(firstImageFinder);
    await tester.pumpAndSettle();

    // Verify modal content is displayed with SET AS WALLPAPER button and download button
    expect(find.text('SET AS WALLPAPER'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_downward));
    await tester.pumpAndSettle();
    expect(find.text('DOWNLOADING\u2026'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    // Verify modal hides numeric wallpaper title and category badge
    expect(find.text(appState.wallpapers.first.title), findsNothing);
    expect(find.text(appState.wallpapers.first.cat), findsNothing);

    // 3. Verify Modal has InteractiveViewer with AssetImage
    final interactiveViewerFinder = find.byType(InteractiveViewer);
    expect(interactiveViewerFinder, findsOneWidget);
    final interactiveViewer =
        tester.widget<InteractiveViewer>(interactiveViewerFinder);
    expect(interactiveViewer.minScale, 1.0);
    expect(interactiveViewer.maxScale, 4.0);

    final modalImageFinder = find.descendant(
      of: interactiveViewerFinder,
      matching: find.byType(Image),
    );
    expect(modalImageFinder, findsOneWidget);
    final modalImageWidget = tester.widget<Image>(modalImageFinder);
    expect((modalImageWidget.image as AssetImage).assetName,
        startsWith('assets/wallpapers/'));
    expect(modalImageWidget.fit, BoxFit.cover);

    // 4. Close the modal by tapping back button
    final backButtonFinder = find.byIcon(Icons.arrow_back);
    expect(backButtonFinder, findsOneWidget);
    await tester.tap(backButtonFinder);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'HomePage displays bottom sheet with target options when tapping SET AS WALLPAPER',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    final firstImageFinder = find.byType(Image).first;
    await tester.tap(firstImageFinder);
    await tester.pumpAndSettle();

    final setWallpaperBtn = find.text('SET AS WALLPAPER');
    expect(setWallpaperBtn, findsOneWidget);
    await tester.tap(setWallpaperBtn);
    await tester.pumpAndSettle();

    final titleFinder = find.text('APPLY TO:');
    expect(titleFinder, findsOneWidget);
    final titleWidget = tester.widget<Text>(titleFinder);
    expect(titleWidget.textAlign, TextAlign.center);
    expect(titleWidget.style?.fontSize, 24);
    expect(titleWidget.style?.fontWeight, FontWeight.w900);

    final sheetContainerFinder = find.byWidgetPredicate((widget) {
      if (widget is Container && widget.decoration is BoxDecoration) {
        final dec = widget.decoration as BoxDecoration;
        return dec.color == const Color(0xFFF4F0E6) &&
            dec.border is Border &&
            (dec.border as Border).top.color == Colors.black &&
            (dec.border as Border).top.width == 4;
      }
      return false;
    });
    expect(sheetContainerFinder, findsOneWidget);

    expect(find.text('HOME SCREEN'), findsOneWidget);
    expect(find.text('LOCK SCREEN'), findsOneWidget);
    expect(find.text('BOTH'), findsOneWidget);

    await tester.tap(find.text('HOME SCREEN'));
    await tester.pumpAndSettle();

    expect(find.text('APPLIED TO HOME SCREEN!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('APPLY TO:'), findsNothing);
  });

  testWidgets(
      'Selecting LOCK SCREEN in target selection sheet shows applied toast',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('SET AS WALLPAPER'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('LOCK SCREEN'));
    await tester.pumpAndSettle();

    expect(find.text('APPLIED TO LOCK SCREEN!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('APPLY TO:'), findsNothing);
  });

  testWidgets('Selecting BOTH in target selection sheet shows applied toast',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('SET AS WALLPAPER'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('BOTH'));
    await tester.pumpAndSettle();

    expect(find.text('APPLIED TO BOTH!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('APPLY TO:'), findsNothing);
  });

  testWidgets(
      'Toggling preview mode shows lock screen overlay and exit button, then exiting restores UI',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    // Open modal
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();

    // Verify initial state: UI controls visible, overlay not visible
    expect(find.byIcon(Icons.remove_red_eye), findsOneWidget);
    expect(find.text('SET AS WALLPAPER'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.text('09:41'), findsNothing);
    expect(find.text('EXIT PREVIEW'), findsNothing);

    // Tap preview mode toggle
    await tester.tap(find.byIcon(Icons.remove_red_eye));
    await tester.pumpAndSettle();

    // Verify preview mode state:
    // UI controls hidden
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    expect(find.byIcon(Icons.remove_red_eye), findsNothing);
    expect(find.text('SET AS WALLPAPER'), findsNothing);

    // Lock screen overlay visible
    expect(find.byIcon(Icons.lock), findsOneWidget);
    expect(find.text('09:41'), findsOneWidget);
    expect(find.text('Wednesday, October 1'), findsOneWidget);
    expect(find.byIcon(Icons.cloud), findsOneWidget);
    expect(find.text('22°'), findsOneWidget);
    expect(find.byIcon(Icons.fitness_center), findsOneWidget);
    expect(find.text('452 kcal'), findsOneWidget);

    // Exit preview button visible
    final exitBtnFinder = find.text('EXIT PREVIEW');
    expect(exitBtnFinder, findsOneWidget);

    // Tap EXIT PREVIEW
    await tester.tap(exitBtnFinder);
    await tester.pumpAndSettle();

    // Verify UI controls restored, overlay hidden
    expect(find.text('09:41'), findsNothing);
    expect(find.text('EXIT PREVIEW'), findsNothing);
    expect(find.text('SET AS WALLPAPER'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.byIcon(Icons.remove_red_eye), findsOneWidget);
  });

  testWidgets(
      'Closing modal while in preview mode resets preview mode state for next open',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    // 1. Open modal
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();

    // 2. Enter preview mode
    await tester.tap(find.byIcon(Icons.remove_red_eye));
    await tester.pumpAndSettle();
    expect(find.text('EXIT PREVIEW'), findsOneWidget);

    // 3. Exit preview mode and close modal
    await tester.tap(find.text('EXIT PREVIEW'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    // 4. Reopen modal and verify not in preview mode
    await tester.tap(find.byType(Image).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.remove_red_eye), findsOneWidget);
    expect(find.text('SET AS WALLPAPER'), findsOneWidget);
    expect(find.text('09:41'), findsNothing);
  });

  testWidgets(
      'HomePage Scaffold background color inherits from global Theme',
      (WidgetTester tester) async {
    const customBgColor = Color(0xFF123456);
    final appState = AppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: appState,
        child: MaterialApp(
          theme: ThemeData(scaffoldBackgroundColor: customBgColor),
          home: const HomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, customBgColor);
  });

  testWidgets(
      'HomePage settings displays Dark Mode toggle switch and toggles theme on tap',
      (WidgetTester tester) async {
    final appState = await setupHomePageTest(tester);

    // Switch to Settings tab (tab index 2)
    final settingsNavFinder = find.byIcon(Icons.settings);
    expect(settingsNavFinder, findsOneWidget);
    await tester.tap(settingsNavFinder);
    await tester.pumpAndSettle();

    // Verify Theme selector exists with Light enabled by default
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Light theme enabled'), findsOneWidget);
    expect(find.text('SYSTEM'), findsOneWidget);
    expect(find.text('LIGHT'), findsOneWidget);
    expect(find.text('DARK'), findsOneWidget);
    expect(appState.themeMode, ThemeMode.light);

    // Tap DARK to switch to dark mode
    await tester.tap(find.text('DARK'));
    await tester.pumpAndSettle();

    expect(appState.themeMode, ThemeMode.dark);
    expect(find.text('Dark theme enabled (Dynamic)'), findsOneWidget);

    // Tap SYSTEM to follow system theme
    await tester.tap(find.text('SYSTEM'));
    await tester.pumpAndSettle();

    expect(appState.themeMode, ThemeMode.system);
    expect(find.text('Following system theme'), findsOneWidget);

    // Tap LIGHT to switch back to light mode
    await tester.tap(find.text('LIGHT'));
    await tester.pumpAndSettle();

    expect(appState.themeMode, ThemeMode.light);
    expect(find.text('Light theme enabled'), findsOneWidget);
  });

  testWidgets(
      'HomePage settings displays Haptic Feedback toggle switch and updates AppState',
      (WidgetTester tester) async {
    final appState = await setupHomePageTest(tester);

    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('Haptic Feedback'), findsOneWidget);
    expect(find.text('Tactile feedback enabled'), findsOneWidget);

    final hapticsSwitchFinder = find.descendant(
      of: find.ancestor(
        of: find.text('Haptic Feedback'),
        matching: find.byType(ListTile),
      ),
      matching: find.byType(Switch),
    );
    expect(hapticsSwitchFinder, findsOneWidget);
    expect(tester.widget<Switch>(hapticsSwitchFinder).value, isTrue);
    expect(appState.hapticsEnabled, isTrue);

    await tester.tap(hapticsSwitchFinder);
    await tester.pumpAndSettle();

    expect(appState.hapticsEnabled, isFalse);
    expect(tester.widget<Switch>(hapticsSwitchFinder).value, isFalse);
    expect(find.text('Tactile feedback muted'), findsOneWidget);
  });

  testWidgets('HomePage settings displays calculated cache size',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    // Switch to Settings tab (tab index 2)
    final settingsNavFinder = find.byIcon(Icons.settings);
    expect(settingsNavFinder, findsOneWidget);
    await tester.tap(settingsNavFinder);
    await tester.pumpAndSettle();

    // Verify Storage & Cache row is present with initial calculated cache size
    expect(find.text('Storage & Cache'), findsOneWidget);
    expect(find.text('Cache: 0.0 MB'), findsOneWidget);

    // Tap Storage & Cache to open dialog
    await tester.tap(find.text('Storage & Cache'));
    await tester.pumpAndSettle();

    // Verify Storage Details dialog displays current cache size
    expect(find.text('STORAGE DETAILS'), findsOneWidget);
    expect(
      find.text('Current cached wallpapers and assets: 0.0 MB'),
      findsOneWidget,
    );

    // Tap CLOSE to dismiss dialog
    expect(find.text('CLOSE'), findsOneWidget);
    await tester.tap(find.text('CLOSE'));
    await tester.pumpAndSettle();

    expect(find.text('STORAGE DETAILS'), findsNothing);
  });

  testWidgets(
      'HomePage wallpaper grid has RefreshIndicator with correct style and triggers refreshWallpapers',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appState = _TestAppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    await tester.pumpWidget(buildTestWidget(appState));
    await tester.pumpAndSettle();

    // Verify BrutalRefreshIndicator properties
    final refreshIndicatorFinder = find.byType(BrutalRefreshIndicator);
    expect(refreshIndicatorFinder, findsOneWidget);

    // Verify GridView has AlwaysScrollableScrollPhysics and controller
    final gridViewFinder = find.byType(GridView);
    expect(gridViewFinder, findsOneWidget);
    final gridView = tester.widget<GridView>(gridViewFinder);
    expect(gridView.physics, isA<AlwaysScrollableScrollPhysics>());
    expect(gridView.controller, isNotNull);

    // Pull down to trigger refresh
    await tester.fling(gridViewFinder, const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(appState.refreshWallpapersCalled, isTrue);
  });

  testWidgets(
      'HomePage wallpaper grid triggers loadMore when scrolled near bottom',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appState = _TestAppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    await tester.pumpWidget(buildTestWidget(appState));
    await tester.pumpAndSettle();

    final gridViewFinder = find.byType(GridView);
    final gridView = tester.widget<GridView>(gridViewFinder);
    final controller = gridView.controller!;

    // Scroll to near bottom (maxScrollExtent - 150 is within maxScrollExtent - 200)
    final targetScroll = controller.position.maxScrollExtent - 150;
    controller.jumpTo(targetScroll);
    await tester.pumpAndSettle();

    expect(appState.loadMoreCalled, isTrue);
  });

  testWidgets(
      'HomePage displays bottom loading indicator when isFetchingMore is true',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final appState = AppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    await tester.pumpWidget(buildTestWidget(appState));
    await tester.pumpAndSettle();

    // Verify bottom indicator is not present initially
    expect(find.byKey(const Key('load_more_indicator')), findsNothing);

    // Simulate loadMore state
    appState.isFetchingMore = true;
    appState.notifyListeners();
    await tester.pump();

    // Verify bottom loading indicator appears
    expect(find.byKey(const Key('load_more_indicator')), findsOneWidget);

    // Reset loadMore state
    appState.isFetchingMore = false;
    appState.notifyListeners();
    await tester.pump();

    // Verify bottom loading indicator disappears
    expect(find.byKey(const Key('load_more_indicator')), findsNothing);
  });

  testWidgets(
      'HomePage hides bottom navigation buttons when on-screen keyboard is open',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    // Initial state: bottom navigation buttons are visible
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);

    // Simulate on-screen keyboard opening
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    // Bottom navigation buttons should be hidden while keyboard is active
    expect(find.byIcon(Icons.home), findsNothing);
    expect(find.byIcon(Icons.favorite), findsNothing);
    expect(find.byIcon(Icons.settings), findsNothing);

    // Simulate keyboard dismissing
    tester.view.resetViewInsets();
    await tester.pump();

    // Bottom navigation buttons should reappear
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });

  testWidgets('HomePage search filters wallpapers by dark, blue, green and clears properly',
      (WidgetTester tester) async {
    final appState = await setupHomePageTest(tester);
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);

    for (final term in ['dark', 'blue', 'green']) {
      await tester.enterText(searchField, term);
      await tester.pumpAndSettle();

      final expectedCount = appState.allWallpapers
          .where((w) => w.tags.any((t) => t.toLowerCase().startsWith(term)))
          .length;
      expect(expectedCount, greaterThan(0),
          reason: 'Dataset should have wallpapers tagged $term');
      expect(find.text('NO WALLPAPERS FOUND'), findsNothing);

      final gridView = tester.widget<GridView>(find.byType(GridView));
      expect(gridView.childrenDelegate.estimatedChildCount, expectedCount);
    }

    // Partial category string like 'gen' should not match all 'general' wallpapers
    await tester.enterText(searchField, 'gen');
    await tester.pumpAndSettle();
    expect(find.text('NO WALLPAPERS FOUND'), findsOneWidget);

    // Search deduplicates and searches across full catalog even after loadMore()
    final loadMoreFuture = appState.loadMore();
    await tester.pump(const Duration(milliseconds: 1600));
    await loadMoreFuture;
    await tester.enterText(searchField, 'green');
    await tester.pumpAndSettle();
    final uniqueGreenCount = appState.allWallpapers
        .where((w) => w.tags.any((t) => t.toLowerCase().startsWith('green')))
        .map((w) => w.imageUrl)
        .toSet()
        .length;
    final dedupedGrid = tester.widget<GridView>(find.byType(GridView));
    expect(dedupedGrid.childrenDelegate.estimatedChildCount, uniqueGreenCount);

    // Tap clear button and verify text and full list are restored
    final clearIcon = find.byIcon(Icons.close);
    expect(clearIcon, findsOneWidget);
    await tester.tap(clearIcon);
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(searchField).controller?.text, isEmpty);
    final restoredGrid = tester.widget<GridView>(find.byType(GridView));
    expect(restoredGrid.childrenDelegate.estimatedChildCount,
        appState.wallpapers.length);
  });

  testWidgets('HomePage renders floating centered bottom nav on phone',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();

    final navFinder = find.byKey(const ValueKey('floating_bottom_nav'));
    expect(navFinder, findsOneWidget);

    final rect = tester.getRect(navFinder);
    expect(rect.width, 280);
    expect(rect.bottom, 784);
    expect(rect.center.dx, closeTo(200, 1.0));

    final homeIcon = tester.widget<Icon>(find.byIcon(Icons.home));
    expect(homeIcon.size, 24);
  });

  testWidgets('HomePage renders smaller floating bottom nav on tablet',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    final navFinder = find.byKey(const ValueKey('floating_bottom_nav'));
    expect(navFinder, findsOneWidget);

    final rect = tester.getRect(navFinder);
    expect(rect.width, 280);
    expect(rect.bottom, 1180);
    expect(rect.center.dx, closeTo(400, 1.0));

    final homeIcon = tester.widget<Icon>(find.byIcon(Icons.home));
    expect(homeIcon.size, 20);
  });

  testWidgets(
      'HomePage wallpaper grid scales columns for phone, tablet portrait, and tablet landscape',
      (WidgetTester tester) async {
    await setupHomePageTest(tester);

    int currentColumns() {
      final grid = tester.widget<GridView>(find.byType(GridView));
      return (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
          .crossAxisCount;
    }

    // Default setupHomePageTest is 800x1200 (tablet portrait) -> 4 columns
    expect(currentColumns(), 4);

    // Phone (400x800) -> 3 columns
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(currentColumns(), 3);

    // Tablet landscape (1280x800) -> 6 columns
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(currentColumns(), 6);
  });

  testWidgets(
      'Settings theme selector switches System/Light/Dark and uses dynamic dark surfaces',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const dynamicDark = ColorScheme.dark(
      surface: Color(0xFF101820),
      surfaceContainerHigh: Color(0xFF1F2A36),
      surfaceContainerHighest: Color(0xFF2B3948),
      primary: Color(0xFF7DD3FC),
      onPrimary: Color(0xFF002433),
    );

    final appState = AppState();
    await tester.runAsync(() async {
      await appState.fetchWallpapers();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: appState,
        child: Builder(
          builder: (context) {
            final mode = AppState.of(context).themeMode;
            return MaterialApp(
              themeMode: mode,
              theme: lightTheme,
              darkTheme: buildDarkTheme(dynamicDark),
              home: const HomePage(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Settings tab
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('SYSTEM'), findsOneWidget);
    expect(find.text('LIGHT'), findsOneWidget);
    expect(find.text('DARK'), findsOneWidget);
    expect(find.text('Light theme enabled'), findsOneWidget);

    // Switch to Dark mode
    await tester.tap(find.text('DARK'));
    await tester.pumpAndSettle();
    expect(appState.themeMode, ThemeMode.dark);
    expect(find.text('Dark theme enabled (Dynamic)'), findsOneWidget);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.backgroundColor, const Color(0xFF101820));

    // Switch to System mode
    await tester.tap(find.text('SYSTEM'));
    await tester.pumpAndSettle();
    expect(appState.themeMode, ThemeMode.system);
    expect(find.text('Following system theme'), findsOneWidget);

    // Switch back to Light mode -> default cream surface
    await tester.tap(find.text('LIGHT'));
    await tester.pumpAndSettle();
    expect(appState.themeMode, ThemeMode.light);
    final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(lightScaffold.backgroundColor, const Color(0xFFF4F0E6));
  });
}

class _TestAppState extends AppState {
  bool loadMoreCalled = false;
  bool refreshWallpapersCalled = false;

  @override
  Future<void> loadMore() async {
    loadMoreCalled = true;
  }

  @override
  Future<void> refreshWallpapers() async {
    refreshWallpapersCalled = true;
  }
}



