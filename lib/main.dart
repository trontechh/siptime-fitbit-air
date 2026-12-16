import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:siptime_air/siptime_air.dart';
import 'delivery.dart';
import 'schedule_editor.dart';
import 'summary.dart';
import 'log.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SiptimeAir.registerLicenses();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Manrope',
    ], await rootBundle.loadString('assets/Manrope-OFL.txt'));
  });
  runApp(const Siptime());
}

class Siptime extends StatelessWidget {
  const Siptime({super.key, this.air = const SiptimeAir(), this.ios});
  final SiptimeAir air;
  final bool? ios;
  @override
  Widget build(BuildContext context) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: aqua,
          brightness: Brightness.dark,
        ).copyWith(
          primary: aqua,
          onPrimary: ink,
          surface: const Color(0xff0a2638),
          onSurface: Colors.white,
        );
    return MaterialApp(
      title: 'Siptime',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: ocean,
        fontFamily: 'Manrope',
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Color(0xffc8f4ff),
          contentTextStyle: TextStyle(
            color: ocean,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      home: Home(air, ios ?? defaultTargetPlatform == TargetPlatform.iOS),
    );
  }
}

class Home extends StatefulWidget {
  const Home(this.air, this.ios, {super.key});
  final SiptimeAir air;
  final bool ios;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  WaterPlan plan = WaterPlan.automatic();
  DrinkLog log = const DrinkLog();
  String? storedLog;
  int _refreshId = 0;
  AirStatus? device;
  bool busy = false, loading = true;
  String? error;
  late final Timer clock;
  bool get ios => widget.ios;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.air.onLogChanged(() {
      if (mounted && !loading && !busy) refresh();
    });
    refresh(load: true);
    clock = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!busy &&
          mounted &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    clock.cancel();
    widget.air.onLogChanged(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy && !loading) {
      refresh(repair: true);
    }
  }

  Future<void> refresh({bool load = false, bool repair = false}) async {
    final request = ++_refreshId;
    try {
      final state = await widget.air.status(repair: repair || load);
      if (!mounted || request != _refreshId) return;
      final latest = DrinkLog.decode(state.log);
      setState(() {
        if (load) {
          plan =
              state.saved ??
              WaterPlan.automatic(wrist: !ios || state.iosMajor >= 27);
        }
        log = latest;
        storedLog = state.log;
        device = state;
        loading = false;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Could not load your plan. Please try again.';
          loading = false;
        });
      }
    }
  }

  void say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> commit(WaterPlan next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.air.save(next);
      if (mounted) setState(() => plan = next);
      if (ios && next.enabled && next.wrist) {
        say('Wrist taps require the AirBuzz shortcut. See Delivery.');
      }
    } on PlatformException catch (e) {
      say(e.message ?? describeDelivery(e.code));
    } catch (_) {
      say('Could not update your schedule. Please try again.');
    } finally {
      if (mounted) {
        await refresh();
        if (mounted) setState(() => busy = false);
      }
    }
  }

  Future<void> write(DrinkLog next) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      ++_refreshId;
      final json = next.encode();
      await widget.air.saveLog(json, previous: storedLog);
      if (mounted) {
        setState(() {
          storedLog = json;
          log = next;
        });
      }
      HapticFeedback.lightImpact();
    } on PlatformException catch (e) {
      await refresh();
      say(e.message ?? 'Check your latest drink history.');
    } catch (_) {
      say('Could not save your drink. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void add(int ml, {int sips = 0, int glasses = 0}) => write(
    log.add(Drink(DateTime.now(), ml, plan.goal, sips: sips, glasses: glasses)),
  );

  Future<void> moreDrinks() async {
    final suggestion = plan.goal - log.amount(DateTime.now());
    final drink = await panel<Drink>(context, Portions(plan, suggestion));
    if (mounted && drink != null) await write(log.add(drink));
  }

  Future<void> edit({bool delivery = false}) async {
    final next = await panel<WaterPlan>(
      context,
      PlanEditor(plan, widget.air, device!, ios, delivery),
    );
    if (next != null && mounted) await commit(next);
  }

  Future<void> history(DateTime date) async {
    final snapshot = storedLog;
    final deletion = await panel<int>(context, DrinkHistory(date, log));
    if (deletion == null || !mounted) return;
    if (snapshot != storedLog) {
      say('Drink history has changed. Please reopen it.');
      return;
    }
    await write(log.remove(date, deletion));
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final status = device;
    if (status == null) {
      return Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => refresh(load: true),
            child: Text(error ?? 'Retry'),
          ),
        ),
      );
    }
    final now = DateTime.now();
    final amount = log.amount(now);
    final complete = amount >= plan.goal;
    final upcoming = plan.nextAfter(now, skipToday: complete && !ios);
    final n = plan.minutes.length;
    final showIssue =
        plan.enabled &&
        ((ios && plan.requests != status.pending) ||
            !status.notifications ||
            (!ios && plan.wrist && !status.bluetooth));
    final remaining = math.max(0, plan.goal - amount);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final safe = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: ocean,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: AbsorbPointer(
          absorbing: busy,
          child: LayoutBuilder(
            builder: (context, box) {
              final width = math.min(540.0, box.maxWidth);
              final headHeight = math
                  .max(
                    safe.top + 245,
                    math.min(width * 1.05, box.maxHeight - safe.bottom - 437),
                  )
                  .toDouble();
              return Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: SingleChildScrollView(
                          child: Column(
                            children: [
                              SizedBox(
                                height: headHeight,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      height: headHeight + 36,
                                      child: Image.asset(
                                        'assets/dawn.png',
                                        fit: BoxFit.fill,
                                        frameBuilder: (_, image, frame, _) =>
                                            frame == null
                                            ? const DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                                      Color(0xff194886),
                                                      Color(0xff7fbbef),
                                                      Color(0xffc1e7ff),
                                                    ],
                                                  ),
                                                ),
                                              )
                                            : image,
                                      ),
                                    ),
                                    Sky(
                                      today: now,
                                      height: headHeight,
                                      amount: amount,
                                      goal: plan.goal,
                                      onPlan: edit,
                                      history: () => history(now),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: double.infinity,
                                constraints: BoxConstraints(
                                  minHeight: math.max(
                                    0,
                                    box.maxHeight - headHeight,
                                  ),
                                ),
                                padding: EdgeInsets.fromLTRB(
                                  15,
                                  15,
                                  15,
                                  safe.bottom + 98,
                                ),
                                decoration: const BoxDecoration(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(34),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xff05344a),
                                      Color(0xff041c2c),
                                      ocean,
                                    ],
                                    stops: [0, .54, 1],
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Glass(
                                      radius: 24,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 13,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: InkWell(
                                              onTap: () => edit(delivery: true),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 42,
                                                    height: 42,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: aqua.withValues(
                                                        alpha: .12,
                                                      ),
                                                    ),
                                                    child: Icon(
                                                      plan.wrist
                                                          ? Icons
                                                                .vibration_rounded
                                                          : Icons
                                                                .notifications_none_rounded,
                                                      color: aqua,
                                                      size: 23,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 11),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        const Text(
                                                          'Reminders',
                                                          style: TextStyle(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 16,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 3,
                                                        ),
                                                        Text(
                                                          '${plan.wrist ? "Fitbit Air" : "Phone"}  ·  ${plan.enabled ? "On" : "Off"}',
                                                          style: sub,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (busy)
                                            const SizedBox.square(
                                              dimension: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            ),
                                          const SizedBox(width: 6),
                                          Semantics(
                                            label: 'Reminders',
                                            child: Switch.adaptive(
                                              key: const Key('master'),
                                              value: plan.enabled,
                                              activeTrackColor: aqua,
                                              activeThumbColor: Colors.white,
                                              inactiveThumbColor: Colors.white,
                                              inactiveTrackColor: const Color(
                                                0xff416177,
                                              ),
                                              trackOutlineColor:
                                                  const WidgetStatePropertyAll(
                                                    Colors.transparent,
                                                  ),
                                              onChanged: (v) => commit(
                                                plan.copyWith(enabled: v),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (showIssue || error != null)
                                      TextButton(
                                        onPressed: () => edit(delivery: true),
                                        child: Text(
                                          error ?? 'Check delivery settings',
                                        ),
                                      ),
                                    const SizedBox(height: 12),
                                    Week(now, log, plan.goal, history),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _Stat(
                                            'Daily goal',
                                            edit,
                                            SizedBox(
                                              height: 74,
                                              child: TweenAnimationBuilder<double>(
                                                tween: Tween(
                                                  end: (amount / plan.goal)
                                                      .clamp(0, 1)
                                                      .toDouble(),
                                                ),
                                                duration: const Duration(
                                                  milliseconds: 550,
                                                ),
                                                builder: (_, v, _) =>
                                                    CustomPaint(
                                                      painter: Gauge(v),
                                                      child: Align(
                                                        alignment:
                                                            const Alignment(
                                                              0,
                                                              .46,
                                                            ),
                                                        child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            mlText(plan.goal),
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 22,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                  letterSpacing:
                                                                      -.8,
                                                                ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                              ),
                                            ),
                                            complete
                                                ? 'Goal reached'
                                                : '${mlText(remaining)} mL left',
                                            lime,
                                            scale,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: _Stat(
                                            !plan.enabled
                                                ? 'Daily plan'
                                                : plan.wrist
                                                ? 'Next tap'
                                                : 'Next alert',
                                            edit,
                                            Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                const _Signal(),
                                                const SizedBox(height: 4),
                                                FittedBox(
                                                  fit: BoxFit.scaleDown,
                                                  child: Text(
                                                    plan.enabled &&
                                                            upcoming != null
                                                        ? TimeOfDay.fromDateTime(
                                                            upcoming,
                                                          ).format(context)
                                                        : '$n ${plan.wrist ? (n == 1 ? "tap" : "taps") : (n == 1 ? "alert" : "alerts")}',
                                                    style: const TextStyle(
                                                      fontSize: 21,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      letterSpacing: -.5,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            plan.enabled && upcoming != null
                                                ? '${dayName(now, upcoming)} · ${plan.auto ? "Auto" : "Manual"}'
                                                : n > 0
                                                ? 'From ${timeText(context, plan.minutes.first)}'
                                                : 'Edit plan',
                                            aqua,
                                            scale,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        19,
                        20,
                        19,
                        math.max(12, safe.bottom),
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x0002121e), Color(0xeb02121e), ocean],
                          stops: [0, .5, 1],
                        ),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 470),
                          child: Row(
                            children: [
                              _QuickDrink(
                                'Sip',
                                plan.sip,
                                Icons.water_drop_outlined,
                                () => add(plan.sip, sips: 1),
                              ),
                              const SizedBox(width: 10),
                              _QuickDrink(
                                'Glass',
                                plan.glass,
                                Icons.local_drink_outlined,
                                () => add(plan.glass, glasses: 1),
                                primary: true,
                              ),
                              const SizedBox(width: 10),
                              BubbleButton(
                                Icons.more_horiz_rounded,
                                'More amounts',
                                moreDrinks,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _QuickDrink extends StatelessWidget {
  const _QuickDrink(
    this.title,
    this.ml,
    this.icon,
    this.action, {
    this.primary = false,
  });
  final String title;
  final int ml;
  final IconData icon;
  final VoidCallback action;
  final bool primary;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      label: 'Log one ${title.toLowerCase()}, $ml mL',
      button: true,
      excludeSemantics: true,
      onTap: action,
      child: Glass(
        radius: 32,
        bright: primary,
        blur: 14,
        tint: primary ? const Color(0xff94edff) : null,
        onTap: action,
        child: SizedBox(
          height: 60,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 26, color: primary ? ink : aqua),
                    const SizedBox(width: 9),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: primary ? ocean : Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            height: 1.22,
                          ),
                        ),
                        Text(
                          '＋ $ml mL',
                          style: TextStyle(
                            color: primary ? ink : aqua,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(
    this.title,
    this.action,
    this.center,
    this.caption,
    this.color,
    this.scale,
  );
  final String title, caption;
  final VoidCallback action;
  final Widget center;
  final Color color;
  final double scale;
  @override
  Widget build(BuildContext context) => Glass(
    radius: 26,
    onTap: action,
    padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
    child: SizedBox(
      height: 135 + 20 * (scale - 1).clamp(0, 2),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(title, style: label.copyWith(color: fog)),
                ),
              ),
              const Icon(Icons.north_east_rounded, size: 15, color: fog),
            ],
          ),
          Expanded(child: Center(child: center)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(caption, style: label.copyWith(color: color)),
          ),
        ],
      ),
    ),
  );
}

class _Signal extends StatelessWidget {
  const _Signal();
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 39,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final h in <double>[6, 13, 24, 13, 7, 22, 38, 24, 10, 16, 9, 5])
            Container(
              height: h,
              width: 4,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: aqua,
                boxShadow: const [
                  BoxShadow(blurRadius: 10, color: Color(0x885af8ff)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
