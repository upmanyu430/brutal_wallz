import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:brutal_wallz/pages/home_page.dart';
import 'package:brutal_wallz/pages/login_page.dart';
import 'package:brutal_wallz/pages/loading_page.dart';
import 'package:brutal_wallz/pages/splash_page.dart';
import 'package:brutal_wallz/main.dart'; // For sharedPrefs

/// Declarative router configuration powered by [GoRouter].
/// Defines route paths and connects them to corresponding top-level page widgets.
final GoRouter appRouter = GoRouter(
  // The initial entry route when the app launches (Animated Splash page)
  initialLocation: '/splash-page',
  redirect: (context, state) {
    if (state.matchedLocation == '/splash-page') {
      return null;
    }
    bool hasLoggedIn = false;
    try {
      hasLoggedIn = sharedPrefs.getBool('has_logged_in') ?? false;
    } catch (_) {}
    if (hasLoggedIn && state.matchedLocation == '/login-page') {
      return '/home-page';
    }
    return null;
  },
  routes: [
    // Animated cold-start splash screen
    GoRoute(
      path: '/splash-page',
      pageBuilder: (context, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        child: const SplashPage(),
        transitionDuration: const Duration(milliseconds: 280),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    ),
    // Welcome, social sign-in, and account creation screen
    GoRoute(
      path: '/login-page',
      pageBuilder: (context, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        child: const LoginPage(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
    ),
    // Animated neo-brutalist transition/loading splash screen
    GoRoute(
      path: '/loading-page',
      builder: (context, state) => const LoadingPage(),
    ),
    // Main dashboard displaying wallpaper gallery, favorites, and settings
    GoRoute(
      path: '/home-page',
      pageBuilder: (context, state) => CustomTransitionPage<void>(
        key: state.pageKey,
        child: const HomePage(),
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
    ),
  ],
);
