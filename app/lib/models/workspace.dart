import 'collection.dart';
import 'note.dart';
import 'saved_view.dart';

/// A container for notes and labels. Every account has one default workspace
/// and may create more; members are invited per workspace and see every note
/// it holds. Its labels are a shared taxonomy rather than personal ones.
class Workspace {
  final String id;
  final List<NoteCollection> collections;
  final List<SavedView> savedViews;
  final String name;
  final bool notesEnabled;
  final bool boardEnabled;

  /// Null only for a workspace created locally that hasn't round-tripped
  /// through the server yet.
  final UserRef? owner;

  /// Everyone invited, excluding the owner.
  final List<UserRef> members;

  /// The workspace created with the account. It can't be deleted or left, so
  /// notes always have somewhere to live.
  final bool isDefault;

  final WorkspaceAi ai;

  const Workspace({
    required this.id,
    this.collections = const [],
    this.savedViews = const [],
    required this.name,
    this.notesEnabled = true,
    this.boardEnabled = true,
    this.owner,
    this.members = const [],
    this.isDefault = false,
    this.ai = const WorkspaceAi(),
  });

  bool isOwnedBy(String? userId) => owner == null || owner!.id == userId;

  /// Whether anyone besides the owner is in it.
  bool get isShared => members.isNotEmpty;

  Workspace copyWith({
    List<NoteCollection>? collections,
    List<SavedView>? savedViews,
    String? name,
    bool? notesEnabled,
    bool? boardEnabled,
    List<UserRef>? members,
    WorkspaceAi? ai,
  }) => Workspace(
    id: id,
    collections: collections ?? this.collections,
    savedViews: savedViews ?? this.savedViews,
    name: name ?? this.name,
    notesEnabled: notesEnabled ?? this.notesEnabled,
    boardEnabled: boardEnabled ?? this.boardEnabled,
    owner: owner,
    members: members ?? this.members,
    isDefault: isDefault,
    ai: ai ?? this.ai,
  );

  factory Workspace.fromJson(Map<String, dynamic> json) => Workspace(
    id: json['id'] as String,
    collections: [
      for (final c
          in json['collections'] as List? ??
              [
                NoteCollection.general(
                  json['id'] as String,
                  layout: json['notes_enabled'] == false ? 'board' : 'masonry',
                ).toJson(),
              ])
        NoteCollection.fromJson((c as Map).cast<String, dynamic>()),
    ],
    savedViews: [
      for (final entry in json['smart_views'] as List? ?? const [])
        if (entry is Map<String, dynamic>)
          if (SavedView.fromJson(entry) case final SavedView view) view,
    ],
    name: json['name'] as String? ?? '',
    notesEnabled: json['notes_enabled'] as bool? ?? true,
    boardEnabled: json['board_enabled'] as bool? ?? true,
    owner: json['owner'] == null
        ? null
        : UserRef.fromJson(json['owner'] as Map<String, dynamic>),
    members: ((json['members'] as List?) ?? const [])
        .map((j) => UserRef.fromJson(j as Map<String, dynamic>))
        .toList(),
    isDefault: json['is_default'] as bool? ?? false,
    ai: WorkspaceAi.fromJson(json['ai']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'collections': [for (final c in collections) c.toJson()],
    'smart_views': [for (final view in savedViews) view.toJson()],
    'name': name,
    'notes_enabled': notesEnabled,
    'board_enabled': boardEnabled,
    'owner': owner?.toJson(),
    'members': [for (final m in members) m.toJson()],
    'is_default': isDefault,
    'ai': ai.toJson(),
  };
}

enum AiFeature {
  labeling,
  chat,
  writing,

  /// Search by meaning.
  search,
  transcription,

  /// Reading the text in pictures.
  imageText,
}

/// What AI a workspace allows. Only the owner flips these, and every member
/// gets the same AI there. [enabled] gates labeling, chat and writing without
/// overwriting them, so turning AI back on restores what was on before. The
/// services below stand on their own.
class AiSwitches {
  final bool enabled;
  final bool labeling;
  final bool chat;
  final bool writing;

  /// Whether personal access tokens (MCP) may reach the workspace's notes.
  final bool assistantAccess;

  final bool search;
  final bool transcription;
  final bool imageText;

  const AiSwitches({
    this.enabled = true,
    this.labeling = true,
    this.chat = true,
    this.writing = true,
    this.assistantAccess = true,
    this.search = true,
    this.transcription = true,
    this.imageText = true,
  });

