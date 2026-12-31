import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../models/saved_location.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'animated_swap.dart';
import 'form_dialog.dart';
import 'repeat_field.dart';

/// The result of editing a reminder. A null result means the picker was
/// dismissed; [at] being null means the existing reminder should be removed.
class ReminderSelection {
  final DateTime? at;
  final ReminderRepeat? repeat;
  final String? locationId;
  final LocationReminderTrigger? locationTrigger;

  /// Whether a location reminder fires on every crossing instead of retiring
  /// after the first. Meaningless for a time reminder, which says the same
  /// thing through [repeat].
  final bool locationRepeats;

  const ReminderSelection.set(this.at, {this.repeat})
    : assert(at != null),
      locationId = null,
      locationTrigger = null,
      locationRepeats = false;
  const ReminderSelection.location(
    this.locationId,
    this.locationTrigger, {
    this.locationRepeats = false,
  }) : assert(locationId != null),
       assert(locationTrigger != null),
       at = null,
       repeat = null;
  const ReminderSelection.clear()
    : at = null,
      repeat = null,
      locationId = null,
      locationTrigger = null,
      locationRepeats = false;
}

class ReminderPreset {
  final String id;
  final String label;
  final DateTime at;

  const ReminderPreset({
    required this.id,
    required this.label,
    required this.at,
  });
}

/// Builds the quick actions independently from the UI so their date
/// arithmetic remains easy to test.
List<ReminderPreset> reminderPresets(DateTime now) {
  final daysUntilNextMonday = DateTime.monday - now.weekday;
  final nextMondayOffset = daysUntilNextMonday <= 0
      ? daysUntilNextMonday + 7
      : daysUntilNextMonday;
  final nextMonday = DateTime(
    now.year,
    now.month,
    now.day + nextMondayOffset,
    9,
  );
  final inSevenDays = DateTime(
    now.year,
    now.month,
    now.day + 7,
    now.hour,
    now.minute,
  );

  return [
    ReminderPreset(
      id: 'tomorrow-morning',
      label: L10n.current.presetTomorrowMorning,
      at: DateTime(now.year, now.month, now.day + 1, 9),
    ),
    ReminderPreset(
      id: 'tomorrow-noon',
      label: L10n.current.presetTomorrowNoon,
      at: DateTime(now.year, now.month, now.day + 1, 12),
    ),
    ReminderPreset(
      id: 'tomorrow-evening',
      label: L10n.current.presetTomorrowEvening,
      at: DateTime(now.year, now.month, now.day + 1, 18),
    ),
    ReminderPreset(
      id: 'next-week',
      label: L10n.current.presetNextWeek,
      at: nextMonday,
    ),
    ReminderPreset(
      id: 'in-seven-days',
      label: L10n.current.presetInSevenDays,
      at: inSevenDays,
    ),
  ];
}

/// A single entry point for reminder editing.
///
/// One surface, everywhere: everything a reminder can be — the quick
/// presets, a custom date and time, how it repeats, a saved place, and
/// removing it — lives on the one sheet, and the only difference between a
/// phone and a desktop is the box it arrives in (a bottom sheet against a
/// dialog) and the control the custom date is picked with (a wheel against a
/// calendar). Callers should await this method before allowing another picker
/// to open, which prevents rapid duplicate taps from stacking routes.
class ReminderPicker {
  const ReminderPicker._();

  static Future<ReminderSelection?> show(
    BuildContext context, {
    required DateTime? current,
    ReminderRepeat? currentRepeat,
    LocationReminder? currentLocation,
    List<SavedLocation> savedLocations = const [],

    /// Whether *this* device is the one that watches for saved places. It no
    /// longer decides whether a place can be chosen — the reminder lives in
    /// the account's settings and the phone arms it on its next sync, so a
    /// desktop sets one perfectly well — only whether the sheet has to say
    /// where the reminder will actually arrive.
    bool locationMonitored = false,
    required bool use24hTime,
    int firstWeekday = DateTime.monday,
    ReminderSubject subject = ReminderSubject.note,
    DateTime Function()? clock,
  }) {
    final now = (clock ?? DateTime.now)();
    final narrow = isNarrowScreen(context);
    Widget sheet(BuildContext context) => _ReminderSheet(
      current: current,
      currentRepeat: currentRepeat,
      currentLocation: currentLocation,
      savedLocations: savedLocations,
      locationMonitored: locationMonitored,
      subject: subject,
      now: now,
      use24hTime: use24hTime,
      firstWeekday: firstWeekday,
      inDialog: !narrow,
    );
    // The same shell every other picker arrives in, rather than a second one
    // that happened to pick a different paper and a different width.
    return showAdaptiveSelectionSurface<ReminderSelection>(
      context,
      isScrollControlled: true,
      maxWidth: 460,
      builder: sheet,
    );
  }
}

