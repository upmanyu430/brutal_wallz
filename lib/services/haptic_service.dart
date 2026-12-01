import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Semantic haptic feedback vocabulary for Brutal Wallz.
enum BrutalHapticType {
  /// No haptic feedback.
  none,

  /// Ultra-crisp tick for navigation tabs, switches, and search clear.
  selection,

  /// Subtle tap for opening cards, modals, preview mode, and refresh armed snap.
  light,

  /// Deliberate press for primary actions (apply, download, favorite).
  medium,

  /// High-weight impact for destructive or irreversible confirmations.
  heavy,

  /// Two-beat ascending pattern for completed actions (applied, saved, refreshed).
  success,

  /// Two-beat heavy pattern for failed operations.
  error,

  /// Two-beat crisp alert for warnings or empty-state notices.
  warning,
}

/// Centralized haptic feedback coordinator with semantic patterns,
/// global enable/disable state, and rapid-fire debouncing.
class HapticService {
  HapticService._();

  /// Shared singleton instance used across the app.
  static final HapticService instance = HapticService._();

  /// Minimum interval between consecutive single-beat triggers to prevent
  /// stacked or muddy vibrations from overlapping handlers.
  static const Duration _cooldown = Duration(milliseconds: 35);

  /// Whether haptic feedback is currently enabled.
  bool enabled = true;

  DateTime? _lastTriggerTime;
  int _patternGeneration = 0;

  /// Triggers a semantic haptic feedback [type].
  ///
  /// When [bypassCooldown] is true, the cooldown check is skipped (useful for
  /// explicit completion patterns).
  Future<void> trigger(
    BrutalHapticType type, {
    bool bypassCooldown = false,
  }) async {
    if (!enabled || type == BrutalHapticType.none) return;

    final now = DateTime.now();
    if (!bypassCooldown &&
        _lastTriggerTime != null &&
        now.difference(_lastTriggerTime!) < _cooldown) {
      return;
    }
    _lastTriggerTime = now;

    switch (type) {
      case BrutalHapticType.none:
        return;
      case BrutalHapticType.selection:
        await _safeInvoke(HapticFeedback.selectionClick);
      case BrutalHapticType.light:
        await _safeInvoke(HapticFeedback.lightImpact);
      case BrutalHapticType.medium:
        await _safeInvoke(HapticFeedback.mediumImpact);
      case BrutalHapticType.heavy:
        await _safeInvoke(HapticFeedback.heavyImpact);
      case BrutalHapticType.success:
        await _playPattern(
          first: HapticFeedback.lightImpact,
          delay: const Duration(milliseconds: 65),
          second: HapticFeedback.mediumImpact,
        );
      case BrutalHapticType.error:
        await _playPattern(
          first: HapticFeedback.heavyImpact,
          delay: const Duration(milliseconds: 80),
          second: HapticFeedback.heavyImpact,
        );
      case BrutalHapticType.warning:
        await _playPattern(
          first: HapticFeedback.mediumImpact,
          delay: const Duration(milliseconds: 70),
          second: HapticFeedback.lightImpact,
        );
    }
  }

  /// Plays a two-beat haptic pattern, aborting the second beat if haptics
  /// are disabled or a newer pattern supersedes it.
  Future<void> _playPattern({
    required Future<void> Function() first,
    required Duration delay,
    required Future<void> Function() second,
  }) async {
    final generation = ++_patternGeneration;
    await _safeInvoke(first);
    await Future<void>.delayed(delay);
    if (!enabled || generation != _patternGeneration) return;
    _lastTriggerTime = DateTime.now();
    await _safeInvoke(second);
  }

  Future<void> _safeInvoke(Future<void> Function() feedbackCall) async {
    try {
      await feedbackCall();
    } catch (e) {
      debugPrint('HapticService error: $e');
    }
  }

  /// Resets internal cooldown state for deterministic unit testing.
  @visibleForTesting
  void resetForTest() {
    _lastTriggerTime = null;
    _patternGeneration = 0;
    enabled = true;
  }
}
