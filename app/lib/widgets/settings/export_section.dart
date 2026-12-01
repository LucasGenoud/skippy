import '../form_dialog.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../models/note.dart';
import '../../models/workspace.dart';
import '../../state/notes_store.dart';
import '../../util/backup.dart';
import '../../util/download.dart';
import '../../util/keep_import.dart';
import '../../util/note_export.dart';
import '../../util/snack.dart';
import '../animated_reveal.dart';
import '../file_drop.dart';
import '../../theme.dart';
import '../../l10n/l10n.dart';

/// Human-readable exports plus a portable zip backup/restore that includes
/// attachment bytes. All paths are shared by web, desktop, Android, and iOS:
/// only file picking/downloading is platform-adapted underneath.
class ExportSection extends StatefulWidget {
  const ExportSection({super.key});

  @override
  State<ExportSection> createState() => _ExportSectionState();
}

class _ExportSectionState extends State<ExportSection> {
  bool _busy = false;
  String? _status;
  double? _progress;

  void _exportText(ExportFormat format) {
    final store = context.read<NotesStore>();
    final notes = store.notesForExport;
    if (notes.isEmpty) {
      showAppSnack(L10n.current.exportNothing);
      return;
    }
    final content = exportNotes(
      notes,
      format,
      labels: store.labelsForBackup,
      workspaces: store.ownedWorkspaces,
    );
    downloadTextFile(exportFilename(format), content, format.mime);
    final count = notes.length;
    showAppSnack(L10n.current.exportDone(count, format.label));
  }

  Future<Uint8List> _readAttachment(
    NotesStore store,
    Attachment attachment,
  ) async {
    try {
      return await store.attachmentBytes(attachment);
    } on ApiException {
      throw StateError(
        attachment.filename.isEmpty
            ? L10n.current.backupAttachmentFailed
            : L10n.current.backupFileFailed(attachment.filename),
      );
    }
  }

  Future<void> _exportBackup() async {
    final store = context.read<NotesStore>();
    final workspaces = store.ownedWorkspaces;
    final notes = store.notesForBackup;
    if (workspaces.isEmpty) {
      showAppSnack(L10n.current.backupNothing);
      return;
    }
    setState(() {
      _busy = true;
      _status = L10n.current.backupPreparing;
      _progress = null;
    });
    try {
      final bytes = await createBackupArchive(
        workspaces: workspaces,
        notes: notes,
        labels: store.labelsForBackup,
        stages: store.stagesForBackup,
        readAttachment: (attachment) => _readAttachment(store, attachment),
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _status = L10n.current.backupAddingFiles(done, total);
            _progress = total == 0 ? null : done / total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _status = L10n.current.backupSaving;
        _progress = null;
      });
      await downloadBytesFile(backupFilename(), bytes, 'application/zip');
      if (mounted) {
        showAppSnack(
          L10n.current.backupCreated(notes.length),
          icon: Icons.inventory_2_outlined,
        );
      }
    } catch (error) {
      if (mounted) {
        showAppSnack(
          error is StateError
              ? error.message.toString()
              : L10n.current.backupFailed,
          icon: Icons.error_outline,
          kind: SnackKind.danger,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _restoreBackup() async {
    final picked = await pickAnyFiles();
    if (!mounted || picked.isEmpty) return;
    final file = picked.first;

    final BackupBundle backup;
    try {
      backup = parseBackupArchive(file.bytes);
    } on FormatException catch (error) {
      showAppSnack(
        error.message,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
      return;
    }

    final selected = await showDialog<Set<String>>(
      context: context,
      builder: (context) => RestoreBackupDialog(backup: backup),
    );
    if (selected == null || !mounted) return;

    setState(() {
      _busy = true;
      _status = L10n.current.restoreRunning;
      _progress = 0;
    });
    try {
      final result = await context.read<NotesStore>().restoreBackup(
        backup,
        workspaceIds: selected,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _status = L10n.current.restoreProgress(done, total);
            _progress = total == 0 ? null : done / total;
          });
        },
      );
      if (mounted) {
        showAppSnack(
          L10n.current.restoreDone(
            L10n.current.notesCount(result.notes),
            L10n.current.filesCount(result.attachments),
            L10n.current.workspacesCount(result.workspaces),
          ),
          icon: Icons.check_circle_outline,
        );
      }
    } on BackupRestoreException catch (error) {
      if (mounted) {
        final partial = error.restoredNotes == 0
            ? error.message
            : L10n.current.restorePartial(error.message, error.restoredNotes);
        showAppSnack(
          partial,
          icon: Icons.error_outline,
          kind: SnackKind.danger,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _progress = null;
        });
      }
    }
  }

