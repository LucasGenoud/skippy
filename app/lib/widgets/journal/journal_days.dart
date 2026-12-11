part of 'journal_view.dart';

/// A phone's month line: step between months, or open the month to pick a
/// day.
class _MonthBar extends StatelessWidget {
  final DateTime month;
  final bool open;

  /// Hides "Today" while today's month is already the one showing.
  final bool showingToday;
  final VoidCallback onToday;
  final ValueChanged<int> onStep;
  final VoidCallback onToggle;

  const _MonthBar({
    super.key,
    required this.month,
    required this.open,
    required this.showingToday,
    required this.onToday,
    required this.onStep,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: kSpaceSm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              expanded: open,
              label: open
                  ? context.l10n.hideCalendar
                  : context.l10n.showCalendar,
              child: InkWell(
                onTap: onToggle,
                borderRadius: kBorderRadius,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpaceSm,
                    vertical: kSpaceSm,
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: RollingText(
                          value: month,
                          label:
                              '${kMonthNames[month.month - 1]} ${month.year}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: kSpaceXs),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: Motion.base,
                        curve: Motion.emphasized,
                        child: Icon(
                          Icons.expand_more,
                          size: 20,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: showingToday ? 0 : 1,
            duration: Motion.fast,
            curve: Motion.standard,
            child: IconButton(
              tooltip: context.l10n.today,
              onPressed: showingToday ? null : onToday,
              icon: const Icon(Icons.today_outlined),
            ),
          ),
          IconButton(
            tooltip: context.l10n.previousMonth,
            icon: const Icon(Icons.chevron_left),
            onPressed: () => onStep(-1),
          ),
          IconButton(
            tooltip: context.l10n.nextMonth,
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onStep(1),
          ),
        ],
      ),
    );
  }
}

/// A day's title line: "Today  Sunday, 29 Nov", "Friday  27 Nov".
class _DayHeader extends StatelessWidget {
  final DateTime day;
  final DateTime now;
  final int count;
  final Widget? trailing;

  const _DayHeader({
    required this.day,
    required this.now,
    required this.count,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final date = context.select<SettingsStore, String>(
      (s) => s.formatDate(day, withYear: day.year != now.year),
    );
    final weekday = _weekdayNames[day.weekday - 1];
    final offset = daysBetween(now, day);
    final relative = switch (offset) {
      0 => context.l10n.today,
      -1 => context.l10n.yesterday,
      < -1 && > -DateTime.daysPerWeek => weekday,
      _ => null,
    };
    return ReminderGroupHeader(
      title: relative ?? date,
      subtitle: relative == null
          ? weekday
          : relative == weekday
          ? date
          : '$weekday, $date',
      count: trailing == null ? count : null,
      highlighted: offset == 0,
      trailing: trailing,
      // Each entry opens with the gap itself; see [_Entry].
      bottomGap: 0,
    );
  }
}

/// One day's entries, each a card with its time beside it.
class _DaySection extends StatelessWidget {
  final DateTime day;
  final DateTime now;
  final JournalDate by;
  final List<Note> notes;
  final Widget Function(Note note) card;

  /// Shows a way back to the month, for a picked day.
  final VoidCallback? onClose;
  final String? closeLabel;

  const _DaySection({
    super.key,
    required this.day,
    required this.now,
    required this.by,
    required this.notes,
    required this.card,
    this.onClose,
    this.closeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onClose = this.onClose;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DayHeader(
          day: day,
          now: now,
          count: notes.length,
          trailing: onClose == null
              ? null
              : TextButton.icon(
                  onPressed: onClose,
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(closeLabel ?? context.l10n.close),
                ),
        ),
        if (notes.isEmpty)
          Padding(
            padding: const EdgeInsets.all(kSpaceLg),
            child: Text(
              context.l10n.journalNothingThisDay,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        // Notes written or deleted while the day is open grow in and fold
        // away rather than popping.
        AnimatedPresence(
          layout: (children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
          children: [
            for (final note in notes)
              _Entry(
                key: ValueKey(note.id),
                at: journalTime(note, by),
                child: card(note),
              ),
          ],
        ),
      ],
    );
  }
}

/// A card with the time it was written (or edited) in the gutter beside it.
class _Entry extends StatelessWidget {
  final DateTime at;
  final Widget child;

  const _Entry({super.key, required this.at, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final time = context.select<SettingsStore, String>(
      (s) => s.formatClock(at),
    );
    // The gap goes above the card, not below: the card's selection badge
    // hangs past its top corner, and the entry clips while it grows in.
    return Padding(
      padding: const EdgeInsets.only(top: kSpaceSm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: _timeGutter,
            child: Padding(
              padding: const EdgeInsets.only(
                top: _timeTopInset,
                left: kSpaceSm,
              ),
              child: Text(
                time,
                maxLines: 1,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Notes from the same date in earlier years.
class _OnThisDay extends StatelessWidget {
  final List<Note> notes;
  final JournalDate by;
  final DateTime day;
  final DateTime now;

  const _OnThisDay({
    super.key,
    required this.notes,
    required this.by,
    required this.day,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final date = context.select<SettingsStore, String>(
      (s) => s.formatDate(day, withYear: false),
    );
    return AnimatedReveal(
      child: notes.isEmpty
          ? null
          : Column(
              key: ValueKey((day, by)),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReminderGroupHeader(
                  title: context.l10n.onThisDay,
                  subtitle: context.l10n.onThisDayHint(date),
                  count: notes.length,
                ),
                ReminderGroup(
                  children: [
                    for (final note in notes)
                      _LookBackRow(
                        key: ValueKey(note.id),
                        note: note,
                        at: journalTime(note, by),
                        now: now,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// A year-ago note: its year, its title, and how long ago that was. Opens the
/// note, growing out of the row like a card does.
class _LookBackRow extends StatelessWidget {
  final Note note;
  final DateTime at;
  final DateTime now;

  const _LookBackRow({
    super.key,
    required this.note,
    required this.at,
    required this.now,
  });

  String get _title {
    final title = note.title.trim();
    if (title.isNotEmpty) {
      return title;
    }
    final firstLine = note.prose.trim().split('\n').first.trim();
    return firstLine.isEmpty ? L10n.current.untitledNote : firstLine;
  }

  @override
  Widget build(BuildContext context) =>
      OpensNote(note: note, builder: (open) => _row(context, open));

  Widget _row(BuildContext context, VoidCallback onTap) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final years = now.year - at.year;
    return Material(
      color: scheme.surface,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpaceMd,
            vertical: kSpaceMd,
          ),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  '${at.year}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: kSpaceSm),
              Expanded(
                child: Text(
                  _title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: kSpaceSm),
              Text(
                context.l10n.yearsAgo(years),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
