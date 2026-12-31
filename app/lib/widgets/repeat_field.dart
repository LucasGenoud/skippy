import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/reminder_repeat.dart';
import '../theme.dart';
import 'animated_reveal.dart';
import 'app_icon_button.dart';

/// What a reminder is on. Ticking a checklist row removes its reminder, so
/// only a note's can count from when it was marked done.
enum ReminderSubject { note, item }

/// The rows of the repeat list. [repeat] is null for the two that are not a
/// repeat by themselves.
enum _RepeatChoice {
  never(null),
  daily(ReminderRepeat.daily),
  weekdays(ReminderRepeat.weekdays),
  weekly(ReminderRepeat.weekly),
  monthly(ReminderRepeat.monthly),
  yearly(ReminderRepeat.yearly),
  custom(null);

  final ReminderRepeat? repeat;
  const _RepeatChoice(this.repeat);
}

/// Where "Custom…" starts: the first interval the list does not name.
const int _firstCustomEvery = 2;

/// Wide enough for "99", so the steppers beside it hold still.
const double _countWidth = 28;
const double _unitWidth = 136;

/// How a reminder repeats: the everyday choices in one list, "Custom…" for an
/// interval, and what the next one counts from.
class RepeatField extends StatefulWidget {
  final ReminderRepeat? value;
  final ValueChanged<ReminderRepeat?> onChanged;
  final ReminderSubject subject;

  const RepeatField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.subject,
  });

  @override
  State<RepeatField> createState() => _RepeatFieldState();
}

class _RepeatFieldState extends State<RepeatField> {
  late _RepeatChoice _choice = _choiceFor(widget.value);

  static _RepeatChoice _choiceFor(ReminderRepeat? repeat) {
    if (repeat == null) {
      return _RepeatChoice.never;
    }
    if (repeat.every > 1) {
      return _RepeatChoice.custom;
    }
    return _RepeatChoice.values.firstWhere(
      (choice) => choice.repeat?.unit == repeat.unit,
    );
  }

  RepeatFrom get _from => widget.value?.from ?? RepeatFrom.date;

  void _pick(_RepeatChoice? choice) {
    if (choice == null) {
      return;
    }
    setState(() => _choice = choice);
    widget.onChanged(switch (choice) {
      _RepeatChoice.never => null,
      _RepeatChoice.weekdays => ReminderRepeat.weekdays,
      _RepeatChoice.custom => _customFrom(widget.value),
      _ => choice.repeat!.copyWith(from: _from),
    });
  }

  ReminderRepeat _customFrom(ReminderRepeat? current) {
    if (current == null || current.unit == RepeatUnit.weekdays) {
      return const ReminderRepeat(RepeatUnit.weekly, every: _firstCustomEvery);
    }
    return current.every > 1
        ? current
        : current.copyWith(every: _firstCustomEvery);
  }

  String _nameOf(_RepeatChoice choice) => switch (choice) {
    _RepeatChoice.never => context.l10n.doesNotRepeat,
    _RepeatChoice.custom => context.l10n.repeatCustom,
    _ => choice.repeat!.label,
  };

  Widget _choices() => DropdownButtonFormField<_RepeatChoice>(
    key: const ValueKey('reminder-repeat'),
    initialValue: _choice,
    isExpanded: true,
    decoration: InputDecoration(labelText: context.l10n.repeat),
    items: [
      for (final choice in _RepeatChoice.values)
        DropdownMenuItem(value: choice, child: Text(_nameOf(choice))),
    ],
    onChanged: _pick,
  );

  Widget _interval(ReminderRepeat repeat) {
    final theme = Theme.of(context);
    void setEvery(int every) => widget.onChanged(repeat.copyWith(every: every));
    return Row(
      key: const ValueKey('repeat-interval'),
      children: [
        Expanded(
          child: Text(
            context.l10n.repeatInterval,
            style: theme.textTheme.bodyMedium,
          ),
        ),
        AppIconButton(
          icon: const Icon(Icons.remove),
          tooltip: context.l10n.intervalDecrease,
          onPressed: repeat.every <= 1
              ? null
              : () => setEvery(repeat.every - 1),
        ),
        SizedBox(
          width: _countWidth,
          child: Text(
            '${repeat.every}',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        AppIconButton(
          icon: const Icon(Icons.add),
          tooltip: context.l10n.intervalIncrease,
          onPressed: repeat.every >= ReminderRepeat.maxEvery
              ? null
              : () => setEvery(repeat.every + 1),
        ),
        const SizedBox(width: kSpaceSm),
        SizedBox(
          width: _unitWidth,
          child: DropdownButtonFormField<RepeatUnit>(
            key: const ValueKey('repeat-unit'),
            initialValue: repeat.unit,
            isExpanded: true,
            items: [
              for (final unit in RepeatUnit.intervals)
                DropdownMenuItem(
                  value: unit,
                  child: Text(context.l10n.repeatUnit(unit.wire, repeat.every)),
                ),
            ],
            onChanged: (unit) => widget.onChanged(repeat.copyWith(unit: unit)),
          ),
        ),
      ],
    );
  }

  Widget _startsFrom(ReminderRepeat repeat) {
    final theme = Theme.of(context);
    return Column(
      key: const ValueKey('repeat-from'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.repeatStartsFrom, style: sectionLabelStyle(theme)),
        const SizedBox(height: kSpaceSm),
        SegmentedButton<RepeatFrom>(
          segments: [
            ButtonSegment(
              value: RepeatFrom.date,
              label: Text(context.l10n.repeatFromDate),
            ),
            ButtonSegment(
              value: RepeatFrom.done,
              label: Text(context.l10n.repeatFromDone),
            ),
          ],
          selected: {repeat.from},
          showSelectedIcon: false,
          onSelectionChanged: (value) =>
              widget.onChanged(repeat.copyWith(from: value.first)),
        ),
        const SizedBox(height: kSpaceXs),
        Text(
          repeat.isAfterDone
              ? context.l10n.repeatFromDoneHint(repeat.span)
              : context.l10n.repeatFromDateHint,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  /// A row that opens and closes takes the gap above it along.
  Widget _spaced(Widget row) => Padding(
    padding: const EdgeInsets.only(top: kSpaceMd),
    child: row,
  );

  @override
  Widget build(BuildContext context) {
    final repeat = widget.value;
    final hasInterval = repeat != null && repeat.unit != RepeatUnit.weekdays;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choices(),
        AnimatedReveal(
          child: hasInterval && _choice == _RepeatChoice.custom
              ? _spaced(_interval(repeat))
              : null,
        ),
        AnimatedReveal(
          child: hasInterval && widget.subject == ReminderSubject.note
              ? _spaced(_startsFrom(repeat))
              : null,
        ),
      ],
    );
  }
}
