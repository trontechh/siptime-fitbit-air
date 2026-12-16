import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:siptime_air/siptime_air.dart';
import 'delivery.dart';
import 'log.dart';
import 'summary.dart';

Future<T?> panel<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x69253b49),
      builder: (c) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(c).height * .91,
                maxWidth: 570,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xf00b354b),
                    Color(0xf4021525),
                    Color(0xfb071e2d),
                  ],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
                border: Border(top: BorderSide(color: Color(0x80dbfdff))),
              ),
              child: SafeArea(top: false, child: child),
            ),
          ),
        ),
      ),
    );

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 15, 15, 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              letterSpacing: -.7,
            ),
          ),
        ),
        IconButton.filledTonal(
          onPressed: () => Navigator.pop(context),
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
  );
}

Future<int?> quantity(
  BuildContext context,
  String title,
  int initial,
  int limit, {
  String action = 'Done',
  List<int>? presets,
}) => panel<int>(context, _Quantity(title, initial, limit, action, presets));

class _Quantity extends StatefulWidget {
  const _Quantity(
    this.title,
    this.initial,
    this.limit,
    this.action,
    this.presets,
  );
  final List<int>? presets;
  final int initial, limit;
  final String title, action;
  @override
  State<_Quantity> createState() => _QuantityState();
}

