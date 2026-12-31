import 'package:flutter/material.dart';

import 'animated_swap.dart';

/// Shows [child], or nothing when it is null, growing and fading in and out
/// rather than pushing what sits below it in a single frame.
///
/// For a row that comes and goes under a form or list: an error line, a
/// progress bar, a probe result. The swap is keyed on presence only, so a
/// child that merely changes (a new error message) updates in place.
class AnimatedReveal extends StatelessWidget {
  final Widget? child;

  const AnimatedReveal({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwap(
      state: child != null,
      child: child ?? const SizedBox.shrink(),
    );
  }
}
