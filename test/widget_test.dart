import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:siptime/main.dart';
import 'package:siptime/log.dart';
import 'package:siptime_air/siptime_air.dart';
import 'package:siptime/delivery.dart';

class FakeAir extends SiptimeAir {
  WaterPlan? plan;
  bool? lastTest;
  String? log;
  VoidCallback? changed;
  @override
  void onLogChanged(VoidCallback? listener) => changed = listener;

  @override
  Future<AirStatus> status({bool repair = false}) async => AirStatus({
    'plan': plan?.encode(),
    'log': log,
    'notifications': true,
    'bluetooth': true,
    'exact': true,
    'iosMajor': 27,
    'pending': plan?.requests ?? 0,
  });

  @override
  Future<void> save(WaterPlan plan) async {
    this.plan = plan;
  }

  @override
  Future<void> saveLog(String json, {required String? previous}) async {
    expect(previous, log);
    log = json;
  }

  @override
  Future<String> test({required bool wrist, int glass = 250}) async {
    lastTest = wrist;
    return wrist ? 'AIR_NOT_FOUND' : 'phone';
  }
}

Future<FakeAir> launch(
  WidgetTester tester, {
  bool ios = false,
  WaterPlan? plan,
  Size size = const Size(410, 920),
}) async {
  final air = FakeAir()..plan = plan;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(Siptime(air: air, ios: ios));
  await tester.pumpAndSettle();
  return air;
}