  Future<void> _importKeep() async {
    final picked = await pickAnyFiles();
    if (!mounted || picked.isEmpty) return;

    final KeepArchive archive;
    try {
      archive = parseKeepArchive(picked.first.bytes);
    } on FormatException catch (error) {
      showAppSnack(
        error.message,
        icon: Icons.error_outline,
        kind: SnackKind.danger,
      );
      return;
    }

    final store = context.read<NotesStore>();
    final choice = await showDialog<KeepImportChoice>(
      context: context,
      builder: (context) => KeepImportDialog(
        archive: archive,
        workspaces: store.workspaces,
        initialWorkspaceId: store.activeWorkspaceId,
      ),
    );
    if (choice == null || !mounted) return;

    setState(() {
      _busy = true;
      _status = L10n.current.keepImporting;
      _progress = 0;
    });
    try {
      final result = await store.importKeep(
        archive,
        workspaceId: choice.workspaceId,
        collectionId: choice.collectionId,
        trash: choice.trash,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _status = L10n.current.keepProgress(done, total);
            _progress = total == 0 ? null : done / total;
          });
        },
      );
      if (mounted) {
        showAppSnack(
          L10n.current.keepDone(
            L10n.current.notesCount(result.notes),
            L10n.current.filesCount(result.attachments),
          ),
          icon: Icons.check_circle_outline,
        );
      }
    } on BackupRestoreException catch (error) {
      if (mounted) {
        final partial = error.restoredNotes == 0
            ? error.message
            : L10n.current.keepPartial(error.message, error.restoredNotes);
        showAppSnack(
          partial,
          icon: Icons.error_outline,
          kind: SnackKind.danger,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final count = store.notesForExport.length;
    // One row per job, each saying what it touches, rather than one paragraph
    // over a wall of buttons.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(Icons.inventory_2_outlined),
          title: Text(context.l10n.backupCreate),
          subtitle: Text(context.l10n.backupCreateHint),
          enabled: !_busy,
          onTap: _exportBackup,
        ),
        ListTile(
          leading: const Icon(Icons.settings_backup_restore),
          title: Text(context.l10n.restoreBackup),
          subtitle: Text(context.l10n.restoreBackupHint),
          enabled: !_busy,
          onTap: _restoreBackup,
        ),
        ListTile(
          key: const Key('import-keep'),
          leading: const Icon(Icons.move_to_inbox_outlined),
          title: Text(context.l10n.keepImport),
          subtitle: Text(context.l10n.keepImportHint),
          enabled: !_busy,
          onTap: _importKeep,
        ),
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: Text(context.l10n.exportNotes),
          subtitle: Text(context.l10n.exportNotesHint),
          enabled: !_busy && count > 0,
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(56, 0, 16, 0),
          // Siblings, so one compact chip row rather than a button each.
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final format in ExportFormat.values)
                ActionChip(
                  label: Text(format.label),
                  onPressed: _busy || count == 0
                      ? null
                      : () => _exportText(format),
                ),
            ],
          ),
        ),
        AnimatedReveal(
          child: _status == null
              ? null
              : Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _status!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: kSpaceSm),
                      LinearProgressIndicator(value: _progress),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class RestoreBackupDialog extends StatefulWidget {
  final BackupBundle backup;

  const RestoreBackupDialog({super.key, required this.backup});

  @override
  State<RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<RestoreBackupDialog> {
  late final Set<String> _selected = {
    for (final workspace in widget.backup.workspaces) workspace.id,
  };

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: Text(context.l10n.restoreChooseWorkspaces),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.restoreChooseHint),
              const SizedBox(height: kSpaceMd),
              for (final workspace in widget.backup.workspaces)
                CheckboxListTile(
                  contentPadding: kModalRowPadding,
                  shape: kRoundedShape,
                  value: _selected.contains(workspace.id),
                  title: Text(workspace.name),
                  subtitle: Text(
                    [
                      context.l10n.notesCount(workspace.notes.length),
                      context.l10n.labelsCount(workspace.labels.length),
                      context.l10n.columnsCount(workspace.stages.length),
                    ].join(' · '),
                  ),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _selected.add(workspace.id);
                      } else {
                        _selected.remove(workspace.id);
                      }
                    });
                  },
                ),
              const SizedBox(height: kSpaceSm),
              Text(
                context.l10n.restoreIrreversible,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, Set<String>.from(_selected)),
          icon: const Icon(Icons.settings_backup_restore),
          label: Text(context.l10n.restoreReplace),
        ),
      ],
    );
  }
}

