import 'package:flutter/material.dart';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:brutal_wallz/services/haptic_service.dart';

class BrutalRefreshIndicator extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;

  const BrutalRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
  });

  @override
  State<BrutalRefreshIndicator> createState() => _BrutalRefreshIndicatorState();
}

class _BrutalRefreshIndicatorState extends State<BrutalRefreshIndicator> {
  bool _wasArmed = false;

  Future<void> _handleRefresh() async {
    await widget.onRefresh();
    if (mounted) {
      HapticService.instance.trigger(BrutalHapticType.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CustomRefreshIndicator(
      offsetToArmed: 80.0,
      onRefresh: _handleRefresh,
      builder: (
        BuildContext context,
        Widget child,
        IndicatorController controller,
      ) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnimatedBuilder(
          animation: controller,
          child: RepaintBoundary(child: child),
          builder: (BuildContext context, Widget? cachedChild) {
            if (controller.isArmed && !_wasArmed) {
              _wasArmed = true;
              HapticService.instance.trigger(BrutalHapticType.light);
            } else if (!controller.isArmed && _wasArmed) {
              _wasArmed = false;
            }
            return Stack(
              alignment: Alignment.topCenter,
              children: <Widget>[
                if (!controller.isIdle)
                  Positioned(
                    top: 10,
                    child: RepaintBoundary(
                      child: Transform.translate(
                        offset: Offset(0.0, 30.0 * controller.value),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh
                                : Colors.white,
                            border: Border.all(
                              color: isDark
                                  ? Theme.of(context).colorScheme.outline
                                  : Colors.black,
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: isDark ? Colors.black87 : Colors.black,
                                offset: const Offset(4, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (controller.isLoading)
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.black,
                                    strokeWidth: 3,
                                  ),
                                )
                              else
                                Icon(
                                  controller.isArmed
                                      ? Icons.arrow_upward
                                      : Icons.arrow_downward,
                                  color: Colors.black,
                                ),
                              const SizedBox(width: 12),
                              Text(
                                controller.isLoading
                                    ? 'REFRESHING...'
                                    : controller.isArmed
                                        ? 'RELEASE TO REFRESH'
                                        : 'PULL TO REFRESH',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(0.0, 80.0 * controller.value),
                  child: cachedChild,
                ),
              ],
            );
          },
        );
      },
      child: widget.child,
    );
  }
}
