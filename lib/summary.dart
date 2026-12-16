import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'log.dart';

const ocean = Color(0xff02121e),
    aqua = Color(0xff6de6ff),
    fog = Color(0xffa9c5d2),
    lime = Color(0xffc6f76a),
    ink = Color(0xff08496a);
const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const label = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
const sub = TextStyle(
  fontSize: 13,
  height: 1.45,
  color: fog,
  fontWeight: FontWeight.w500,
);
String mlText(int ml) => ml < 1000
    ? '$ml'
    : '${ml ~/ 1000},${(ml % 1000).toString().padLeft(3, "0")}';
String dayLabel(DateTime when) => '${when.day} ${months[when.month - 1]}';
String dayName(DateTime now, DateTime next) {
  if (DateUtils.isSameDay(now, next)) return 'Today';
  if (DateUtils.isSameDay(DateTime(now.year, now.month, now.day + 1), next)) {
    return 'Tomorrow';
  }
  return weekdays[next.weekday - 1];
}

String timeText(BuildContext context, int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);

/// Frosted material with a bright top edge and a softer lower reflection.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 26,
    this.bright = false,
    this.onTap,
    this.padding = EdgeInsets.zero,
    this.blur = 0,
    this.tint,
  });
  final Widget child;
  final bool bright;
  final double radius, blur;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? tint;
  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final border = bright
        ? const [Color(0xddffffff), Color(0x48ffffff), Color(0x87e3faff)]
        : const [Color(0x3897e7ff), Color(0x0fcaf4ff), Color(0x2273bece)];
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tint != null
              ? [tint!, tint!.withValues(alpha: .5)]
              : bright
              ? const [Color(0x64ffffff), Color(0x35e8f8ff), Color(0x50ddf4ff)]
              : const [Color(0x95204558), Color(0x70305265), Color(0x4820435b)],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: bright ? .06 : .13),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: CustomPaint(
          foregroundPainter: _Rim(radius, border),
          child: blur > 0
              ? BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                  child: panel,
                )
              : panel,
        ),
      ),
    );
  }
}

class _Rim extends CustomPainter {
  const _Rim(this.radius, this.colors);
  final double radius;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(.55);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius || old.colors != colors;
}

class BubbleButton extends StatelessWidget {
  const BubbleButton(
    this.icon,
    this.hint,
    this.action, {
    super.key,
    this.bright = false,
  });
  final IconData icon;
  final String hint;
  final VoidCallback action;
  final bool bright;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: hint,
    child: Glass(
      radius: 40,
      blur: 12,
      bright: bright,
      onTap: action,
      child: SizedBox.square(
        dimension: bright ? 46 : 54,
        child: Icon(icon, color: Colors.white, size: 23),
      ),
    ),
  );
}

