import '../l10n/l10n.dart';
import '../models/collection.dart';
import '../models/workspace.dart';

/// Which notes a chat turn reads. Ported from the web client's
/// `features/chat/chat-reach.ts`.
///
/// Reading everywhere is the server's unscoped turn: it runs on the AI of the
/// account's own default workspace, files new notes there, and skips
/// workspaces whose owner switched chat off.
enum ChatReach { collection, workspace, all }

/// Where the user is, and what each [ChatReach] means there.
class ChatPlaces {
  final List<Workspace> workspaces;
  final Workspace? workspace;
  final NoteCollection? collection;

  const ChatPlaces({
    required this.workspaces,
    required this.workspace,
    required this.collection,
  });

  /// The choices that mean something here, narrowest first.
  List<ChatReach> get reaches => [
    // One collection is the whole workspace.
    if (collection != null && (workspace?.collections.length ?? 0) > 1)
      ChatReach.collection,
    ChatReach.workspace,
    if (workspaces.length > 1) ChatReach.all,
  ];

  /// The reach a turn really has: a choice that no longer applies falls back
  /// to the workspace.
  ChatReach effective(ChatReach chosen) =>
      reaches.contains(chosen) ? chosen : ChatReach.workspace;

  /// What to call [reach]: "Work › Recipes", "Work", "All workspaces".
  String nameOf(ChatReach reach) {
    final name = workspace?.name ?? L10n.current.chatThisWorkspace;
    return switch (reach) {
      ChatReach.collection => '$name › ${collection?.name ?? ''}',
      ChatReach.workspace => name,
      ChatReach.all => L10n.current.allWorkspaces,
    };
  }

  /// Where a note the chat writes lands.
  String newNotesIn(ChatReach reach) {
    if (reach == ChatReach.all) {
      return workspaces.where((w) => w.isDefault).firstOrNull?.name ?? '';
    }
    return nameOf(
      collection == null ? ChatReach.workspace : ChatReach.collection,
    );
  }

  /// Workspaces reading everywhere leaves out, because their owner turned
  /// chat off.
  List<String> get closedToChat => [
    for (final workspace in workspaces)
      if (!workspace.ai.switches.allows(AiFeature.chat)) workspace.name,
  ];
}
