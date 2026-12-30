import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/l10n.dart';
import '../models/account_service.dart';
import '../models/workspace.dart';
import '../screens/settings_screen.dart';
import '../state/notes_store.dart';
import '../state/settings_store.dart';
import 'settings/managed_note.dart';

/// A workspace's AI switches. Everything runs on the owner's provider, so the
/// owner decides, and everyone else sees what they chose:
///
/// ```text
///   AI in this workspace            [on]   runs on Ada's AI provider
///     Automatic labeling            [on]   ┐
///     Notes chat                    [on]   ├ live only while AI is on
///     AI note editing               [on]   ┘
///   Semantic search                 [on]   ┐
///   Voice transcription             [on]   ├ the owner's services
///   Text in images                  [on]   ┘
///   Assistant access (MCP)          [on]   tokens, not the provider
/// ```
class WorkspaceAiSection extends StatelessWidget {
  final Workspace workspace;
  final bool isOwner;

  const WorkspaceAiSection({
    super.key,
    required this.workspace,
    required this.isOwner,
  });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final ai = workspace.ai;
    final switches = ai.switches;
    final ownerName = workspace.owner?.name ?? context.l10n.theOwner;

    void set(AiSwitches next) =>
        context.read<NotesStore>().updateWorkspaceAi(workspace.id, next);

    // A feature row is live for the owner while AI is on, unless the server
    // pins it.
    ValueChanged<bool>? feature(
      String managedKey,
      AiSwitches Function(bool value) next,
    ) {
      if (!isOwner || !switches.enabled || settings.isManaged(managedKey)) {
        return null;
      }
      return (value) => set(next(value));
    }

    final String status;
    if (ai.providerReady) {
      status = isOwner
          ? context.l10n.aiRunsOnYours
          : context.l10n.aiRunsOnOwners(ownerName);
    } else {
      status = isOwner
          ? context.l10n.aiNeedsYours
          : context.l10n.aiOwnerNoProvider(ownerName);
    }

    String service(AccountService service, AiFeature feature, String hint) {
      if (ai.ready(feature) || settings.serverHas(service)) {
        return hint;
      }
      return isOwner
          ? context.l10n.workspaceNoServiceYours
          : context.l10n.workspaceNoService(ownerName);
    }

    // A member reads what is in effect; the switches are the owner's.
    final readOnly = !isOwner;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AiRow(
          icon: Icons.auto_awesome_outlined,
          title: context.l10n.aiInThisWorkspace,
          subtitle: status,
          readOnly: readOnly,
          value: switches.enabled,
          onChanged: (value) => set(switches.copyWith(enabled: value)),
        ),
        if (isOwner && !ai.providerReady)
          ListTile(
            leading: const SizedBox(width: 24),
            title: Text(context.l10n.aiSetUpProvider),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(
              context,
            ).push(SettingsScreen.route(page: SettingsPage.aiProvider)),
          ),
        _AiRow(
          icon: Icons.label_outline,
          title: context.l10n.aiAutoLabeling,
          subtitle: context.l10n.aiAutoLabelingHint,
          indent: true,
          readOnly: readOnly,
          managed: settings.isManaged('llm_labeling'),
          value: readOnly
              ? switches.allows(AiFeature.labeling)
              : switches.labeling,
          onChanged: feature(
            'llm_labeling',
            (v) => switches.copyWith(labeling: v),
          ),
        ),
        _AiRow(
          icon: Icons.forum_outlined,
          title: context.l10n.aiNotesChat,
          subtitle: settings.searchReadyIn(ai)
              ? context.l10n.aiNotesChatHint
              : context.l10n.aiNeedsSemantic,
          indent: true,
          readOnly: readOnly,
          managed: settings.isManaged('llm_chat'),
          value: readOnly ? switches.allows(AiFeature.chat) : switches.chat,
          onChanged: feature('llm_chat', (v) => switches.copyWith(chat: v)),
        ),
        _AiRow(
          icon: Icons.auto_fix_high_outlined,
          title: context.l10n.aiNoteEditing,
          subtitle: context.l10n.aiNoteEditingHint,
          indent: true,
          readOnly: readOnly,
          managed: settings.isManaged('llm_writing'),
          value: readOnly
              ? switches.allows(AiFeature.writing)
              : switches.writing,
          onChanged: feature(
            'llm_writing',
            (v) => switches.copyWith(writing: v),
          ),
        ),
        _AiRow(
          icon: Icons.manage_search,
          title: context.l10n.settingsSemanticSearch,
          subtitle: service(
            AccountService.search,
            AiFeature.search,
            context.l10n.settingsFindsByMeaning,
          ),
          readOnly: readOnly,
          value: switches.search,
          onChanged: (value) => set(switches.copyWith(search: value)),
        ),
        _AiRow(
          icon: Icons.mic_none,
          title: context.l10n.settingsVoiceTranscription,
          subtitle: service(
            AccountService.transcription,
            AiFeature.transcription,
            context.l10n.settingsWhisperTranscribes,
          ),
          readOnly: readOnly,
          value: switches.transcription,
          onChanged: (value) => set(switches.copyWith(transcription: value)),
        ),
        _AiRow(
          icon: Icons.image_search_outlined,
          title: context.l10n.settingsTextInImages,
          subtitle: service(
            AccountService.imageText,
            AiFeature.imageText,
            context.l10n.settingsTextInImagesHint,
          ),
          readOnly: readOnly,
          value: switches.imageText,
          onChanged: (value) => set(switches.copyWith(imageText: value)),
        ),
        _AiRow(
          icon: Icons.smart_toy_outlined,
          title: context.l10n.assistantAccess,
          subtitle: context.l10n.aiAssistantHint,
          readOnly: readOnly,
          value: switches.assistantAccess,
          onChanged: (value) => set(switches.copyWith(assistantAccess: value)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            isOwner
                ? context.l10n.aiAppliesToEveryone
                : context.l10n.aiOnlyOwnerChanges(ownerName),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// One AI switch. The owner gets the switch; anyone else reads whether it is
/// on, since a disabled switch hides that in grey. A feature sits indented
/// under the switch that gates it.
class _AiRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool indent;
  final bool readOnly;
  final bool managed;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _AiRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.indent = false,
    required this.readOnly,
    this.managed = false,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = ManagedToggleSubtitle(
      managed: managed,
      text: this.subtitle,
    );
    final Widget row;
    if (readOnly) {
      row = ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle,
        trailing: Text(
          value ? context.l10n.on : context.l10n.off,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      );
    } else {
      row = SwitchListTile(
        secondary: Icon(icon),
        title: Text(title),
        subtitle: subtitle,
        value: value,
        onChanged: onChanged,
      );
    }
    if (!indent) {
      return row;
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 24),
      child: row,
    );
  }
}
