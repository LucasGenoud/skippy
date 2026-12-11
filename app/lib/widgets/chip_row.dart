import 'package:flutter/material.dart';

import 'animated_presence.dart';

/// Keyed chips that wrap, and fold in and out as they come and go. Spacing
/// lives on each chip rather than on the Wrap, so a chip collapsing out takes
/// its gap with it.
class ChipRow extends StatelessWidget {
  final List<Widget> chips;
  final EdgeInsetsGeometry padding;

  const ChipRow({super.key, required this.chips, required this.padding});

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: AnimatedPresence(
      axis: Axis.horizontal,
      layout: (children) => Wrap(runSpacing: 8, children: children),
      children: [
        for (final chip in chips)
          Padding(
            key: chip.key,
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: chip,
          ),
      ],
    ),
  );
}
