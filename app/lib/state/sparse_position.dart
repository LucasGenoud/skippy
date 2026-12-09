/// Ordered things (cards, columns, labels, collections, smart views) store a
/// sparse `position` rather than an index, so a move rewrites only the item
/// that moved:
///
/// ```text
///   1024     2048     3072          drop C between A and B
///    A        B        C       ->   A 1024, C 1536, B 2048
/// ```
library;

/// Spacing between neighbours placed at either end of a list.
const kPositionGap = 1024.0;

/// A position between [above] and [below], either of which may be absent at
/// an end of the list. [alone] is the answer when both are.
double positionBetween(
  double? above,
  double? below, {
  double alone = kPositionGap,
}) {
  if (above == null && below == null) {
    return alone;
  }
  if (above == null) {
    return below! - kPositionGap;
  }
  if (below == null) {
    return above + kPositionGap;
  }
  return (above + below) / 2;
}

/// The position for an item dropped at [index] among [others]: the positions
/// of the rest of the list, in order, without the moved item. That is the
/// index `ReorderableListView.onReorderItem` reports. [current] is kept when
/// there is nothing else to order against.
double positionAt(List<double> others, int index, {required double current}) {
  final slot = index.clamp(0, others.length);
  return positionBetween(
    slot > 0 ? others[slot - 1] : null,
    slot < others.length ? others[slot] : null,
    alone: current,
  );
}

/// Every position in a list after one item moved to [index] among [others],
/// in the new order. Usually only the moved item changes, by [positionAt].
/// Halving one gap again and again exhausts a double after about 50 drops,
/// and the midpoint lands on a neighbour; then the whole list is respaced
/// [kPositionGap] apart, so the order stays strict and can split again.
List<double> positionsAfterMove(
  List<double> others,
  int index, {
  required double current,
}) {
  final slot = index.clamp(0, others.length);
  final placed = positionAt(others, slot, current: current);
  final fits =
      (slot == 0 || placed > others[slot - 1]) &&
      (slot == others.length || placed < others[slot]);
  if (fits) {
    return [...others.sublist(0, slot), placed, ...others.sublist(slot)];
  }
  return [for (var i = 1; i <= others.length + 1; i++) i * kPositionGap];
}

/// The writes a move makes: [moved] dropped at [index] among [others] (the
/// rest of the list, in order), as each item whose position changes paired
/// with its new one. One pair, unless the gap ran out and the list respaced.
List<(T, double)> repositionAfterMove<T>(
  List<T> others,
  T moved,
  int index,
  double Function(T) positionOf,
) {
  final slot = index.clamp(0, others.length);
  final positions = positionsAfterMove(
    [for (final item in others) positionOf(item)],
    slot,
    current: positionOf(moved),
  );
  final placed = [...others]..insert(slot, moved);
  return [
    for (var i = 0; i < placed.length; i++)
      if (positionOf(placed[i]) != positions[i]) (placed[i], positions[i]),
  ];
}
