part of '../note_card.dart';

/// The room an assignee takes off the end of a card's footer.
const double _kAssigneeSlot = 24 + kSpaceSm;

/// The assignee's face in the corner of the reserved desktop footer, giving
/// way to the hover actions as the labels beside it do.
class _FooterAssignee extends StatelessWidget {
  final Note note;
  final bool visible;
  final double bottomInset;

  const _FooterAssignee({
    required this.note,
    required this.visible,
    this.bottomInset = 0,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    right: 16,
    bottom: 8 + bottomInset,
    height: 40,
    child: AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: Motion.fast,
      curve: visible ? Motion.swapIn : Motion.swapOut.flipped,
      child: IgnorePointer(
        ignoring: !visible,
        child: Center(child: _CardAssignee(note: note)),
      ),
    ),
  );
}

/// The assignee's face, naming them under a pointer.
class _CardAssignee extends StatelessWidget {
  final Note note;

  const _CardAssignee({required this.note});

  @override
  Widget build(BuildContext context) {
    final avatar = AssigneeAvatar(person: note.assignee);
    return switch (note.assignee) {
      final person? when !isTouchPrimaryPlatform => Tooltip(
        message: context.l10n.assignedTo(person.name),
        excludeFromSemantics: true,
        child: avatar,
      ),
      _ => avatar,
    };
  }
}