/// Which half of the sheet is showing. A reminder is one or the other: a note
/// reminded at a place is not also reminded at a time.
enum _ReminderKind { time, place }

class _ReminderSheet extends StatefulWidget {
  final DateTime? current;
  final ReminderRepeat? currentRepeat;
  final LocationReminder? currentLocation;
  final List<SavedLocation> savedLocations;
  final bool locationMonitored;
  final ReminderSubject subject;
  final DateTime now;
  final bool use24hTime;
  final int firstWeekday;

  /// Whether this is the wide layout's dialog rather than the phone's bottom
  /// sheet: no drag handle above it to pad around, and room for a calendar.
  final bool inDialog;

  const _ReminderSheet({
    required this.current,
    required this.currentRepeat,
    required this.currentLocation,
    required this.savedLocations,
    required this.locationMonitored,
    required this.subject,
    required this.now,
    required this.use24hTime,
    required this.firstWeekday,
    required this.inDialog,
  });

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  late _ReminderKind _kind;
  late DateTime _customValue;
  late ReminderRepeat? _repeat;
  bool _showCustom = false;

  String? _locationId;
  late LocationReminderTrigger _trigger;
  late bool _locationRepeats;

  @override
  void initState() {
    super.initState();
    final candidate = widget.current;
    _customValue = candidate != null && candidate.isAfter(widget.now)
        ? candidate
        : widget.now;
    _repeat = widget.currentRepeat;
    final currentId = widget.currentLocation?.locationId;
    _locationId = widget.savedLocations.any((l) => l.id == currentId)
        ? currentId
        : widget.savedLocations.firstOrNull?.id;
    _trigger =
        widget.currentLocation?.trigger ?? LocationReminderTrigger.arrive;
    _locationRepeats = widget.currentLocation?.repeats ?? false;
    // Opens on whichever kind the note already has, so editing a reminder
    // starts on the thing being edited.
    _kind = widget.currentLocation != null && _offersPlace
        ? _ReminderKind.place
        : _ReminderKind.time;
  }

  /// A place can be chosen when the caller knows of any: the quick-add
  /// composer has no note to hang one on and passes none.
  bool get _offersPlace => widget.savedLocations.isNotEmpty;

  bool get _hasExisting =>
      widget.current != null || widget.currentLocation != null;

