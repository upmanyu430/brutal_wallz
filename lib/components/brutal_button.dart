import 'package:flutter/material.dart';
import 'package:brutal_wallz/services/haptic_service.dart';

/// A custom neo-brutalist styled button featuring high-contrast borders,
/// hard offset drop shadows (no blur), and physical translation animations upon interaction.
class BrutalButton extends StatefulWidget {
  const BrutalButton({
    super.key,
    required this.child,
    required this.color,
    required this.shadowOffset,
    required this.onTap,
    this.decoration,
    this.isActive = false,
    this.borderWidth = 4.0,
    this.borderColor,
    this.shadowColor,
    this.hapticType = BrutalHapticType.medium,
    this.hapticOnTapUp = false,
  });

  /// The widget content rendered inside the button (e.g. text or icon).
  final Widget child;

  /// Background fill color when no custom [decoration] is supplied.
  final Color color;

  /// The distance (in pixels) the hard shadow extends diagonally when unpressed.
  final double shadowOffset;

  /// Callback triggered when the user taps and releases the button.
  final void Function() onTap;

  /// Optional custom decoration to override or augment background and border styling.
  final BoxDecoration? decoration;

  /// Whether the button is locked in an active/pressed state (e.g., in navigation bars).
  final bool isActive;

  /// Width of the solid black border surrounding the button.
  final double borderWidth;

  /// Optional border color override (defaults to [Colors.black]).
  final Color? borderColor;

  /// Optional shadow color override (defaults to [Colors.black]).
  final Color? shadowColor;

  /// Semantic haptic feedback played when this button is interacted with.
  final BrutalHapticType hapticType;

  /// When true, haptic feedback fires on [onTapUp] instead of [onTapDown]
  /// so scroll gestures starting on a button inside a scrollable list/grid
  /// do not trigger accidental haptics.
  final bool hapticOnTapUp;

  @override
  State<BrutalButton> createState() {
    return _BrutalButtonState();
  }
}

class _BrutalButtonState extends State<BrutalButton> {
  /// Tracks whether the button is currently held down by the user.
  bool isPressed = false;

  @override
  Widget build(BuildContext context) {
    // Button is rendered in pressed state if tapped or marked active externally
    final active = isPressed || widget.isActive;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final resolvedShadowColor =
        widget.shadowColor ?? (isDark ? Colors.black87 : Colors.black);

    return GestureDetector(
      // When tap starts, sink the button into its shadow
      onTapDown: (_) {
        if (!widget.hapticOnTapUp) {
          HapticService.instance.trigger(widget.hapticType);
        }
        setState(() => isPressed = true);
      },
      // When tap completes, reset position and fire the callback
      onTapUp: (_) {
        if (widget.hapticOnTapUp) {
          HapticService.instance.trigger(widget.hapticType);
        }
        setState(() => isPressed = false);
        widget.onTap();
      },
      // When tap is aborted/cancelled, reset position without triggering onTap
      onTapCancel: () => setState(() => isPressed = false),
      child: RepaintBoundary(
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.passthrough,
          children: [
            // Static hard shadow layer — never repaints during press animation
            Positioned.fill(
              child: Transform.translate(
                offset: Offset(widget.shadowOffset, widget.shadowOffset),
                child: DecoratedBox(
                  decoration: (widget.decoration ?? const BoxDecoration())
                      .copyWith(color: resolvedShadowColor),
                ),
              ),
            ),
            // Foreground button face — composite-only transform translation
            AnimatedContainer(
              duration: const Duration(milliseconds: 100),
              transform: Matrix4.translationValues(
                active ? widget.shadowOffset : 0,
                active ? widget.shadowOffset : 0,
                0,
              ),
              decoration: (widget.decoration ?? const BoxDecoration()).copyWith(
                color: widget.decoration == null ? widget.color : null,
                border: Border.all(
                  color: widget.borderColor ??
                      (isDark
                          ? Theme.of(context).colorScheme.outline
                          : Colors.black),
                  width: widget.borderWidth,
                ),
              ),
              child: widget.child,
            ),
          ],
        ),
      ),
    );
  }
}
