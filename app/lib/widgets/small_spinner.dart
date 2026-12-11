import 'package:flutter/material.dart';

/// The spinner that stands in for an icon or a label while its action runs.
class SmallSpinner extends StatelessWidget {
  final double size;

  const SmallSpinner({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: const CircularProgressIndicator(strokeWidth: 2),
  );
}
