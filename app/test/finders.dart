import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skippy/widgets/app_icon_button.dart';

/// A button by what it says it does: a [Tooltip]'s message, or the label of
/// an [AppIconButton], which on a touch screen carries no tooltip widget.
Finder findAction(String label) => find.byWidgetPredicate(
  (widget) =>
      (widget is Tooltip && widget.message == label) ||
      (widget is AppIconButton && widget.tooltip == label),
  description: 'action "$label"',
);

/// How many notes are selected, wherever the selection shows it: the phone's
/// top bar writes it out, the wide window's pill carries it as its label.
/// Null matches any count.
Finder findSelectionCount([int? count]) => find.byWidgetPredicate((widget) {
  final text = switch (widget) {
    Text(:final data) => data,
    Semantics(:final properties) => properties.label,
    _ => null,
  };
  if (text == null) {
    return false;
  }
  return count == null
      ? RegExp(r'^\d+ selected$').hasMatch(text)
      : text == '$count selected';
}, description: 'selection count ${count ?? 'any'}');