  String _whenLabel(DateTime value) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(value);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(value),
      alwaysUse24HourFormat: widget.use24hTime,
    );
    return '$date, $time';
  }

  String _timeLabel(DateTime value) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(value),
        alwaysUse24HourFormat: widget.use24hTime,
      );

  /// What the note is reminded of right now, for the line under the title.
  String? get _currentLabel {
    final location = widget.currentLocation;
    if (location != null) {
      final name = widget.savedLocations
          .where((l) => l.id == location.locationId)
          .map((l) => l.name)
          .firstOrNull;
      // Describes the note rather than speaking for the reader.
      final kind = '${location.trigger.wire}${location.repeats ? 'Every' : ''}';
      return name == null
          ? L10n.current.currentlyPlace(kind)
          : L10n.current.currentlyPlaceAt(kind, name);
    }
    final at = widget.current;
    return at == null ? null : L10n.current.currentlyAt(_whenLabel(at));
  }

  /// A weekday reminder starts on a weekday, whichever day was picked.
  DateTime _startOf(DateTime value) => _repeat?.firstFrom(value) ?? value;

  void _selectTime(DateTime value) {
    Navigator.of(
      context,
    ).pop(ReminderSelection.set(_startOf(value), repeat: _repeat));
  }

  /// Moves a reminder counted from completion to its next turn.
  void _markDone(DateTime current, ReminderRepeat repeat) {
    Navigator.of(context).pop(
      ReminderSelection.set(
        repeat.nextAfterDone(current, widget.now),
        repeat: repeat,
      ),
    );
  }

  /// Whether only the cadence changed, which can be saved on the time the
  /// reminder already has.
  bool get _keepsTime =>
      widget.current != null &&
      widget.current!.isAfter(widget.now) &&
      _repeat != widget.currentRepeat;

  void _selectPlace() {
    final id = _locationId;
    if (id == null) return;
    Navigator.of(context).pop(
      ReminderSelection.location(
        id,
        _trigger,
        locationRepeats: _locationRepeats,
      ),
    );
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_customValue),
      helpText: context.l10n.remindMeAt,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(alwaysUse24HourFormat: widget.use24hTime),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customValue = DateTime(
        _customValue.year,
        _customValue.month,
        _customValue.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Widget _kindSwitch() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: SegmentedButton<_ReminderKind>(
      key: const ValueKey('reminder-kind'),
      segments: [
        ButtonSegment(
          value: _ReminderKind.time,
          icon: Icon(Icons.schedule_outlined),
          label: Text(context.l10n.atATime),
        ),
        ButtonSegment(
          value: _ReminderKind.place,
          icon: Icon(Icons.location_on_outlined),
          label: Text(context.l10n.atAPlace),
        ),
      ],
      selected: {_kind},
      showSelectedIcon: false,
      onSelectionChanged: (value) => setState(() => _kind = value.first),
    ),
  );

  /// The date and time in full. A phone spins a wheel; a wide layout has the
  /// room for a calendar, which is also what a desktop user expects to click
  /// a date in — and it keeps the whole reminder on one surface instead of
  /// sending them through a stack of modal date and time dialogs.
  Widget _customPicker(ThemeData theme, ColorScheme scheme) {
    if (!widget.inDialog) {
      return SizedBox(
        height: 216,
        child: CupertinoTheme(
          data: CupertinoTheme.of(context).copyWith(
            primaryColor: scheme.primary,
            brightness: theme.brightness,
          ),
          child: CupertinoDatePicker(
            key: const ValueKey('custom-reminder-picker'),
            mode: CupertinoDatePickerMode.dateAndTime,
            initialDateTime: _customValue,
            minimumDate: widget.now,
            maximumDate: widget.now.add(const Duration(days: 365 * 5)),
            use24hFormat: widget.use24hTime,
            onDateTimeChanged: (value) => _customValue = value,
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Above the calendar, not below it: the calendar is tall enough to
        // push whatever follows it out of a short window, and the time is
        // half of what is being chosen here.
        OutlinedButton.icon(
          key: const ValueKey('custom-reminder-time'),
          onPressed: _pickCustomTime,
          icon: const Icon(Icons.schedule_outlined),
          label: Text(context.l10n.atTime(_timeLabel(_customValue))),
        ),
        const SizedBox(height: kSpaceXs),
        Localizations.override(
          context: context,
          locale: _calendarLocale(context),
          child: CalendarDatePicker(
            key: const ValueKey('custom-reminder-calendar'),
            initialDate: _customValue,
            firstDate: DateTime(
              widget.now.year,
              widget.now.month,
              widget.now.day,
            ),
            lastDate: widget.now.add(const Duration(days: 365 * 5)),
            onDateChanged: (date) => setState(() {
              _customValue = DateTime(
                date.year,
                date.month,
                date.day,
                _customValue.hour,
                _customValue.minute,
              );
            }),
          ),
        ),
      ],
    );
  }

  /// The interface's language as spoken where weeks open on the chosen day:
  /// Material's calendar takes that day from the country alone.
  Locale _calendarLocale(BuildContext context) {
    final sunday = widget.firstWeekday == DateTime.sunday;
    return switch (Localizations.localeOf(context).languageCode) {
      'fr' => Locale('fr', sunday ? 'CA' : null),
      _ => Locale('en', sunday ? 'US' : 'GB'),
    };
  }

  Widget _customContent(ThemeData theme, ColorScheme scheme) {
    return Column(
      key: const ValueKey('custom-reminder-content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const ValueKey('custom-reminder-toggle'),
          onPressed: () => setState(() => _showCustom = false),
          icon: const Icon(Icons.arrow_back),
          label: Text(context.l10n.quickReminderOptions),
        ),
        const SizedBox(height: kSpaceSm),
        _customPicker(theme, scheme),
      ],
    );
  }

  Widget _presetTile(
    ReminderPreset preset,
    ThemeData theme,
    ColorScheme scheme,
  ) => OutlinedButton(
    key: ValueKey('reminder-preset-${preset.id}'),
    style: OutlinedButton.styleFrom(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    onPressed: () => _selectTime(preset.at),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(preset.label),
        const SizedBox(height: kSpaceLineGap),
        Text(
          _whenLabel(_startOf(preset.at)),
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );

  /// One preset per line under a thumb, two to a line in a dialog: a wide
  /// layout has the width for it, and it keeps the whole surface inside a
  /// short desktop window instead of making the reader scroll for the custom
  /// option below.
  Widget _presets(
    ThemeData theme,
    ColorScheme scheme,
    List<ReminderPreset> presets,
  ) {
    if (!widget.inDialog) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final preset in presets)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _presetTile(preset, theme, scheme),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in presets)
              SizedBox(width: width, child: _presetTile(preset, theme, scheme)),
          ],
        );
      },
    );
  }

  Widget _quickContent(
    ThemeData theme,
    ColorScheme scheme,
    List<ReminderPreset> presets,
  ) {
    return Column(
      key: const ValueKey('quick-reminder-content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.quickAdd, style: theme.textTheme.titleSmall),
        const SizedBox(height: kSpaceMd),
        _presets(theme, scheme, presets),
        const SizedBox(height: kSpaceMd),
        OutlinedButton.icon(
          key: const ValueKey('custom-reminder-toggle'),
          onPressed: () => setState(() => _showCustom = true),
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(context.l10n.customDateTime),
        ),
      ],
    );
  }

  Widget _timePane(ThemeData theme, ColorScheme scheme) => Column(
    key: const ValueKey('time-reminder-pane'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RepeatField(
        value: _repeat,
        subject: widget.subject,
        onChanged: (value) => setState(() => _repeat = value),
      ),
      const SizedBox(height: kSpaceLg),
      AnimatedSwap(
        state: _showCustom,
        child: _showCustom
            ? _customContent(theme, scheme)
            : _quickContent(theme, scheme, reminderPresets(widget.now)),
      ),
    ],
  );

  Widget _placePane(ThemeData theme, ColorScheme scheme) => Column(
    key: const ValueKey('place-reminder-pane'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SegmentedButton<LocationReminderTrigger>(
        segments: [
          for (final trigger in LocationReminderTrigger.values)
            ButtonSegment(value: trigger, label: Text(trigger.label)),
        ],
        selected: {_trigger},
        showSelectedIcon: false,
        onSelectionChanged: (value) => setState(() => _trigger = value.first),
      ),
      const SizedBox(height: kSpaceSm),
      SegmentedButton<bool>(
        key: const ValueKey('location-reminder-repeats'),
        segments: [
          ButtonSegment(
            value: false,
            icon: Icon(Icons.looks_one_outlined),
            label: Text(context.l10n.once),
          ),
          ButtonSegment(
            value: true,
            icon: Icon(Icons.repeat),
            label: Text(context.l10n.everyTime),
          ),
        ],
        selected: {_locationRepeats},
        showSelectedIcon: false,
        onSelectionChanged: (value) =>
            setState(() => _locationRepeats = value.first),
      ),
      const SizedBox(height: kSpaceXs),
      Text(
        _locationRepeats
            ? context.l10n.placeRepeatsHint
            : context.l10n.placeOnceHint,
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: kSpaceMd),
      RadioGroup<String>(
        groupValue: _locationId,
        onChanged: (value) {
          if (value != null) setState(() => _locationId = value);
        },
        child: Column(
          children: [
            for (final location in widget.savedLocations)
              RadioListTile<String>(
                value: location.id,
                title: Text(location.name),
                subtitle: Text(
                  context.l10n.placeRadius(location.radiusMeters.round()),
                ),
              ),
          ],
        ),
      ),
      // Set here, delivered there. Only a phone can watch a geofence, and a
      // reminder saved on a laptop that said nothing about it would look
      // broken the moment the laptop stayed silent.
      if (!widget.locationMonitored) ...[
        const SizedBox(height: kSpaceXs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.phone_iphone, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: kSpaceSm),
            Expanded(
              child: Text(
                context.l10n.placeWatchedOnPhone,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
    ],
  );

  /// The sheet's committing actions: whatever the visible pane can be saved
  /// with, and removing what the note already has. Kept out of the panes
  /// because a dialog pins them below its scrolling part — a calendar plus a
  /// list of presets is taller than a short desktop window, and the button
  /// that finishes the job must not be the thing scrolled off the bottom.
  Widget? _actions(ColorScheme scheme) {
    final Widget? primary = switch (_kind) {
      _ReminderKind.place => FilledButton.icon(
        key: const ValueKey('save-location-reminder'),
        onPressed: _locationId == null ? null : _selectPlace,
        icon: const Icon(Icons.location_on_outlined),
        label: Text(context.l10n.saveLocationReminder),
      ),
      // The presets commit themselves; only the custom date needs a button.
      _ReminderKind.time when _showCustom => FilledButton.icon(
        key: const ValueKey('save-custom-reminder'),
        onPressed: () => _selectTime(_customValue),
        icon: const Icon(Icons.notifications_active_outlined),
        label: Text(context.l10n.saveReminder),
      ),
      _ReminderKind.time when _keepsTime => FilledButton.icon(
        key: const ValueKey('save-repeat'),
        onPressed: () => _selectTime(widget.current!),
        icon: const Icon(Icons.repeat),
        label: Text(context.l10n.saveReminder),
      ),
      _ReminderKind.time => null,
    };
    final current = widget.current;
    final currentRepeat = widget.currentRepeat;
    final canComplete =
        current != null && currentRepeat != null && currentRepeat.isAfterDone;
    if (primary == null && !_hasExisting) return null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?primary,
        if (canComplete) ...[
          if (primary != null) const SizedBox(height: kSpaceSm),
          OutlinedButton.icon(
            key: const ValueKey('complete-reminder'),
            onPressed: () => _markDone(current, currentRepeat),
            icon: const Icon(Icons.check),
            label: Text(context.l10n.markDone),
          ),
        ],
        if (_hasExisting) ...[
          const SizedBox(height: kSpaceSm),
          TextButton.icon(
            key: const ValueKey('remove-reminder'),
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            onPressed: () =>
                Navigator.of(context).pop(const ReminderSelection.clear()),
            icon: const Icon(Icons.alarm_off),
            label: Text(context.l10n.removeReminder),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final currentLabel = _currentLabel;

    final actions = _actions(scheme);
    final header = ModalHeader(
      title: context.l10n.setReminder,
      subtitle: currentLabel,
      onClose: () => Navigator.of(context).pop(),
    );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_offersPlace) _kindSwitch(),
        AnimatedSwap(
          state: _kind,
          child: _kind == _ReminderKind.time
              ? _timePane(theme, scheme)
              : _placePane(theme, scheme),
        ),
      ],
    );

    // Opens and closes with the pane above it, on the same beat, so the sheet
    // makes one move.
    final footer = AnimatedSwap(
      state: (_kind, _showCustom, _keepsTime),
      child: actions == null
          ? const SizedBox(width: double.infinity)
          : ModalFooter(stacked: true, children: [actions]),
    );
    final bodyPadding = modalBodyPadding(hasFooter: actions != null);
    final resize = Motion.reduced(context) ? Duration.zero : Motion.base;

    // A sheet grows with what is in it and is dragged around by its own
    // handle, so its actions ride along at the bottom of the content. A
    // dialog is capped by the window, so the same actions are pinned under
    // the part that scrolls.
    if (!widget.inDialog) {
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              AnimatedPadding(
                duration: resize,
                curve: Motion.emphasized,
                padding: bodyPadding,
                child: body,
              ),
              footer,
            ],
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Flexible(
          child: SingleChildScrollView(
            child: AnimatedPadding(
              duration: resize,
              curve: Motion.emphasized,
              padding: bodyPadding,
              child: body,
            ),
          ),
        ),
        footer,
      ],
    );
  }
}