  bool allows(AiFeature feature) => switch (feature) {
    AiFeature.labeling => enabled && labeling,
    AiFeature.chat => enabled && chat,
    AiFeature.writing => enabled && writing,
    AiFeature.search => search,
    AiFeature.transcription => transcription,
    AiFeature.imageText => imageText,
  };

  /// How many features are in effect, assistant access included.
  ({int on, int total}) get featureCount => (
    on: AiFeature.values.where(allows).length + (assistantAccess ? 1 : 0),
    total: AiFeature.values.length + 1,
  );

  AiSwitches copyWith({
    bool? enabled,
    bool? labeling,
    bool? chat,
    bool? writing,
    bool? assistantAccess,
    bool? search,
    bool? transcription,
    bool? imageText,
  }) => AiSwitches(
    enabled: enabled ?? this.enabled,
    labeling: labeling ?? this.labeling,
    chat: chat ?? this.chat,
    writing: writing ?? this.writing,
    assistantAccess: assistantAccess ?? this.assistantAccess,
    search: search ?? this.search,
    transcription: transcription ?? this.transcription,
    imageText: imageText ?? this.imageText,
  );

  /// A switch the payload leaves out is on, as it is on the server.
  factory AiSwitches.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    return AiSwitches(
      enabled: map['enabled'] != false,
      labeling: map['labeling'] != false,
      chat: map['chat'] != false,
      writing: map['writing'] != false,
      assistantAccess: map['assistant_access'] != false,
      search: map['search'] != false,
      transcription: map['transcription'] != false,
      imageText: map['image_text'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'labeling': labeling,
    'chat': chat,
    'writing': writing,
    'assistant_access': assistantAccess,
    'search': search,
    'transcription': transcription,
    'image_text': imageText,
  };

  @override
  bool operator ==(Object other) =>
      other is AiSwitches &&
      other.enabled == enabled &&
      other.labeling == labeling &&
      other.chat == chat &&
      other.writing == writing &&
      other.assistantAccess == assistantAccess &&
      other.search == search &&
      other.transcription == transcription &&
      other.imageText == imageText;

  @override
  int get hashCode => Object.hash(
    enabled,
    labeling,
    chat,
    writing,
    assistantAccess,
    search,
    transcription,
    imageText,
  );
}

/// A workspace's AI as a member sees it. Everything runs on the owner's
/// provider and services, which never leave the server: members learn only
/// which of them there are and what the owner's rewrite tasks are called, so
/// each task here has an empty prompt.
class WorkspaceAi {
  final AiSwitches switches;
  final bool providerReady;
  final bool searchReady;
  final bool transcriptionReady;
  final bool imageTextReady;
  final List<NoteRewriteTask> rewriteTasks;

  const WorkspaceAi({
    this.switches = const AiSwitches(),
    this.providerReady = false,
    this.searchReady = false,
    this.transcriptionReady = false,
    this.imageTextReady = false,
    this.rewriteTasks = const [],
  });

  /// Whether there is something here to run [feature], switched on or not.
  bool ready(AiFeature feature) => switch (feature) {
    AiFeature.labeling || AiFeature.chat || AiFeature.writing => providerReady,
    AiFeature.search => searchReady,
    AiFeature.transcription => transcriptionReady,
    AiFeature.imageText => imageTextReady,
  };

  /// Whether [feature] runs here: switched on, with something to run it.
  bool allows(AiFeature feature) => ready(feature) && switches.allows(feature);

  WorkspaceAi copyWith({AiSwitches? switches}) => WorkspaceAi(
    switches: switches ?? this.switches,
    providerReady: providerReady,
    searchReady: searchReady,
    transcriptionReady: transcriptionReady,
    imageTextReady: imageTextReady,
    rewriteTasks: rewriteTasks,
  );

  factory WorkspaceAi.fromJson(Object? json) {
    final map = json is Map ? json : const {};
    return WorkspaceAi(
      switches: AiSwitches.fromJson(map),
      providerReady: map['provider_ready'] == true,
      searchReady: map['search_ready'] == true,
      transcriptionReady: map['transcription_ready'] == true,
      imageTextReady: map['image_text_ready'] == true,
      rewriteTasks: [
        for (final task in map['rewrite_tasks'] as List? ?? const [])
          if (task case {'id': final String id, 'name': final String name})
            NoteRewriteTask(id: id, name: name, prompt: ''),
      ],
    );
  }

  Map<String, dynamic> toJson() => {
    ...switches.toJson(),
    'provider_ready': providerReady,
    'search_ready': searchReady,
    'transcription_ready': transcriptionReady,
    'image_text_ready': imageTextReady,
    'rewrite_tasks': [
      for (final task in rewriteTasks) {'id': task.id, 'name': task.name},
    ],
  };
}
