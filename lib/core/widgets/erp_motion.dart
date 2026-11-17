import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/app_theme.dart';

/// Motion is presentation only. The accessibility setting takes precedence.
abstract final class ErpMotion {
  static const hover = Duration(milliseconds: 160);
  static const press = Duration(milliseconds: 120);
  static const entrance = Duration(milliseconds: 280);
  static const status = Duration(milliseconds: 220);
  static const sidebar = Duration(milliseconds: 180);
  static const navigation = Duration(milliseconds: 280);
  static const dialog = Duration(milliseconds: 220);
  static const dealReview = Duration(milliseconds: 700);
  static const truck = Duration(milliseconds: 750);

  static Duration duration(BuildContext context, Duration normal) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : normal;

  static AnimationStyle dialogStyle(
    BuildContext context, {
    Duration? transitionDuration,
  }) => AnimationStyle(
    duration: duration(context, transitionDuration ?? dialog),
    reverseDuration: duration(context, transitionDuration ?? hover),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeIn,
  );
}

/// Runs once for a mounted card, including when async data later rebuilds it.
class ErpEntrance extends StatefulWidget {
  const ErpEntrance({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  State<ErpEntrance> createState() => _ErpEntranceState();
}

class _ErpEntranceState extends State<ErpEntrance> {
  bool _visible = false;
  bool _started = false;
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _visible = true;
      return;
    }
    _delay = Timer(Duration(milliseconds: widget.index * 50), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: ErpMotion.entrance,
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : const Offset(0, 0.06),
        duration: ErpMotion.entrance,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

class ErpHoverCard extends StatefulWidget {
  const ErpHoverCard({super.key, required this.child});
  final Widget child;

  @override
  State<ErpHoverCard> createState() => _ErpHoverCardState();
}

/// Adds a brief tactile response without owning the button's action or loading state.
class ErpPressable extends StatefulWidget {
  const ErpPressable({super.key, required this.child});
  final Widget child;

  @override
  State<ErpPressable> createState() => _ErpPressableState();
}

class _ErpPressableState extends State<ErpPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => _pressed = true),
    onPointerUp: (_) => setState(() => _pressed = false),
    onPointerCancel: (_) => setState(() => _pressed = false),
    child: AnimatedScale(
      scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? .98 : 1,
      duration: ErpMotion.duration(context, ErpMotion.press),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

class _ErpHoverCardState extends State<ErpHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedSlide(
        offset: _hovered && !reduced ? const Offset(0, -0.012) : Offset.zero,
        duration: ErpMotion.duration(context, ErpMotion.hover),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: ErpMotion.duration(context, ErpMotion.hover),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ErpRadii.card),
            border: Border.all(
              color: _hovered
                  ? ErpColors.amber.withValues(alpha: .55)
                  : Colors.transparent,
            ),
            boxShadow: _hovered && !reduced
                ? const [
                    BoxShadow(
                      color: Color(0x14111827),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Keeps the original display format (currency prefix, commas, decimals, sign).
class ErpAnimatedValue extends StatelessWidget {
  const ErpAnimatedValue(this.value, {super.key, this.style});
  final String? value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final display = value ?? '—';
    final match = RegExp(r'^(.*?)(\d[\d,]*)(?:\.(\d+))?(.*?)$')
        .firstMatch(display);
    if (match == null || MediaQuery.disableAnimationsOf(context)) {
      return Text(display, style: style);
    }
    final whole = match.group(2)!.replaceAll(',', '');
    final fraction = match.group(3) ?? '';
    final units = int.tryParse('$whole$fraction');
    if (units == null) return Text(display, style: style);
    final prefix = match.group(1)!;
    final suffix = match.group(4)!;
    final scale = fraction.length;
    String format(int current) {
      final digits = current.toString().padLeft(scale + 1, '0');
      final wholeDigits = scale == 0
          ? digits
          : digits.substring(0, digits.length - scale);
      final grouped = wholeDigits.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => ',',
      );
      return '$prefix$grouped${scale == 0 ? '' : '.${digits.substring(digits.length - scale)}'}$suffix';
    }

    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: units),
      duration: ErpMotion.status,
      curve: Curves.easeOutCubic,
      builder: (context, current, _) => Text(format(current), style: style),
    );
  }
}

class ErpAnimatedStatusBadge extends StatelessWidget {
  const ErpAnimatedStatusBadge({
    super.key,
    required this.status,
    required this.child,
  });
  final Object status;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: ErpMotion.duration(context, ErpMotion.status),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: .96, end: 1.0).animate(animation),
        child: child,
      ),
    ),
    child: KeyedSubtree(key: ValueKey(status), child: child),
  );
}

class ErpSuccessIndicator extends StatelessWidget {
  const ErpSuccessIndicator({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TweenAnimationBuilder<double>(
        tween: Tween(
          begin: MediaQuery.disableAnimationsOf(context) ? 1 : .7,
          end: 1,
        ),
        duration: ErpMotion.duration(context, ErpMotion.status),
        builder: (_, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: const Icon(
          LucideIcons.circleCheck,
          color: Colors.white,
          size: 18,
        ),
      ),
      const SizedBox(width: 8),
      Flexible(child: Text(message)),
    ],
  );
}

class ErpExpandableSection extends StatelessWidget {
  const ErpExpandableSection({
    super.key,
    required this.expanded,
    required this.child,
  });
  final bool expanded;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: ErpMotion.duration(context, ErpMotion.status),
    curve: Curves.easeInOut,
    alignment: Alignment.topCenter,
    child: expanded ? child : const SizedBox(width: double.infinity),
  );
}

/// Visualizes an already confirmed operational transition; never changes state.
class ErpDispatchTruck extends StatelessWidget {
  const ErpDispatchTruck({super.key, required this.completed});
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: 48,
      height: 22,
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: reduced ? Duration.zero : ErpMotion.truck,
            curve: Curves.easeInOutCubic,
            left: completed ? 17 : 0,
            top: 2,
            child: const Stack(
              children: [
                Icon(LucideIcons.truck, size: 22, color: ErpColors.charcoal),
                Positioned(
                  left: 2,
                  top: 3,
                  child: Icon(
                    LucideIcons.mountain,
                    size: 10,
                    color: ErpColors.amber,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: AnimatedOpacity(
              opacity: completed ? 1 : 0,
              duration: reduced ? Duration.zero : ErpMotion.status,
              child: const Icon(
                LucideIcons.check,
                size: 12,
                color: ErpColors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
