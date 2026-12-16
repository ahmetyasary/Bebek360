import 'package:flutter/material.dart';

import '../theme/baby_palette.dart';

/// Kartlar 40 ms arayla aşağıdan süzülerek gelir (AppMotion.stagger).
class StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  const StaggerIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    final total = AppMotion.medium + AppMotion.stagger * index;
    final start = (AppMotion.stagger * index).inMilliseconds /
        total.inMilliseconds.clamp(1, 1 << 30);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: AppMotion.curve),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child:
            Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}
