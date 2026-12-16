import 'dart:convert';

String dateId(DateTime date) =>
    (date.year * 10000 + date.month * 100 + date.day).toString();

class Drink {
  const Drink(this.when, this.ml, this.goal, {this.sips = 0, this.glasses = 0});
  final DateTime when;
  final int ml, goal, sips, glasses;
  String get label {
    if (sips > 0) return sips == 1 ? 'Sip' : '$sips sips';
    if (glasses > 0) return glasses == 1 ? 'Glass' : '$glasses glasses';
    return 'Water';
  }

  Map<String, int> toJson() => {
    'at': when.millisecondsSinceEpoch,
    'ml': ml,
    'goal': goal,
    if (sips > 0) 'sips': sips,
    if (glasses > 0) 'glasses': glasses,
  };
  factory Drink.read(Map<String, dynamic> m) => Drink(
    DateTime.fromMillisecondsSinceEpoch(m['at']),
    m['ml'],
    m['goal'],
    sips: m['sips'] ?? 0,
    glasses: m['glasses'] ?? 0,
  );
}

/// Local calendar keys keep a day intact when the phone moves between time zones.
class DrinkLog {
  const DrinkLog([this.entries = const {}]);
  final Map<String, List<Drink>> entries;
  List<Drink> on(DateTime date) => entries[dateId(date)] ?? const [];
  int amount(DateTime date) =>
      on(date).fold(0, (total, item) => total + item.ml);
  DrinkLog add(Drink drink) {
    final key = dateId(drink.when);
    return DrinkLog({
      ...entries,
      key: [...on(drink.when), drink],
    });
  }

  DrinkLog remove(DateTime day, int index) {
    final group = [...on(day)]..removeAt(index);
    final next = {...entries}..remove(dateId(day));
    if (group.isNotEmpty) next[dateId(day)] = group;
    return DrinkLog(next);
  }

  String encode() => jsonEncode(entries);
  factory DrinkLog.decode(String? text) {
    if (text == null) return const DrinkLog();
    final json = jsonDecode(text) as Map<String, dynamic>;
    return DrinkLog(
      json.map((k, v) => MapEntry(k, [for (final r in v) Drink.read(r)])),
    );
  }
}
