import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/services/badge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const badgeChannel = MethodChannel('app_badge_plus');
  const androidNotifChannel = MethodChannel(
    'com.bearmoose.tftiapp/notifications',
  );

  final List<MethodCall> badgeCalls = [];
  final List<MethodCall> androidCalls = [];

  setUp(() async {
    badgeCalls.clear();
    androidCalls.clear();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(badgeChannel, (call) async {
          badgeCalls.add(call);
          if (call.method == 'isSupported') return true;
          return null;
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(androidNotifChannel, (call) async {
          androidCalls.add(call);
          return null;
        });

    await BadgeService.instance.setBadge(0);
    badgeCalls.clear();
    androidCalls.clear();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(badgeChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(androidNotifChannel, null);
  });

  group('BadgeService Unit Tests', () {
    test('initial badge count is 0', () {
      final service = BadgeService.instance;
      expect(service.badgeCount, 0);
    });

    test('setBadge updates badge count and handles negative clamps', () async {
      final service = BadgeService.instance;
      await service.setBadge(5);
      expect(service.badgeCount, 5);

      await service.setBadge(-2);
      expect(service.badgeCount, 0);
    });

    test('incrementBadge increases count', () async {
      final service = BadgeService.instance;
      await service.setBadge(1);
      await service.incrementBadge();
      expect(service.badgeCount, 2);

      await service.incrementBadge(3);
      expect(service.badgeCount, 5);
    });

    test('clearBadge resets count to 0 and calls Android cancel once', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final service = BadgeService.instance;
      await service.setBadge(10);
      expect(service.badgeCount, 10);
      badgeCalls.clear();
      androidCalls.clear();

      await service.clearBadge();
      expect(service.badgeCount, 0);
      expect(
        badgeCalls.where((c) => c.method == 'updateBadge').length,
        1,
      );
      expect(
        androidCalls.where((c) => c.method == 'cancelAllNotifications').length,
        1,
      );
    });

    test('clearBadge forces platform clear even when in-memory count is already 0', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final service = BadgeService.instance;
      expect(service.badgeCount, 0);

      await service.clearBadge();
      expect(
        badgeCalls.where((c) => c.method == 'updateBadge').length,
        1,
      );
      expect(
        androidCalls.where((c) => c.method == 'cancelAllNotifications').length,
        1,
      );
    });

    test('notifies listeners when badge count changes', () async {
      final service = BadgeService.instance;
      int notifications = 0;
      void listener() => notifications++;

      service.addListener(listener);
      await service.setBadge(3);
      expect(notifications, 1);

      await service.incrementBadge();
      expect(notifications, 2);

      await service.clearBadge();
      expect(notifications, 3);

      service.removeListener(listener);
    });
  });
}
