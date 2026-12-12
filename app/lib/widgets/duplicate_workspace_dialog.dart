import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../l10n/l10n.dart';
import '../models/workspace.dart';
import '../state/notes_store.dart';
import '../theme.dart';
import 'animated_reveal.dart';
import 'form_dialog.dart';
import 'form_error_banner.dart';

class DuplicateWorkspaceDialog extends StatefulWidget {
  final Workspace workspace;
  const DuplicateWorkspaceDialog({super.key, required this.workspace});
  static Future<void> show(BuildContext context, Workspace workspace) =>
      showFormDialog<void>(
        context,
        builder: (_) => DuplicateWorkspaceDialog(workspace: workspace),
      );
  @override
  State<DuplicateWorkspaceDialog> createState() =>
      _DuplicateWorkspaceDialogState();
}

class _DuplicateWorkspaceDialogState extends State<DuplicateWorkspaceDialog> {
  late final _name = TextEditingController(
    text: L10n.current.copyOf('${widget.workspace.name.characters.take(55)}'),
  );
  WorkspaceCopyContent _content = WorkspaceCopyContent.structure;
  bool _reminders = false;
  bool _busy = false;
  String? _error;
  String? _nameError;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = context.l10n.enterName);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<NotesStore>().duplicateWorkspace(
        widget.workspace.id,
        _name.text.trim(),
        _content,
        reminders: _reminders,
      );
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = L10n.current.duplicateFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: FormDialog(
      title: Text(context.l10n.duplicateWorkspace),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            enabled: !_busy,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.paletteName,
              errorText: _nameError,
              isDense: true,
              border: kFieldBorder,
            ),
            onChanged: (_) {
              if (_nameError != null) {
                setState(() => _nameError = null);
              }
            },
            onSubmitted: (_) {
              if (!_busy) {
                _copy();
              }
            },
          ),
          const SizedBox(height: kSpaceLg),
          FormSectionLabel(context.l10n.include),
          const SizedBox(height: kSpaceSm),
          RadioGroup<WorkspaceCopyContent>(
            groupValue: _content,
            onChanged: (value) {
              if (!_busy && value != null) {
                setState(() => _content = value);
              }
            },
            child: Column(
              children: [
                RadioListTile<WorkspaceCopyContent>(
                  value: WorkspaceCopyContent.structure,
                  enabled: !_busy,
                  contentPadding: kModalRowPadding,
                  shape: kRoundedShape,
                  title: Text(context.l10n.structureOnly),
                  subtitle: Text(context.l10n.structureOnlyHint),
                ),
                RadioListTile<WorkspaceCopyContent>(
                  value: WorkspaceCopyContent.notes,
                  enabled: !_busy,
                  contentPadding: kModalRowPadding,
                  shape: kRoundedShape,
                  title: Text(context.l10n.structureAndNotes),
                  subtitle: Text(context.l10n.structureAndNotesHint),
                ),
              ],
            ),
          ),
          if (_content == WorkspaceCopyContent.notes)
            SwitchListTile(
              contentPadding: kModalRowPadding,
              shape: kRoundedShape,
              title: Text(context.l10n.copyReminders),
              subtitle: Text(context.l10n.copyRemindersHint),
              value: _reminders,
              onChanged: _busy ? null : (v) => setState(() => _reminders = v),
            ),
          const Divider(height: 32),
          Text(
            context.l10n.duplicateFootnote,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          AnimatedReveal(
            child: _busy
                ? const Padding(
                    padding: EdgeInsets.only(top: 20),
                    child: LinearProgressIndicator(),
                  )
                : null,
          ),
          AnimatedFormError(
            message: _error,
            padding: const EdgeInsets.only(top: 12),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _copy,
          child: Text(
            _busy ? context.l10n.duplicating : context.l10n.duplicate,
          ),
        ),
      ],
    ),
  );
}