/// Where a Google Keep import goes, as [KeepImportDialog] returns it.
class KeepImportChoice {
  final String workspaceId;
  final String collectionId;
  final KeepTrash trash;

  const KeepImportChoice({
    required this.workspaceId,
    required this.collectionId,
    required this.trash,
  });
}

class KeepImportDialog extends StatefulWidget {
  final KeepArchive archive;
  final List<Workspace> workspaces;
  final String? initialWorkspaceId;

  const KeepImportDialog({
    super.key,
    required this.archive,
    required this.workspaces,
    this.initialWorkspaceId,
  });

  @override
  State<KeepImportDialog> createState() => _KeepImportDialogState();
}

class _KeepImportDialogState extends State<KeepImportDialog> {
  late String? _workspaceId = _initialWorkspace();
  late String? _collectionId = _firstCollection(_workspaceId);
  bool _includeTrash = false;

  String? _initialWorkspace() {
    final ids = {for (final w in widget.workspaces) w.id};
    if (ids.contains(widget.initialWorkspaceId)) {
      return widget.initialWorkspaceId;
    }
    return widget.workspaces.firstOrNull?.id;
  }

  Workspace? _workspace(String? id) =>
      widget.workspaces.where((w) => w.id == id).firstOrNull;

  String? _firstCollection(String? workspaceId) =>
      _workspace(workspaceId)?.collections.firstOrNull?.id;

  @override
  Widget build(BuildContext context) {
    final notes = widget.archive.notes;
    final trashed = notes.where((n) => n.trashed).length;
    final kept = notes.length - trashed;
    final files = notes.fold<int>(0, (n, note) => n + note.attachments.length);
    final collections = _workspace(_workspaceId)?.collections ?? const [];
    final scheme = Theme.of(context).colorScheme;

    return AppDialog(
      title: Text(context.l10n.keepImport),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.l10n.keepWillAdd(
                  context.l10n.notesCount(kept),
                  context.l10n.filesCount(files),
                ),
              ),
              if (widget.archive.missingFiles > 0) ...[
                const SizedBox(height: kSpaceSm),
                Text(
                  context.l10n.keepMissingFiles(widget.archive.missingFiles),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: kSpaceLg),
              DropdownButtonFormField<String>(
                key: const Key('keep-import-workspace'),
                initialValue: _workspaceId,
                decoration: InputDecoration(labelText: context.l10n.workspace),
                items: [
                  for (final workspace in widget.workspaces)
                    DropdownMenuItem(
                      value: workspace.id,
                      child: Text(workspace.name),
                    ),
                ],
                onChanged: (id) => setState(() {
                  _workspaceId = id;
                  _collectionId = _firstCollection(id);
                }),
              ),
              const SizedBox(height: kSpaceMd),
              DropdownButtonFormField<String>(
                // Rebuilt per workspace, so its value always belongs to it.
                key: ValueKey('keep-import-collection-$_workspaceId'),
                initialValue: _collectionId,
                decoration: InputDecoration(labelText: context.l10n.collection),
                items: [
                  for (final collection in collections)
                    DropdownMenuItem(
                      value: collection.id,
                      child: Text(collection.name),
                    ),
                ],
                onChanged: (id) => setState(() => _collectionId = id),
              ),
              if (trashed > 0)
                CheckboxListTile(
                  contentPadding: kModalRowPadding,
                  shape: kRoundedShape,
                  value: _includeTrash,
                  title: Text(context.l10n.keepAlsoTrash(trashed)),
                  subtitle: Text(context.l10n.keepAlsoTrashHint),
                  onChanged: (checked) =>
                      setState(() => _includeTrash = checked ?? false),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton.icon(
          key: const Key('keep-import-confirm'),
          onPressed: _workspaceId == null || _collectionId == null
              ? null
              : () => Navigator.pop(
                  context,
                  KeepImportChoice(
                    workspaceId: _workspaceId!,
                    collectionId: _collectionId!,
                    trash: _includeTrash ? KeepTrash.include : KeepTrash.skip,
                  ),
                ),
          icon: const Icon(Icons.move_to_inbox_outlined),
          label: Text(context.l10n.keepImportButton),
        ),
      ],
    );
  }
}