class _QuantityState extends State<_Quantity> {
  late final controller = TextEditingController(
    text: widget.initial.toString(),
  );
  @override
  void initState() {
    super.initState();
    controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: controller.text.length,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = int.tryParse(controller.text) ?? 0;
    final ok = amount > 0 && amount <= widget.limit;
    void done() {
      if (ok) Navigator.pop(context, amount);
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(widget.title),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 4, 21, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  autofocus: true,
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => done(),
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    suffixText: 'mL',
                    errorText: ok ? null : 'Enter 1 to ${widget.limit} mL',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value
                        in widget.presets ??
                            (widget.limit > 2000
                                ? [1500, 2000, 2500, 3000]
                                : [150, 250, 350, 500]))
                      ActionChip(
                        label: Text('$value'),
                        onPressed: () => setState(() {
                          controller.text = value.toString();
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: ok ? done : null,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  child: Text(widget.action, style: label),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Portions extends StatefulWidget {
  const Portions(this.plan, this.left, {super.key});
  final WaterPlan plan;
  final int left;

  @override
  State<Portions> createState() => _PortionsState();
}

class _PortionsState extends State<Portions> {
  bool sips = true;
  int count = 2;
  WaterPlan get plan => widget.plan;

  Future<void> custom() async {
    final amount = await quantity(
      context,
      'Custom amount',
      plan.glass,
      2000,
      action: 'Log water',
    );
    if (mounted && amount != null) save(amount);
  }

  void save(int ml, {bool counted = false}) => Navigator.pop(
    context,
    Drink(
      DateTime.now(),
      ml,
      plan.goal,
      sips: counted && sips ? count : 0,
      glasses: counted && !sips ? count : 0,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final unit = sips ? plan.sip : plan.glass;
    final total = unit * count;
    final name = sips
        ? (count == 1 ? 'sip' : 'sips')
        : (count == 1 ? 'glass' : 'glasses');
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _Title('Log water'),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 0, 19, 19),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: true,
                      label: Text('Sips'),
                      icon: Icon(Icons.water_drop_outlined),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text('Glasses'),
                      icon: Icon(Icons.local_drink_outlined),
                    ),
                  ],
                  selected: {sips},
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: aqua,
                    selectedForegroundColor: ocean,
                  ),
                  onSelectionChanged: (v) => setState(() => sips = v.first),
                ),
                const SizedBox(height: 18),
                Glass(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 17,
                  ),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Decrease count',
                        onPressed: count <= 1
                            ? null
                            : () => setState(() => count--),
                        icon: const Icon(Icons.remove_rounded),
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            children: [
                              Text(
                                '$count $name',
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text('$unit mL each', style: sub),
                            ],
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Increase count',
                        onPressed: count >= 99
                            ? null
                            : () => setState(() => count++),
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => save(total, counted: true),
                  child: Text('Log ${mlText(total)} mL', style: label),
                ),
                const Divider(height: 30),
                Wrap(
                  spacing: 8,
                  runSpacing: 5,
                  children: [
                    if (widget.left > 0 && widget.left < plan.glass)
                      ActionChip(
                        label: Text('Remaining · ${widget.left} mL'),
                        onPressed: () => save(widget.left),
                      ),
                    if (plan.glass.isEven)
                      ActionChip(
                        label: Text('½ glass · ${plan.glass ~/ 2} mL'),
                        onPressed: () => save(plan.glass ~/ 2),
                      ),
                    ActionChip(
                      label: const Text('Bottle · 500 mL'),
                      onPressed: () => save(500),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Custom amount'),
                      onPressed: custom,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DrinkHistory extends StatelessWidget {
  const DrinkHistory(this.date, this.log, {super.key});
  final DateTime date;
  final DrinkLog log;
  @override
  Widget build(BuildContext context) {
    final entries = log.on(date);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Title('Water log  ·  ${dayLabel(date)}'),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
            children: [
              Text(
                '${mlText(log.amount(date))} mL',
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: aqua,
                ),
              ),
              const SizedBox(height: 12),
              if (entries.isEmpty)
                const Text('No drinks logged on this day.', style: sub),
              for (int i = entries.length - 1; i >= 0; i--)
                ListTile(
                  leading: Icon(
                    entries[i].glasses > 0
                        ? Icons.local_drink_outlined
                        : Icons.water_drop_rounded,
                    color: aqua,
                  ),
                  title: Text(
                    '${entries[i].label} · ${mlText(entries[i].ml)} mL',
                  ),
                  subtitle: Text(
                    TimeOfDay.fromDateTime(entries[i].when).format(context),
                  ),
                  contentPadding: EdgeInsets.zero,
                  trailing: IconButton(
                    tooltip: 'Remove entry',
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    onPressed: () => Navigator.pop(context, i),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class PlanEditor extends StatefulWidget {
  const PlanEditor(
    this.plan,
    this.air,
    this.status,
    this.ios,
    this.delivery, {
    super.key,
  });
  final WaterPlan plan;
  final SiptimeAir air;
  final AirStatus status;
  final bool ios, delivery;
  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late WaterPlan p = widget.plan;
  late bool delivery = widget.delivery;
  bool busy = false;
  String? feedback;

  void change(WaterPlan next) => setState(() {
    p = next;
    feedback = null;
  });
  Future<void> editSip() async {
    final ml = await quantity(
      context,
      'Sip size',
      p.sip,
      2000,
      presets: const [10, 15, 25, 50],
    );
    if (ml != null && mounted) change(p.copyWith(sip: ml));
  }

  Future<void> editAmount(bool goal) async {
    final v = await quantity(
      context,
      goal ? 'Daily goal' : 'Glass size',
      goal ? p.goal : p.glass,
      goal ? 9999 : 2000,
    );
    if (v != null && mounted) {
      change(goal ? p.copyWith(goal: v) : p.copyWith(glass: v));
    }
  }

  Future<void> pick(int minute, ValueChanged<int> callback) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time != null && mounted) callback(time.hour * 60 + time.minute);
  }

  Future<void> perform(String name) async {
    if (busy) return;
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      if (name == 'test' || name == 'phone') {
        final code = await widget.air.test(
          wrist: name == 'test' && p.wrist,
          glass: p.glass,
        );
        if (mounted) setState(() => feedback = describeDelivery(code));
      } else {
        await widget.air.open(name);
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => feedback = e.message ?? describeDelivery(e.code));
      }
    } catch (_) {
      if (mounted) {
        setState(() => feedback = 'Could not complete the request. Try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String caption,
    String value,
    VoidCallback tap, {
    Color color = Colors.white,
  }) => Expanded(
    child: Glass(
      radius: 19,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
      onTap: tap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(caption, style: sub),
                ),
              ),
              const Icon(Icons.edit_outlined, size: 15, color: fog),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget options(List<String> labels, int selected, ValueChanged<int> pick) =>
      Glass(
        radius: 20,
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (int i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == selected,
                  child: TextButton(
                    onPressed: () => pick(i),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 11,
                      ),
                      minimumSize: const Size(0, 43),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: i == selected
                          ? aqua
                          : Colors.transparent,
                      foregroundColor: i == selected ? ocean : Colors.white,
                    ),
                    child: Text(
                      labels[i],
                      textAlign: TextAlign.center,
                      style: label,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final issue = p.problem(ios: widget.ios);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Title('Water plan'),
        Padding(
          padding: const EdgeInsets.fromLTRB(19, 0, 19, 10),
          child: options(
            ['Schedule', 'Delivery'],
            delivery ? 1 : 0,
            (i) => setState(() => delivery = i == 1),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            key: ValueKey(delivery),
            padding: const EdgeInsets.fromLTRB(19, 6, 19, 16),
            children: delivery ? deviceFields() : timing(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(19, 6, 19, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (issue != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    issue,
                    style: const TextStyle(color: Color(0xffffc5ad)),
                  ),
                ),
              FilledButton(
                onPressed: busy || issue != null
                    ? null
                    : () => Navigator.pop(context, p),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                child: const Text('Save plan', style: label),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> timing() {
    final times = p.minutes;
    final start = p.auto ? p.wake : p.start, end = p.auto ? p.bed : p.end;
    return [
      Row(
        children: [
          field(
            'Daily goal',
            '${mlText(p.goal)} mL',
            () => editAmount(true),
            color: lime,
          ),
          const SizedBox(width: 7),
          field(
            'Glass size',
            '${p.glass} mL',
            () => editAmount(false),
            color: aqua,
          ),
          const SizedBox(width: 7),
          field('Sip size', '${p.sip} mL', editSip, color: aqua),
        ],
      ),
      const SizedBox(height: 17),
      options(
        ['Auto', 'Intervals', 'Times'],
        p.auto
            ? 0
            : p.custom
            ? 2
            : 1,
        (v) => change(p.copyWith(auto: v == 0, custom: v == 2)),
      ),
      const SizedBox(height: 12),
      if (!p.custom || p.auto) ...[
        Row(
          children: [
            field(
              p.auto ? 'Wake up' : 'Start',
              timeText(context, start),
              () => pick(
                start,
                (m) =>
                    change(p.auto ? p.copyWith(wake: m) : p.copyWith(start: m)),
              ),
            ),
            const SizedBox(width: 10),
            field(
              p.auto ? 'Bedtime' : 'End by',
              timeText(context, end),
              () => pick(
                end,
                (m) => change(p.auto ? p.copyWith(bed: m) : p.copyWith(end: m)),
              ),
            ),
          ],
        ),
        if (!p.auto)
          Row(
            children: [
              const Expanded(child: Text('Remind me every', style: label)),
              DropdownButton<int>(
                value: p.interval,
                items: [
                  for (final v in {
                    15,
                    20,
                    30,
                    45,
                    60,
                    75,
                    90,
                    120,
                    150,
                    180,
                    240,
                    p.interval,
                  })
                    DropdownMenuItem(value: v, child: Text('$v min')),
                ],
                onChanged: (v) => change(p.copyWith(interval: v)),
              ),
            ],
          ),
      ],
      Row(
        children: [
          const Expanded(child: Text('Repeat', style: label)),
          TextButton(
            onPressed: () => change(
              p.copyWith(
                days: p.days.length == 7
                    ? [1, 2, 3, 4, 5]
                    : [1, 2, 3, 4, 5, 6, 7],
              ),
            ),
            child: Text(p.days.length == 7 ? 'Weekdays only' : 'Every day'),
          ),
        ],
      ),
      Row(
        children: [
          for (int d = 1; d <= 7; d++)
            Expanded(
              child: Semantics(
                label: weekdays[d - 1],
                selected: p.days.contains(d),
                child: InkWell(
                  onTap: () {
                    final days = p.days.toSet();
                    if (!days.add(d)) days.remove(d);
                    change(p.copyWith(days: days));
                  },
                  child: Container(
                    height: 43,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.days.contains(d)
                          ? aqua
                          : const Color(0x22d0ecff),
                    ),
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      'MTWTFSS'[d - 1],
                      style: label.copyWith(
                        color: p.days.contains(d) ? ocean : fog,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        '${times.length} ${p.wrist ? (times.length == 1 ? "tap" : "taps") : (times.length == 1 ? "alert" : "alerts")} per day',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      if (p.auto && times.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            'One reminder per glass, spaced across your waking hours.${p.goal % p.glass == 0 ? "" : " Last serving · ${p.goal % p.glass} mL."}',
            style: sub,
          ),
        ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 7,
        runSpacing: 7,
        children: [
          for (final m in times)
            if (p.auto || !p.custom)
              Glass(
                radius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                child: Text(
                  timeText(context, m),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            else
              InputChip(
                label: Text(timeText(context, m)),
                onPressed: () => editTime(m),
                onDeleted: () =>
                    change(p.copyWith(times: p.times.where((v) => v != m))),
              ),
          if (!p.auto && p.custom)
            ActionChip(
              avatar: const Icon(Icons.add, size: 17),
              label: const Text('Add time'),
              onPressed: () => editTime(null),
            ),
        ],
      ),
      if (feedback != null) Text(feedback!, style: sub),
      const SizedBox(height: 12),
      if (!p.enabled)
        const Text(
          'Use the Reminders switch on the home screen to turn this plan on.',
          style: sub,
        ),
    ];
  }

  void editTime(int? old) =>
      pick(old ?? (p.times.isEmpty ? 540 : (p.times.last + 60) % 1440), (v) {
        if (p.times.contains(v) && old != v) {
          setState(() => feedback = 'That time is already in the schedule.');
          return;
        }
        change(p.copyWith(times: [...p.times.where((m) => m != old), v]));
      });

  List<Widget> deviceFields() {
    final status = widget.status;
    return [
      options(
        ['Fitbit Air', 'Phone only'],
        p.wrist ? 0 : 1,
        (v) => change(p.copyWith(wrist: v == 0)),
      ),
      const SizedBox(height: 18),
      if (p.wrist && widget.ios) ...[
        const Text('Requires AirBuzz and iOS 27+', style: label),
        const SizedBox(height: 8),
        const Text(
          '1. Pair your Air in Google Health. Install AirBuzz and test Quick.\n\n2. In Shortcuts, create a Notification automation for Siptime. Filter the title to “Water break”.\n\n3. Select Run Immediately and add Buzz My Air with Quick. Allow it while locked.',
          style: sub,
        ),
        Wrap(
          children: [
            TextButton(
              onPressed: () => perform('store'),
              child: const Text('Get AirBuzz'),
            ),
            TextButton(
              onPressed: () => perform('shortcuts'),
              child: const Text('Open Shortcuts'),
            ),
          ],
        ),
        const Text(
          'Without that automation, you’ll only get the phone alert.',
          style: sub,
        ),
      ] else if (p.wrist)
        const Text(
          'Pair your Fitbit Air in Google Health and keep Bluetooth on. Each reminder also asks you on your phone.',
          style: sub,
        )
      else
        Text(
          widget.ios
              ? 'Only “Drink water” notifications. Keep your Shortcuts title filter set to “Water break”.'
              : 'Reminders appear on your phone. No Bluetooth required.',
          style: sub,
        ),
      const SizedBox(height: 15),
      OutlinedButton.icon(
        onPressed: busy ? null : () => perform('test'),
        icon: const Icon(Icons.vibration_rounded),
        label: Text(
          busy
              ? 'Testing…'
              : widget.ios
              ? 'Test in 8 seconds'
              : p.wrist
              ? 'Test wrist tap'
              : 'Test notification',
        ),
      ),
      if (p.wrist && !widget.ios)
        TextButton(
          onPressed: busy ? null : () => perform('phone'),
          child: const Text('Test notification'),
        ),
      const Text(
        'Expand a reminder to log the amount shown or skip it. Tap the card to log a sip or another amount in Siptime. Test reminders also count if you log them.',
        style: sub,
      ),
      if (feedback != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(feedback!, style: label),
        ),
      if (!widget.ios && status.at != null)
        Text(
          'Last reminder · ${dayLabel(status.at!)} · ${TimeOfDay.fromDateTime(status.at!).format(context)}\n${describeDelivery(status.last!)}',
          style: sub,
        ),
      if (!widget.ios && !status.exact) ...[
        const SizedBox(height: 12),
        const Text(
          'For closer timing when Android is idle, allow Alarms & reminders.',
          style: sub,
        ),
        TextButton(
          onPressed: () => perform('exact'),
          child: const Text('Timing settings'),
        ),
      ],
      if (!status.notifications ||
          (!widget.ios && p.wrist && !status.bluetooth))
        TextButton(
          onPressed: () => perform('settings'),
          child: const Text('App permissions'),
        ),
      const Divider(height: 26),
      Text(
        widget.ios
            ? 'Your repeating iPhone alerts follow the schedule even after you reach your goal.'
            : 'When you log your goal, reminders stop for the rest of the day.',
        style: sub,
      ),
      TextButton(
        onPressed: () => showAboutDialog(
          context: context,
          applicationName: 'Siptime',
          applicationVersion: '0.4.0',
          children: [
            Text(
              widget.ios
                  ? 'Independent Flutter app. Wrist delivery uses AirBuzz via Shortcuts.'
                  : 'Independent Flutter app using a vibration preview on the paired Air. Firmware changes may affect delivery. Confirm the strength in Google Health after testing.',
            ),
          ],
        ),
        child: const Text('About Siptime'),
      ),
    ];
  }
}
