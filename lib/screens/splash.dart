import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Animated intro: the "D" play mark pops in with a glow, the letters slide in, then the tagline.
class AnimatedSplash extends StatefulWidget {
  final VoidCallback onDone;
  const AnimatedSplash({super.key, required this.onDone});

  @override
  State<AnimatedSplash> createState() => _AnimatedSplashState();
}

class _AnimatedSplashState extends State<AnimatedSplash> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  late final Animation<double> _mark = CurvedAnimation(parent: _c, curve: const Interval(0, 0.35, curve: Curves.elasticOut));
  late final Animation<double> _glow = CurvedAnimation(parent: _c, curve: const Interval(0.2, 1, curve: Curves.easeInOut));
  late final Animation<double> _letters = CurvedAnimation(parent: _c, curve: const Interval(0.3, 0.7, curve: Curves.easeOutCubic));
  late final Animation<double> _tagline = CurvedAnimation(parent: _c, curve: const Interval(0.65, 0.9, curve: Curves.easeOut));
  late final Animation<double> _exit = CurvedAnimation(parent: _c, curve: const Interval(0.92, 1, curve: Curves.easeIn));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const word = 'RAMANI';
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final pulse = 0.5 + 0.5 * math.sin(_glow.value * math.pi * 3);
          return Opacity(
            opacity: 1 - _exit.value,
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Transform.scale(
                    scale: 0.2 + 0.8 * _mark.value,
                    child: Transform.rotate(
                      angle: (1 - _mark.value.clamp(0.0, 1.0)) * -0.6,
                      child: Container(
                        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.25 + 0.35 * pulse * _glow.value),
                            blurRadius: 30 + 30 * pulse,
                            spreadRadius: 4 + 8 * pulse,
                          ),
                        ]),
                        child: Image.asset('assets/mark.png', height: 78),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  for (var i = 0; i < word.length; i++)
                    Builder(builder: (_) {
                      final t = ((_letters.value * (word.length + 2)) - i).clamp(0.0, 1.0);
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 24 * (1 - t)),
                          child: Text(word[i],
                              style: const TextStyle(
                                  fontSize: 44, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 2)),
                        ),
                      );
                    }),
                ]),
                const SizedBox(height: 18),
                Opacity(
                  opacity: _tagline.value,
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - _tagline.value)),
                    child: const Text('Vos dramas africains, sans limite',
                        style: TextStyle(color: AppColors.gold, fontSize: 16, letterSpacing: 1)),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}
