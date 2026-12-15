import '../models/collection.dart';

/// Applies an editor's changes to the latest copy of its collection.
///
/// The editor opened on [original]; [live] is the collection now, which a
/// reorder or another member may have changed since. Only the fields the
/// editor changed are taken from [edited], so those other changes survive the
/// full PUT. Position is never the editor's to set.
NoteCollection mergeCollectionEdit({
  required NoteCollection original,
  required NoteCollection edited,
  required NoteCollection live,
}) {
  T pick<T>(T Function(NoteCollection) field) =>
      field(edited) == field(original) ? field(live) : field(edited);

  return NoteCollection(
    id: live.id,
    workspaceId: live.workspaceId,
    name: pick((c) => c.name),
    icon: pick((c) => c.icon),
    color: pick((c) => c.color),
    layout: pick((c) => c.layout),
    sort: pick((c) => c.sort),
    position: live.position,
  );
}