class Sky extends StatelessWidget {
  const Sky({
    super.key,
    required this.today,
    required this.height,
    required this.amount,
    required this.goal,
    required this.onPlan,
    required this.history,
  });
  final DateTime today;
  final double height;
  final int amount, goal;
  final VoidCallback onPlan, history;
  @override
  Widget build(BuildContext context) {
    const shadow = [
      Shadow(color: Color(0x52033151), blurRadius: 9, offset: Offset(0, 2)),
    ];
    final rounded = (amount * 100 / goal).round();
    final pct = amount >= goal ? rounded : math.min(99, rounded);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(19, 9, 19, 22),
              child: Column(
                children: [
                  Row(
                    children: [
                      BubbleButton(
                        Icons.tune_rounded,
                        'Edit plan',
                        onPlan,
                        bright: true,
                      ),
                      Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text.rich(
                              TextSpan(
                                text: 'Today  ',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  shadows: shadow,
                                ),
                                children: [
                                  TextSpan(
                                    text: dayLabel(today),
                                    style: const TextStyle(
                                      color: Color(0xffdceeff),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      BubbleButton(
                        Icons.history_rounded,
                        'Drink history',
                        history,
                        bright: true,
                      ),
                    ],
                  ),
                  const Spacer(),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.water_drop_outlined,
                          color: Colors.white,
                          size: 24,
                          shadows: shadow,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Siptime',
                          style: TextStyle(
                            fontSize: 25,
                            letterSpacing: -.8,
                            fontWeight: FontWeight.w700,
                            shadows: shadow,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 13),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Glass(
                      radius: 60,
                      bright: true,
                      blur: 14,
                      onTap: onPlan,
                      child: SizedBox(
                        height: 82,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  end: (amount / goal).clamp(0, 1).toDouble(),
                                ),
                                duration: const Duration(milliseconds: 720),
                                curve: Curves.easeInOutCubic,
                                builder: (_, v, _) =>
                                    CustomPaint(painter: _Waterline(v)),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                children: [
                                  _value(mlText(amount), 'mL logged'),
                                  _divider(),
                                  Expanded(
                                    flex: 5,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween(end: pct.toDouble()),
                                          duration: const Duration(
                                            milliseconds: 540,
                                          ),
                                          builder: (_, v, _) => Text.rich(
                                            TextSpan(
                                              text: '${v.round()}',
                                              style: const TextStyle(
                                                color: Color(0xff00618a),
                                                fontSize: 44,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -1.7,
                                              ),
                                              children: const [
                                                TextSpan(
                                                  text: '%',
                                                  style: TextStyle(
                                                    fontSize: 25,
                                                    color: Color(0xff317da1),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  _divider(),
                                  _value(mlText(goal), 'mL goal'),
                                ],
                              ),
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
        ],
      ),
    );
  }

  Widget _divider() =>
      Container(width: 1, height: 37, color: const Color(0x33135278));
  Widget _value(String value, String unit) => Expanded(
    flex: 4,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 19,
                color: ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 12,
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Waterline extends CustomPainter {
  const _Waterline(this.level);
  final double level;
  @override
  void paint(Canvas canvas, Size s) {
    if (level <= 0) return;
    for (int j = 0; j < 2; j++) {
      final line = s.height * (1 - level) + j * 3;
      final p = Path()..moveTo(0, s.height);
      for (double x = 0; x <= s.width + 2; x += 2) {
        p.lineTo(x, line + 4 * math.sin(x / 35 + j * 3 + level * 9));
      }
      p
        ..lineTo(s.width, s.height)
        ..close();
      canvas.drawPath(p, Paint()..color = const Color(0x3313bbf4));
    }
  }

  @override
  bool shouldRepaint(_Waterline old) => old.level != level;
}

class Week extends StatelessWidget {
  const Week(this.now, this.log, this.goal, this.history, {super.key});
  final DateTime now;
  final DrinkLog log;
  final int goal;
  final ValueChanged<DateTime> history;
  @override
  Widget build(BuildContext context) {
    final dates = [
      for (int i = 1; i <= 7; i++)
        DateTime(now.year, now.month, now.day - now.weekday + i),
    ];
    return Glass(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(7, 12, 7, 11),
      child: Row(children: [for (final date in dates) _day(date)]),
    );
  }

  Widget _day(DateTime date) {
    final pastOrToday = !date.isAfter(now),
        today = DateUtils.isSameDay(date, now);
    final entries = log.on(date);
    final fill =
        log.amount(date) /
        (entries.isEmpty || today ? goal : entries.last.goal);
    return Expanded(
      child: Semantics(
        label: '${dayLabel(date)}, ${log.amount(date)} mL',
        button: pastOrToday,
        child: InkWell(
          onTap: pastOrToday ? () => history(date) : null,
          child: Column(
            children: [
              Text(
                weekdays[date.weekday - 1].substring(0, 1),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: today ? aqua : fog,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 32,
                height: 37,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: today
                        ? const [Color(0x993876d7), Color(0x776db2e6)]
                        : [
                            const Color(0x2573a5c0),
                            Colors.white.withValues(
                              alpha: pastOrToday ? .14 : .04,
                            ),
                          ],
                  ),
                  border: Border.all(
                    width: today ? 1.6 : 1,
                    color: today ? Colors.white : const Color(0x1Ebcdeff),
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FractionallySizedBox(
                      alignment: Alignment.bottomCenter,
                      heightFactor: fill.clamp(0, 1).toDouble(),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xff9cecff), Color(0xff367cf6)],
                          ),
                        ),
                      ),
                    ),
                    if (fill >= 1)
                      const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${date.day}',
                style: TextStyle(
                  color: today ? Colors.white : fog,
                  fontSize: 13,
                  fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Gauge extends CustomPainter {
  const Gauge(this.fraction);
  final double fraction;
  @override
  void paint(Canvas canvas, Size s) {
    final center = Offset(s.width / 2, s.height * .68);
    final r = math.min(s.width / 2 - 4, s.height * .64);
    for (int i = 0; i < 31; i++) {
      final a = math.pi * (.83 + i * 1.34 / 30);
      final d = Offset(math.cos(a), math.sin(a));
      final lit = i < (31 * fraction).round();
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.3
        ..color = lit ? lime : const Color(0xff375561);
      if (lit) {
        canvas.drawLine(
          center + d * (r - 10),
          center + d * r,
          Paint()
            ..color = const Color(0x90caff60)
            ..strokeWidth = 5
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawLine(center + d * (r - 10), center + d * r, p);
    }
  }

  @override
  bool shouldRepaint(Gauge old) => fraction != old.fraction;
}
