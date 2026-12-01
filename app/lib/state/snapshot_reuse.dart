/// Keeps the previous instance of every record a refetch returned unchanged.
///
/// Every refetch decodes fresh objects, and the UI compares by identity
/// (selectors, the view cache, each card). Without this, a live-sync nudge
/// that changed one note rebuilt every visible card.
List<T> keepUnchanged<T>(
  List<T> fresh,
  List<T> previous, {
  required String Function(T) idOf,
  required Object? Function(T) wireOf,
}) {
  if (previous.isEmpty) {
    return fresh;
  }

  final byId = {for (final record in previous) idOf(record): record};
  return [
    for (final record in fresh)
      if (byId[idOf(record)] case final T old
          when _sameWire(wireOf(old), wireOf(record)))
        old
      else
        record,
  ];
}

/// Deep equality over decoded JSON: maps, lists and scalars.
bool _sameWire(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) {
      return false;
    }
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_sameWire(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }

  if (a is List && b is List) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (!_sameWire(a[i], b[i])) {
        return false;
      }
    }
    return true;
  }

  return a == b;
}
