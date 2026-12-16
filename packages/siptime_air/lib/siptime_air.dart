import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Days are ISO weekdays (Monday = 1). Times are local minutes after midnight.
@immutable
class WaterPlan {
  WaterPlan({
    this.enabled = false,
    this.wrist = true,
    this.custom = false,
    this.auto = false,
    this.goal = 2000,
    this.glass = 250,
    this.sip = 25,
    this.wake = 420,
    this.bed = 1380,
    this.start = 540,
    this.end = 1140,
    this.interval = 120,
    Iterable<int> days = const [1, 2, 3, 4, 5, 6, 7],
    Iterable<int> times = const [540, 720, 900, 1080],
  }) : days = _unique(days),
       times = _unique(times) {
    if (goal < 1 ||
        goal > 9999 ||
        glass < 1 ||
        glass > 2000 ||
        sip < 1 ||
        sip > 2000 ||
        interval < 15 ||
        interval > 1440 ||
        [start, end, wake, bed, ...times].any((v) => v < 0 || v >= 1440) ||
        days.any((v) => v < 1 || v > 7)) {
      throw ArgumentError(
        'Invalid volume, reminder time, interval or weekday.',
      );
    }
  }
  factory WaterPlan.automatic({bool wrist = true}) =>
      WaterPlan(auto: true, wrist: wrist);
  final bool enabled, wrist, custom, auto;
  final int goal, glass, sip, wake, bed;
  final int start, end, interval;
  final List<int> days, times;

  static List<int> _unique(Iterable<int> values) =>
      List.unmodifiable(values.toSet().toList()..sort());

  WaterPlan copyWith({
    bool? enabled,
    bool? wrist,
    bool? custom,
    bool? auto,
    int? goal,
    int? glass,
    int? sip,
    int? wake,
    int? bed,
    int? start,
    int? end,
    int? interval,
    Iterable<int>? days,
    Iterable<int>? times,
  }) => WaterPlan(
    enabled: enabled ?? this.enabled,
    wrist: wrist ?? this.wrist,
    custom: custom ?? this.custom,
    auto: auto ?? this.auto,
    goal: goal ?? this.goal,
    glass: glass ?? this.glass,
    sip: sip ?? this.sip,
    wake: wake ?? this.wake,
    bed: bed ?? this.bed,
    start: start ?? this.start,
    end: end ?? this.end,
    interval: interval ?? this.interval,
    days: days ?? this.days,
    times: times ?? this.times,
  );

  int get servings => (goal + glass - 1) ~/ glass;
  int amountFor(int index) =>
      auto && index == servings - 1 ? goal - index * glass : glass;

  List<int> get minutes {
    if (!auto) {
      return custom ? times : [for (int i = start; i <= end; i += interval) i];
    }
    final window = bed - wake;
    if (window < servings * 15) return const [];
    // Center a reminder in each equal slice of the waking window.
    // Round to five-minute marks without drifting across the day.
    return List.generate(
      servings,
      (i) => ((wake + (i + .5) * window / servings) / 5).round() * 5,
    );
  }

  int get requests => minutes.length * (days.length == 7 ? 1 : days.length);

  String? problem({required bool ios}) {
    if (days.isEmpty) return 'Choose at least one day.';
    if (auto && bed <= wake) {
      return 'Set bedtime later than wake-up on the same day.';
    }
    if (auto && bed - wake < servings * 15) {
      return 'Allow 15 minutes per reminder. Choose a longer day or a larger glass.';
    }
    if (!auto && !custom && end < start) {
      return 'Choose an end time on or after the start time.';
    }
    if (minutes.isEmpty) return 'Add at least one time.';
    if (ios && requests > 60) {
      return 'This schedule needs $requests calendar alerts. Choose fewer times or repeat every day to fit 60.';
    }
    return null;
  }

