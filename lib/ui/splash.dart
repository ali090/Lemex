import 'dart:async';

import 'package:flutter/material.dart';

import '../core/i18n.dart';

/// The Lemex mark: a rounded tile with a drawn "L" and a play triangle.
/// [t] (0..1) controls how much of the "L" has been drawn.
class LemexMark extends StatelessWidget {
  final double size;
  final double t;
  const LemexMark({super.key, this.size = 120, this.t = 1});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return CustomPaint(size: Size.square(size), painter: _MarkPainter(c, t));
  }
}

class _MarkPainter extends CustomPainter {
  final Color color;
  final double t;
  _MarkPainter(this.color, this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final tile = RRect.fromRectAndRadius(
        Offset.zero & s, Radius.circular(w * 0.28));
    final hsl = HSLColor.fromColor(color);
    final light = hsl.withLightness((hsl.lightness + 0.14).clamp(0.0, 1.0)).toColor();
    final dark = hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
    canvas.drawRRect(
      tile,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [light, dark],
        ).createShader(Offset.zero & s),
    );

    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.115
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final l = Path()
      ..moveTo(w * 0.31, w * 0.24)
      ..lineTo(w * 0.31, w * 0.74)
      ..lineTo(w * 0.70, w * 0.74);
    for (final m in l.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t.clamp(0.0, 1.0)), stroke);
    }

    if (t > 0.6) {
      final k = ((t - 0.6) / 0.4).clamp(0.0, 1.0);
      final c = Offset(w * 0.60, w * 0.40);
      final r = w * 0.15 * k;
      final tri = Path()
        ..moveTo(c.dx - r * 0.6, c.dy - r)
        ..lineTo(c.dx + r, c.dy)
        ..lineTo(c.dx - r * 0.6, c.dy + r)
        ..close();
      canvas.drawPath(
          tri,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.fill);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter o) => o.t != t || o.color != color;
}

/// Entry animation: the mark draws itself, glows, then the name types in.
class SplashPage extends StatefulWidget {
  final VoidCallback onDone;
  const SplashPage({super.key, required this.onDone});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _t = Timer(const Duration(milliseconds: 2600), widget.onDone);
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  double _seg(double a, double b, [Curve curve = Curves.easeOut]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const name = 'Lemex';
    return Scaffold(
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final pop = _seg(0.0, 0.35, Curves.easeOutBack);
          final draw = _seg(0.15, 0.6, Curves.easeInOut);
          final glow = _seg(0.3, 0.8);
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 120 + 90 * glow,
                        height: 120 + 90 * glow,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            cs.primary.withAlpha((90 * (1 - glow * 0.4)).round()),
                            Colors.transparent,
                          ]),
                        ),
                      ),
                      Transform.scale(
                        scale: 0.5 + 0.5 * pop,
                        child: Opacity(
                          opacity: pop.clamp(0.0, 1.0),
                          child: LemexMark(size: 120, t: draw),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var i = 0; i < name.length; i++)
                      Builder(builder: (_) {
                        final k = _seg(0.5 + i * 0.06, 0.7 + i * 0.06);
                        return Opacity(
                          opacity: k,
                          child: Transform.translate(
                            offset: Offset(0, 14 * (1 - k)),
                            child: Text(name[i],
                                style: TextStyle(
                                    fontSize: 38,
                                    letterSpacing: 3,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface)),
                          ),
                        );
                      }),
                  ],
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: _seg(0.8, 1.0),
                  child: Text(tr('tagline'),
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: cs.onSurface.withAlpha(150))),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
