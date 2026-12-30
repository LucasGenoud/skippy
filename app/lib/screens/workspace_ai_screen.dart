import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/workspace_ai_section.dart';

/// What AI and services one workspace allows, opened from its settings.
class WorkspaceAiScreen extends StatelessWidget {
  final String workspaceId;

  const WorkspaceAiScreen({super.key, required this.workspaceId});

  static Route<void> route(String workspaceId) => MaterialPageRoute(
    builder: (_) => WorkspaceAiScreen(workspaceId: workspaceId),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final workspace = store.workspaceById(workspaceId);
    final theme = Theme.of(context);
    final title = Text(context.l10n.aiAndServices);

    if (workspace == null) {
      // Deleted or left on another device while this page was open.
      return Scaffold(
        appBar: AppBar(title: title),
        body: EmptyState(
          icon: Icons.workspaces_outlined,
          message: context.l10n.workspaceGone,
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            title,
            Text(
              workspace.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              kSpaceLg,
              kSpaceSm,
              kSpaceLg,
              32,
            ),
            children: [
              WorkspaceAiSection(
                workspace: workspace,
                isOwner: workspace.isOwnedBy(store.currentUserId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
