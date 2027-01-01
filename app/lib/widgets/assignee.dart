import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/note.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import '../util/motion.dart';
import 'form_dialog.dart';
import 'row_aligned_field.dart';
import 'user_avatar.dart';

/// The face a note's assignee is shown as, or [empty] when there is nobody.
/// One face pops into the next in place, so an assignment made elsewhere never
/// snaps in.
class AssigneeAvatar extends StatelessWidget {
  /// The avatar's share of its circle that a lone initial takes.
  static const double _initialScale = 0.95;

  /// Opaque by 60% of the way in. Clamped, as [Motion.pop] runs past 1.
  static final Animatable<double> _fade = Animatable.fromCallback(
    (t) => (t / 0.6).clamp(0.0, 1.0),
  );

  final UserRef? person;
  final double radius;
  final Widget empty;

  const AssigneeAvatar({
    super.key,
    required this.person,
    this.radius = 12,
    this.empty = const SizedBox.shrink(),
  });

  @override
  Widget build(BuildContext context) {
    final person = this.person;
    return AnimatedSwitcher(
      duration: Motion.reduced(context) ? Duration.zero : Motion.base,
      switchInCurve: Motion.swapInPop,
      switchOutCurve: Motion.swapOut,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation.drive(_fade),
        child: ScaleTransition(scale: animation, child: child),
      ),
      child: person == null
          ? KeyedSubtree(key: const ValueKey('nobody'), child: empty)
          : KeyedSubtree(
              key: ValueKey('assignee-${person.id}'),
              child: Semantics(
                label: context.l10n.assignedTo(person.name),
                excludeSemantics: true,
                child: PersonAvatar(person: person, radius: radius),
              ),
            ),
    );
  }
}

/// Someone's picture at [radius], or their initial sized to fit it.
class PersonAvatar extends StatelessWidget {
  final UserRef person;
  final double radius;

  const PersonAvatar({super.key, required this.person, required this.radius});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return UserAvatar(
      userId: person.id,
      version: person.avatar,
      radius: radius,
      backgroundColor: scheme.secondaryContainer,
      foregroundColor: scheme.onSecondaryContainer,
      fallback: Text(
        person.initial,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: radius * AssigneeAvatar._initialScale,
          height: 1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Picks who one or more notes are assigned to, from the people who can open
/// every one of them.
class AssigneeSheet extends StatelessWidget {
  static const double _avatarRadius = 14;

  final List<String> noteIds;

  const AssigneeSheet({super.key, required this.noteIds});

  /// [anchor] is the control that opened it ([showAdaptiveSelectionSurface]).
  static Future<void> show(
    BuildContext context,
    Iterable<String> noteIds, {
    Rect? anchor,
  }) {
    final ids = noteIds.toList(growable: false);
    if (ids.isEmpty) {
      return Future.value();
    }
    final store = context.read<NotesStore>();
    return showAdaptiveSelectionSurface<void>(
      context,
      isScrollControlled: true,
      anchor: anchor,
      builder: (_) => ChangeNotifierProvider.value(
        value: store,
        child: AssigneeSheet(noteIds: ids),
      ),
    );
  }

  /// The people every one of [notes] can be given to.
  static List<UserRef> peopleOnAll(NotesStore store, List<Note> notes) {
    if (notes.isEmpty) {
      return const [];
    }
    final shared = store.peopleOn(notes.first);
    for (final note in notes.skip(1)) {
      final ids = {for (final person in store.peopleOn(note)) person.id};
      shared.removeWhere((person) => !ids.contains(person.id));
    }
    return shared;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final notes = [
      for (final id in noteIds)
        if (store.noteById(id) case final Note note) note,
    ];
    final holders = {for (final note in notes) note.assignee?.id};
    bool holds(String? id) => holders.length == 1 && holders.single == id;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: kSpaceSm),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ModalHeader(title: context.l10n.assignTo),
              const SizedBox(height: kSpaceSm),
              for (final person in peopleOnAll(store, notes))
                _row(
                  context,
                  leading: PersonAvatar(person: person, radius: _avatarRadius),
                  label: person.id == store.currentUserId
                      ? context.l10n.nameYou(person.name)
                      : person.name,
                  selected: holds(person.id),
                  onTap: () => _assign(context, store, person),
                ),
              _row(
                context,
                leading: const SizedBox.square(
                  dimension: _avatarRadius * 2,
                  child: Icon(Icons.person_off_outlined),
                ),
                label: context.l10n.noAssignee,
                selected: holds(null),
                onTap: () => _assign(context, store, null),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required Widget leading,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: kModalInset),
    horizontalTitleGap: avatarTitleGap(_avatarRadius),
    leading: leading,
    title: Text(label, overflow: TextOverflow.ellipsis),
    trailing: selected ? const Icon(Icons.check) : null,
    selected: selected,
    onTap: onTap,
  );

  /// Closes first: with an `assignee:` filter on, the note can leave the view
  /// behind the sheet.
  void _assign(BuildContext context, NotesStore store, UserRef? person) {
    Navigator.of(context).pop();
    for (final id in noteIds) {
      store.assignNote(id, person);
    }
  }
}
