import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brutal_wallz/services/haptic_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> log = <MethodCall>[];

  setUp(() {
    log.clear();
    HapticService.instance.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall methodCall) async {
        log.add(methodCall);
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('triggers expected platform haptic calls for single-beat types',
      () async {
    await HapticService.instance.trigger(BrutalHapticType.selection);
    await HapticService.instance
        .trigger(BrutalHapticType.light, bypassCooldown: true);
    await HapticService.instance
        .trigger(BrutalHapticType.medium, bypassCooldown: true);
    await HapticService.instance
        .trigger(BrutalHapticType.heavy, bypassCooldown: true);
    await HapticService.instance
        .trigger(BrutalHapticType.none, bypassCooldown: true);

    expect(
      log.map((c) => c.arguments).toList(),
      [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.heavyImpact',
      ],
    );
  });

  test('triggers two-beat patterns for success, error, and warning', () async {
    await HapticService.instance.trigger(BrutalHapticType.success);
    expect(
      log.map((c) => c.arguments).toList(),
      ['HapticFeedbackType.lightImpact', 'HapticFeedbackType.mediumImpact'],
    );

    log.clear();
    await HapticService.instance
        .trigger(BrutalHapticType.error, bypassCooldown: true);
    expect(
      log.map((c) => c.arguments).toList(),
      ['HapticFeedbackType.heavyImpact', 'HapticFeedbackType.heavyImpact'],
    );

    log.clear();
    await HapticService.instance
        .trigger(BrutalHapticType.warning, bypassCooldown: true);
    expect(
      log.map((c) => c.arguments).toList(),
      ['HapticFeedbackType.mediumImpact', 'HapticFeedbackType.lightImpact'],
    );
  });

  test('suppresses all haptics when disabled', () async {
    HapticService.instance.enabled = false;
    await HapticService.instance.trigger(BrutalHapticType.heavy);
    await HapticService.instance
        .trigger(BrutalHapticType.success, bypassCooldown: true);

    expect(log, isEmpty);
  });

  test('debounces rapid consecutive triggers within cooldown window', () async {
    await HapticService.instance.trigger(BrutalHapticType.light);
    await HapticService.instance.trigger(BrutalHapticType.heavy);

    expect(log.length, 1);
    expect(log.first.arguments, 'HapticFeedbackType.lightImpact');
  });
}