  DateTime? nextAfter(DateTime now, {bool skipToday = false}) {
    for (int offset = skipToday ? 1 : 0; offset <= 7; offset++) {
      final day = DateTime(now.year, now.month, now.day + offset);
      if (!days.contains(day.weekday)) continue;
      for (final minute in minutes) {
        final candidate = DateTime(
          day.year,
          day.month,
          day.day,
          minute ~/ 60,
          minute % 60,
        );
        if (candidate.isAfter(now) && candidate.hour == minute ~/ 60) {
          return candidate;
        }
      }
    }
    return null;
  }

  Map<String, Object> toMap() => {
    'enabled': enabled,
    'wrist': wrist,
    'custom': custom,
    'auto': auto,
    'goal': goal,
    'glass': glass,
    'sip': sip,
    'wake': wake,
    'bed': bed,
    'amounts': List.generate(minutes.length, amountFor),
    'start': start,
    'end': end,
    'interval': interval,
    'days': days,
    'times': times,
    'minutes': minutes,
  };
  String encode() => jsonEncode(toMap());
  factory WaterPlan.decode(String json) {
    final m = jsonDecode(json) as Map<String, dynamic>;
    return WaterPlan(
      enabled: m['enabled'],
      wrist: m['wrist'],
      custom: m['custom'],
      auto: m['auto'] ?? false,
      goal: m['goal'] ?? 2000,
      glass: m['glass'] ?? 250,
      sip: m['sip'] ?? 25,
      wake: m['wake'] ?? 420,
      bed: m['bed'] ?? 1380,
      start: m['start'],
      end: m['end'],
      interval: m['interval'],
      days: List<int>.from(m['days']),
      times: List<int>.from(m['times']),
    );
  }
}

class AirStatus {
  AirStatus(this.data);
  final Map<String, dynamic> data;
  WaterPlan? get saved =>
      data['plan'] == null ? null : WaterPlan.decode(data['plan']);
  bool get exact => data['exact'] ?? false;
  bool get bluetooth => data['bluetooth'] ?? false;
  bool get notifications => data['notifications'] ?? false;
  int get iosMajor => data['iosMajor'] ?? 0;
  int get pending => data['pending'] ?? 0;
  String? get last => data['last'];
  String? get log => data['log'];
  DateTime? get at => (data['at'] ?? 0) == 0
      ? null
      : DateTime.fromMillisecondsSinceEpoch(data['at']);
}

/// No cloud or Google account access. The phone must already be paired.
/// A verified settings command is not proof of physical vibration.
class SiptimeAir {
  const SiptimeAir();
  static const _channel = MethodChannel('app.siptime/air');

  static void registerLicenses() {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const [
        'Fitbit Air Android core',
        'Golden Gate',
        'Mbed TLS',
        'lwIP',
      ], await rootBundle.loadString('packages/siptime_air/notices.txt'));
    });
  }

  Future<AirStatus> status({bool repair = false}) async => AirStatus(
    await _channel.invokeMapMethod<String, dynamic>('status', {
          'repair': repair,
        }) ??
        {},
  );

  Future<void> save(WaterPlan plan) async {
    final issue = plan.problem(
      ios: defaultTargetPlatform == TargetPlatform.iOS,
    );
    if (plan.enabled && issue != null) throw ArgumentError(issue);
    await _channel.invokeMethod<void>('save', {
      ...plan.toMap(),
      'plan': plan.encode(),
    });
  }

  Future<String> test({required bool wrist, int glass = 250}) async =>
      await _channel.invokeMethod<String>('test', {
        'wrist': wrist,
        'glass': glass,
      }) ??
      'UNAVAILABLE';

  Future<void> saveLog(String json, {required String? previous}) =>
      _channel.invokeMethod<void>('log', {'log': json, 'previous': previous});

  void onLogChanged(VoidCallback? listener) {
    _channel.setMethodCallHandler(
      listener == null
          ? null
          : (call) async {
              if (call.method == 'logChanged') listener();
            },
    );
  }

  Future<void> open(String destination) async {
    if (!const [
      'settings',
      'exact',
      'shortcuts',
      'store',
    ].contains(destination)) {
      throw ArgumentError.value(destination);
    }
    if (await _channel.invokeMethod<bool>(destination) == false) {
      throw PlatformException(
        code: 'OPEN',
        message: 'Could not open $destination.',
      );
    }
  }
}
