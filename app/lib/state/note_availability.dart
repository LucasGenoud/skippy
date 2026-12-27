import '../models/note.dart';
import '../models/workspace.dart';
import 'notes_store.dart';

/// Which actions a note offers right now. The card's menu and the editor's
/// menus both ask here, so they cannot disagree about what a note allows.
///
/// A null note is the editor's unsaved draft: nothing that needs a saved note
/// is offered yet, but it is live and its author owns it.
class NoteAvailability {
  final NotesStore _store;
  final Note? _note;

  /// What an unsaved draft is for; a saved note knows for itself.
  final NotePurpose _purpose;

  const NoteAvailability(
    this._store,
    this._note, [
    this._purpose = NotePurpose.note,
  ]);

  bool get isTemplate => _note?.isTemplate ?? _purpose == NotePurpose.template;

  bool get _live => !(_note?.trashed ?? false);

  bool get _hasContent => !(_note?.isEmpty ?? true);

  /// An empty draft is thrown away on close, so filing it anywhere first
  /// would only make it outlive its editor.
  bool get _discardable => switch (_note) {
    final note? => _store.canAutoDiscard(note.id),
    null => true,
  };

  WorkspaceAi get _ai => _store.aiIn(_note?.workspaceId);

  /// Moving to Trash and moving between workspaces are the owner's calls.
  bool get isOwner => _note?.isOwnedBy(_store.currentUserId) ?? true;

  /// Colour, labels, reminders, files, sharing and conversion: everything
  /// except reading is off in Trash.
  bool get canEdit => _live;

  /// Reminders, files, people and filing belong to notes. A template is only
  /// ever copied from, so it takes none of them.
  bool get canUseAsNote => _live && !isTemplate;

  bool get canArchive => canUseAsNote && !_discardable;

  bool get canTrash => _live && isOwner && !_discardable;

  /// There has to be someone else to give it to, or someone holding it.
  bool get canAssign => switch (_note) {
    final note? => canUseAsNote && _store.peopleOn(note).length > 1,
    null => canUseAsNote && (_store.activeWorkspace?.isShared ?? false),
  };

  bool get canCopy => _hasContent;

  bool get canDuplicate => _live && _hasContent;

  /// A clip belongs to its own note, so an audio note has nothing to keep.
  bool get canSaveAsTemplate =>
      canUseAsNote && _hasContent && !(_note?.isAudio ?? false);

  bool get canStartNote => isTemplate && _live && _hasContent;

  bool get canShowHistory => _hasContent;

  bool get canSetGridSpan => _live && _note != null;

  bool get canMoveToCollection =>
      canUseAsNote && _store.workspaceById(_note?.workspaceId) != null;

  /// There has to be another workspace to move it to.
  bool get canMoveToWorkspace =>
      _live && _hasContent && isOwner && _store.workspaces.length > 1;

  /// Unlike workspaces, a column needs no second one to move to: "Unassigned"
  /// is always a destination, so this only asks that there be a board.
  bool get canMoveToStage =>
      canUseAsNote && _hasContent && _store.stagesForNote(_note).isNotEmpty;

  /// AI editing follows the note's workspace switch. A free-text instruction
  /// is always on offer, so it needs none of the owner's saved tasks. An
  /// audio note's text is its transcript, so it can be rewritten too.
  bool get canRewrite =>
      _live &&
      _hasContent &&
      !(_note?.kind.holdsData ?? false) &&
      _ai.allows(AiFeature.writing);

  List<NoteRewriteTask> get rewriteTasks => _ai.rewriteTasks;

  /// A page summary is appended to the body, which checklists and audio
  /// notes do not have.
  bool get canSummarizeLinks =>
      _live &&
      !(_note?.isChecklist ?? false) &&
      !(_note?.isAudio ?? false) &&
      !(_note?.kind.holdsData ?? false) &&
      _ai.allows(AiFeature.writing);
}
