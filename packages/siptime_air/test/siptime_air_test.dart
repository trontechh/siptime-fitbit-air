import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siptime_air/siptime_air.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Auto centers each serving in the waking window', () {
    final plan = WaterPlan.automatic();
    expect(plan.enabled, false);
    expect(plan.minutes, [480, 600, 720, 840, 960, 1080, 1200, 1320]);
    expect(plan.copyWith(glass: 500).minutes, [540, 780, 1020, 1260]);
    final changed = plan.copyWith(goal: 2100);
    expect(changed.minutes.length, 9);
    expect(changed.toMap()['amounts'], [
      250,
      250,
      250,
      250,
      250,
      250,
      250,
      250,
      100,
    ]);
    expect(WaterPlan.decode(changed.encode()).toMap(), changed.toMap());
    expect(plan.copyWith(goal: 120).amountFor(0), 120);
  });
  test('Auto avoids duplicate slots and checks minimum spacing', () {
    final plan = WaterPlan.automatic().copyWith(wake: 427, bed: 1333);
    for (int n = 1; n <= 60; n++) {
      final slots = plan.copyWith(goal: 100 * n, glass: 100).minutes;
      expect(slots.length, n);
      expect(slots.first, greaterThan(plan.wake));
      expect(slots.last, lessThan(plan.bed));
      for (int i = 1; i < slots.length; i++) {
        expect(slots[i] - slots[i - 1], greaterThanOrEqualTo(15));
      }
    }
    expect(plan.copyWith(goal: 9999, glass: 1).problem(ios: false), isNotNull);
    expect(plan.copyWith(wake: plan.bed).problem(ios: false), isNotNull);
    expect(() => plan.copyWith(glass: 0), throwsArgumentError);
    expect(() => plan.copyWith(goal: 0), throwsArgumentError);
  });
  test('Meeting the goal skips today and honors the next selected weekday', () {
    final plan = WaterPlan.automatic().copyWith(days: [1, 2, 3, 4, 5]);
    final friday = DateTime(2026, 12, 18, 8, 1);
    expect(plan.nextAfter(friday), DateTime(2026, 12, 18, 10));
    expect(plan.nextAfter(friday, skipToday: true), DateTime(2026, 12, 21, 8));
  });
  test('Upgrade preserves manual plans and delivery preferences', () {
    final legacy = WaterPlan(
      enabled: true,
      custom: true,
      times: [517, 1060],
      days: [2],
      wrist: false,
    );
    final map = legacy.toMap()
      ..removeWhere(
        (k, _) => {
          'auto',
          'goal',
          'glass',
          'sip',
          'amounts',
          'wake',
          'bed',
        }.contains(k),
      );
    final restored = WaterPlan.decode(jsonEncode(map));
    expect(restored.toMap(), legacy.toMap());
  });
  test('Upgrade uses an editable default sip without changing servings', () {
    final old = WaterPlan.automatic().copyWith(glass: 320, enabled: true);
    final map = old.toMap()..remove('sip');
    final upgraded = WaterPlan.decode(jsonEncode(map));
    expect(upgraded.sip, 25);
    final updated = WaterPlan.decode(upgraded.copyWith(sip: 35).encode());
    expect(updated.sip, 35);
    expect(updated.minutes, old.minutes);
    expect(updated.glass, 320);
    expect(() => updated.copyWith(sip: 0), throwsArgumentError);
    expect(() => updated.copyWith(sip: 2001), throwsArgumentError);
  });
  test('Interval includes start but never exceeds the end', () {
    final plan = WaterPlan(start: 480, end: 610, interval: 60);
    expect(plan.minutes, [480, 540, 600]);
    expect(plan.copyWith(end: 600).minutes, [480, 540, 600]);
    expect(plan.copyWith(end: 480).minutes, [480]);
    expect(plan.copyWith(end: 479).problem(ios: false), isNotNull);
  });
  test('Explicit times and ISO weekdays are normalized and persisted', () {
    final plan = WaterPlan(
      enabled: true,
      custom: true,
      times: [1199, 40, 40],
      days: [7, 1, 1],
    );
    expect(plan.minutes, [40, 1199]);
    expect(plan.days, [1, 7]);
    expect(WaterPlan.decode(plan.encode()).toMap(), plan.toMap());
    expect(plan.copyWith(times: []).problem(ios: true), isNotNull);
    expect(plan.copyWith(days: []).problem(ios: false), isNotNull);
  });
  test('Invalid input cannot enter the interval loop', () {
    expect(() => WaterPlan(interval: 0), throwsArgumentError);
    expect(() => WaterPlan(times: [1440]), throwsArgumentError);
    expect(() => WaterPlan(days: [0]), throwsArgumentError);
  });
  test('No repeated reminder at the same minute, across year boundary', () {
    final plan = WaterPlan(custom: true, days: [1], times: [0]);
    expect(plan.nextAfter(DateTime(2026, 12, 28)), DateTime(2027, 1, 4));
    expect(plan.nextAfter(DateTime(2027, 1, 3, 23, 59)), DateTime(2027, 1, 4));
    expect(plan.copyWith(days: []).nextAfter(DateTime.now()), isNull);
  });
  test('iOS daily compression and alert budget', () {
    final plan = WaterPlan(interval: 30);
    expect(plan.requests, 21);
    expect(plan.problem(ios: true), isNull);
    final weekdays = plan.copyWith(days: [1, 2, 3, 4, 5]);
    expect(weekdays.requests, 105);
    expect(weekdays.problem(ios: true), isNotNull);
    expect(weekdays.problem(ios: false), isNull);
  });
  test(
    'Plugin passes explicit times and transport choice over the channel',
    () async {
      const channel = MethodChannel('app.siptime/air');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'test') return 'accepted';
        if (call.method == 'status') {
          return {'plan': calls.first.arguments['plan']};
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      const air = SiptimeAir();
      final plan = WaterPlan(enabled: true, custom: true, times: [77, 63]);
      await air.save(plan);
      expect(jsonDecode(calls.single.arguments['plan'])['minutes'], [63, 77]);
      expect(calls.single.arguments['minutes'], [63, 77]);
      expect((await air.status()).saved!.encode(), plan.encode());
      expect(await air.test(wrist: true), 'accepted');
      expect(calls.last.arguments['wrist'], true);
      await expectLater(
        air.save(plan.copyWith(times: [])),
        throwsArgumentError,
      );
      expect(calls.length, 3);
    },
  );
}
