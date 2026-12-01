import 'package:brutal_wallz/components/brutal_logo_mark.dart';
import 'package:brutal_wallz/pages/splash_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

GoRouter _createTestRouter(String targetRoute) {
  return GoRouter(
    initialLocation: '/splash-page',
    routes: [
      GoRoute(
        path: '/splash-page',
        builder: (context, state) => SplashPage(
          duration: const Duration(milliseconds: 300),
          resolveTargetRoute: () => targetRoute,
        ),
      ),
      GoRoute(
        path: '/login-page',
        builder: (context, state) => const Scaffold(body: Text('LOGIN_TARGET')),
      ),
      GoRoute(
        path: '/home-page',
        builder: (context, state) => const Scaffold(body: Text('HOME_TARGET')),
      ),
    ],
  );
}

void main() {
  testWidgets('SplashPage renders logo mark and navigates to login-page',
      (tester) async {
    final router = _createTestRouter('/login-page');
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();

    expect(find.byType(BrutalLogoMark), findsOneWidget);
    expect(find.text('BRUTAL WALLZ.'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('LOGIN_TARGET'), findsOneWidget);
  });

  testWidgets('SplashPage navigates to home-page when logged in',
      (tester) async {
    final router = _createTestRouter('/home-page');
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pump();

    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('HOME_TARGET'), findsOneWidget);
  });

  testWidgets('SplashPage respects disableAnimations accessibility setting',
      (tester) async {
    final router = _createTestRouter('/login-page');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    expect(find.text('LOGIN_TARGET'), findsOneWidget);
  });
}
