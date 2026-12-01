import 'package:brutal_wallz/components/brutal_logo_mark.dart';
import 'package:brutal_wallz/globals/app_state.dart';
import 'package:brutal_wallz/main.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

/// Production-grade animated splash screen that seamlessly continues
/// from the native OS launch screen and hands off to `/home-page` or `/login-page`.
class SplashPage extends StatefulWidget {
  const SplashPage({
    super.key,
    this.duration = const Duration(milliseconds: 1550),
    this.resolveTargetRoute,
  });

  /// Total duration of the choreographed splash sequence.
  final Duration duration;

  /// Optional route resolver override for testing.
  final String Function()? resolveTargetRoute;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const Color _yellow = Color(0xFFFDE047);
  static const Color _pink = Color(0xFFF9A8D4);
  static const Color _blue = Color(0xFF93C5FD);

  late final AnimationController _ctrl;
  late final Animation<double> _logoScale;
  late final Animation<double> _shadowProgress;
  late final Animation<double> _titleFade;
  late final Animation<double> _titleOffset;
  late final Animation<double> _accentReveal;
  late final Animation<double> _progressSweep;
  late final Animation<double> _exitFade;
  late final Animation<double> _exitScale;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _logoScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOutBack),
      ),
    );

    _shadowProgress = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.05, 0.34, curve: Curves.easeOutCubic),
      ),
    );

    _titleFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.22, 0.54, curve: Curves.easeOut),
      ),
    );

    _titleOffset = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.22, 0.56, curve: Curves.easeOutCubic),
      ),
    );

    _accentReveal = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.36, 0.66, curve: Curves.easeOutCubic),
      ),
    );

    _progressSweep = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.42, 0.86, curve: Curves.easeInOutCubic),
      ),
    );

    _exitFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.88, 1.0, curve: Curves.easeInCubic),
      ),
    );

    _exitScale = Tween<double>(begin: 1.0, end: 1.04).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.88, 1.0, curve: Curves.easeInCubic),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _preloadAppData();
      _startSequence();
    });
  }

  void _preloadAppData() {
    try {
      Provider.of<AppState>(context, listen: false).fetchWallpapers();
    } catch (_) {
      // Safe no-op if AppState is not mounted in isolated tests.
    }
  }

  Future<void> _startSequence() async {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    if (disableAnimations) {
      _ctrl.value = 0.86;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    } else {
      await _ctrl.forward().orCancel.catchError((_) {});
    }

    if (!mounted || _navigated) return;
    _navigated = true;
    context.go(_resolveNextRoute());
  }

  String _resolveNextRoute() {
    if (widget.resolveTargetRoute != null) {
      return widget.resolveTargetRoute!();
    }
    var hasLoggedIn = false;
    try {
      hasLoggedIn = sharedPrefs.getBool('has_logged_in') ?? false;
    } catch (_) {}
    return hasLoggedIn ? '/home-page' : '/login-page';
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inkColor = isDark ? const Color(0xFFF4F0E6) : Colors.black;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return Opacity(
              opacity: _exitFade.value,
              child: Transform.scale(
                scale: _exitScale.value,
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 32, vertical: 36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                      const Spacer(flex: 3),
                      // Centerpiece Logo Mark
                      Transform.scale(
                        scale: _logoScale.value,
                        child: BrutalLogoMark(
                          size: 132,
                          shadowProgress: _shadowProgress.value,
                        ),
                      ),
                      const SizedBox(height: 28),
                      // Staggered Wordmark Reveal
                      Opacity(
                        opacity: _titleFade.value,
                        child: Transform.translate(
                          offset: Offset(0, _titleOffset.value),
                          child: Column(
                            children: [
                              Text(
                                'BRUTAL WALLZ.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -1.2,
                                  height: 1.0,
                                  color: inkColor,
                                ),
                              ),
                              const SizedBox(height: 12),
                              // Expanding Neo-Brutalist Accent Strip
                              SizedBox(
                                width: 144,
                                height: 10,
                                child: FractionallySizedBox(
                                  alignment: Alignment.center,
                                  widthFactor: _accentReveal.value,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Colors.black,
                                        width: 2,
                                      ),
                                    ),
                                    child: Row(
                                      children: const [
                                        Expanded(
                                          child: ColoredBox(color: _yellow),
                                        ),
                                        Expanded(
                                          child: ColoredBox(color: _pink),
                                        ),
                                        Expanded(
                                          child: ColoredBox(color: _blue),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(flex: 3),
                      // Minimalist Bottom Loading Sweep
                      Opacity(
                        opacity: _titleFade.value,
                        child: Container(
                          height: 12,
                          width: 180,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E1E24)
                                : Colors.white,
                            border: Border.all(color: Colors.black, width: 2.5),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black,
                                offset: Offset(3, 3),
                              ),
                            ],
                          ),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _progressSweep.value,
                            child: const ColoredBox(color: _yellow),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