Future<void> tap(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A phone reply updates progress before the next manual log', (
    tester,
  ) async {
    final air = await launch(tester);
    final first = Drink(DateTime.now(), 250, 2000);
    air.log = const DrinkLog().add(first).encode();
    air.changed!();
    await tester.pumpAndSettle();
    expect(find.text('1,750 mL left'), findsOneWidget);
    await tap(tester, find.text('Glass'));
    expect(DrinkLog.decode(air.log).amount(first.when), 500);
    expect(find.text('1,500 mL left'), findsOneWidget);
  });

  testWidgets('Reply while editing history does not delete the wrong drink', (
    tester,
  ) async {
    final air = await launch(tester);
    await tap(tester, find.text('Glass'));
    await tap(tester, find.byTooltip('Drink history'));
    final second = Drink(DateTime.now(), 180, 2000);
    air.log = DrinkLog.decode(air.log).add(second).encode();
    air.changed!();
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Remove entry'));
    expect(DrinkLog.decode(air.log).amount(second.when), 430);
    expect(find.textContaining('Drink history has changed'), findsOneWidget);
  });

  testWidgets(
    'Single switch controls the saved schedule, including manual times',
    (tester) async {
      final air = await launch(tester);
      final master = find.byKey(const Key('master'));
      expect(find.text('8 taps'), findsOneWidget);
      await tap(tester, master);
      expect(air.plan!.enabled, true);
      expect(air.plan!.auto, true);
      await tap(tester, find.byTooltip('Edit plan'));
      await tap(tester, find.text('Times'));
      expect(find.text('Add time'), findsOneWidget);
      await tap(tester, find.text('Weekdays only'));
      await tap(tester, find.text('Save plan'));
      expect(air.plan!.days, [1, 2, 3, 4, 5]);
      expect(air.plan!.custom, true);
      expect(air.plan!.enabled, true);
      await tap(tester, master);
      expect(air.plan!.enabled, false);
      expect(air.plan!.custom, true);
    },
  );

  testWidgets(
    'An existing manual plan can switch to Auto and preview the new goal',
    (tester) async {
      final air = await launch(tester, plan: WaterPlan(interval: 60));
      await tap(tester, find.byTooltip('Edit plan'));
      expect(find.text('Remind me every'), findsOneWidget);
      await tap(tester, find.text('Auto'));
      await tap(tester, find.text('Daily goal').last);
      await tap(tester, find.text('2500'));
      await tap(tester, find.text('Done'));
      expect(find.text('10 taps per day'), findsOneWidget);
      await tap(tester, find.text('Save plan'));
      expect(air.plan!.goal, 2500);
      expect(air.plan!.minutes.length, 10);
      expect(air.plan!.enabled, false);
      expect(find.text('10 taps'), findsOneWidget);
    },
  );

  testWidgets('Progress uses logged amounts and offers the remaining portion', (
    tester,
  ) async {
    final air = await launch(
      tester,
      plan: WaterPlan.automatic().copyWith(goal: 350),
    );
    await tap(tester, find.text('Glass'));
    expect(find.text('100 mL left'), findsOneWidget);
    await tap(tester, find.byTooltip('More amounts'));
    await tap(tester, find.text('Remaining · 100 mL'));
    expect(find.text('Goal reached'), findsOneWidget);
    expect(DrinkLog.decode(air.log).amount(DateTime.now()), 350);
    await tap(tester, find.byTooltip('Drink history'));
    await tap(tester, find.byTooltip('Remove entry').first);
    expect(DrinkLog.decode(air.log).amount(DateTime.now()), 250);
    expect(find.text('100 mL left'), findsOneWidget);
  });

  testWidgets(
    'Sip sizes persist, and changes keep the previous log and schedule intact',
    (tester) async {
      final air = await launch(tester);
      await tap(tester, find.text('Sip'));
      await tap(tester, find.byTooltip('Edit plan'));
      await tap(tester, find.text('Sip size'));
      await tap(tester, find.widgetWithText(ActionChip, '15'));
      await tap(tester, find.text('Done'));
      await tap(tester, find.text('Save plan'));
      expect(air.plan!.sip, 15);
      expect(air.plan!.minutes, WaterPlan.automatic().minutes);
      await tap(tester, find.text('Sip'));
      await tap(tester, find.text('Glass'));
      final log = DrinkLog.decode(air.log);
      expect(log.amount(DateTime.now()), 290);
      await tap(tester, find.byTooltip('Drink history'));
      for (final text in ['Sip · 25 mL', 'Sip · 15 mL', 'Glass · 250 mL']) {
        expect(find.text(text), findsOneWidget);
      }
    },
  );
  testWidgets('Count multiple sips and glasses and enter a custom drink', (
    tester,
  ) async {
    final air = await launch(tester, size: const Size(320, 650));
    final more = find.byTooltip('More amounts');
    await tap(tester, more);
    await tap(tester, find.byTooltip('Increase count'));
    await tap(tester, find.text('Log 75 mL'));
    await tap(tester, more);
    await tap(tester, find.text('Glasses'));
    await tap(tester, find.text('Log 500 mL'));
    await tap(tester, more);
    await tap(tester, find.text('Custom amount'));
    await tester.enterText(find.byType(TextField), '180');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Log water'));
    final entries = DrinkLog.decode(air.log).on(DateTime.now());
    expect(entries.map((d) => d.ml), [75, 500, 180]);
    expect(entries.map((d) => d.label), ['3 sips', '2 glasses', 'Water']);
  });
  testWidgets(
    'Unconfirmed wrist delivery and phone tests have distinct results',
    (tester) async {
      final air = await launch(tester);
      await tap(tester, find.text('Reminders'));
      await tap(tester, find.text('Test wrist tap'));
      expect(air.lastTest, true);
      expect(find.textContaining('Pair your Air'), findsOneWidget);
      await tap(tester, find.text('Phone only'));
      await tap(tester, find.text('Test notification'));
      expect(air.lastTest, false);
      expect(find.text('Phone reminder posted.'), findsOneWidget);
    },
  );

  testWidgets(
    'Narrow iPhone shows the automation requirement and supports phone alerts',
    (tester) async {
      await launch(tester, ios: true, size: const Size(320, 650));
      await tap(tester, find.text('Reminders'));
      expect(find.textContaining('Requires AirBuzz'), findsOneWidget);
      final list = find.byType(ListView);
      await tester.drag(list, const Offset(0, -285));
      await tester.pumpAndSettle();
      expect(find.text('Get AirBuzz'), findsOneWidget);
      await tester.drag(list, const Offset(0, 600));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Phone only'));
      expect(find.textContaining('Drink water'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Logging, restoring and removing drinks keeps local days independent',
    () {
      final start = DateTime(2026, 12, 31, 23, 59);
      final tomorrow = DateTime(2027, 1, 1);
      final log = const DrinkLog()
          .add(Drink(start, 180, 2000))
          .add(Drink(tomorrow, 275, 2500));
      final decoded = DrinkLog.decode(log.encode());
      expect(decoded.amount(start), 180);
      expect(decoded.amount(tomorrow), 275);
      expect(decoded.remove(start, 0).amount(start), 0);
      expect(decoded.on(tomorrow).first.goal, 2500);
    },
  );
  test('Phone fallback is not reported as a confirmed tap', () {
    expect(describeDelivery('BUSY/phone'), contains('Wrist unconfirmed'));
    expect(describeDelivery('queued'), contains('Test queued'));
  });
}
