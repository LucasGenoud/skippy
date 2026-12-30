import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_client.dart';
import '../../l10n/l10n.dart';
import '../../models/note.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../form_dialog.dart';
import 'managed_note.dart';
import 'probe_row.dart';

/// Summary row for the user's LLM endpoint; taps into the config dialog.
/// There is no server capability involved, availability is purely whether
/// the user has configured an endpoint and model.
class LlmConfigTile extends StatelessWidget {
  const LlmConfigTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final managed = llmManaged(settings);
    return ListTile(
      leading: const Icon(Icons.dns_outlined),
      title: Text(context.l10n.llmConnection),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(llmSummary(settings) ?? context.l10n.llmNotConfigured),
          if (managed) const ManagedNote(),
        ],
      ),
      trailing: Icon(managed ? Icons.lock_outline : Icons.chevron_right),
      onTap: () => _LlmConfigDialog.show(context),
    );
  }
}

class LlmBehaviorTile extends StatelessWidget {
  const LlmBehaviorTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    return ListTile(
      leading: const Icon(Icons.tune),
      title: Text(context.l10n.llmBehavior),
      subtitle: Text(
        settings.llmPrompt.isEmpty
            ? context.l10n.llmBehaviorDefault
            : context.l10n.llmBehaviorCustom,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _LlmBehaviorDialog.show(context),
    );
  }
}

class LlmRewriteTasksTile extends StatelessWidget {
  const LlmRewriteTasksTile({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<SettingsStore>().llmRewriteTasks;
    return ListTile(
      leading: const Icon(Icons.auto_fix_high_outlined),
      title: Text(context.l10n.llmRewriteTasks),
      subtitle: Text(context.l10n.llmTaskCount(tasks.length)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _LlmRewriteTasksDialog.show(context),
    );
  }
}

/// Which rewrite task the server runs on each new audio transcript in the
/// workspaces this user owns. A task deleted since reads as off.
class LlmTranscriptTaskTile extends StatelessWidget {
  const LlmTranscriptTaskTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    final l10n = context.l10n;
    final tasks = settings.llmRewriteTasks;
    final chosen = tasks.any((task) => task.id == settings.llmTranscriptTask)
        ? settings.llmTranscriptTask
        : '';
    return ListTile(
      leading: const Icon(Icons.auto_fix_high_outlined),
      title: Text(l10n.llmTranscriptTask),
      subtitle: Text(l10n.llmTranscriptTaskHint),
      trailing: DropdownButton<String>(
        value: chosen,
        underline: const SizedBox.shrink(),
        onChanged: (taskId) {
          if (taskId != null) {
            settings.setLlmTranscriptTask(taskId);
          }
        },
        items: [
          DropdownMenuItem(value: '', child: Text(l10n.llmTranscriptTaskOff)),
          for (final task in tasks)
            DropdownMenuItem(value: task.id, child: Text(task.label)),
        ],
      ),
    );
  }
}

class _LlmRewriteTasksDialog extends StatefulWidget {
  const _LlmRewriteTasksDialog();

  static Future<void> show(BuildContext context) {
    final settings = context.read<SettingsStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: settings,
        child: const _LlmRewriteTasksDialog(),
      ),
    );
  }

  @override
  State<_LlmRewriteTasksDialog> createState() => _LlmRewriteTasksDialogState();
}

class _LlmRewriteTasksDialogState extends State<_LlmRewriteTasksDialog> {
  late List<NoteRewriteTask> _tasks;

  @override
  void initState() {
    super.initState();
    _tasks = [...context.read<SettingsStore>().llmRewriteTasks];
  }

  Future<void> _edit([int? index]) async {
    final task = await _LlmRewriteTaskDialog.show(
      context,
      index == null ? null : _tasks[index],
    );
    if (task == null || !mounted) return;
    setState(() {
      if (index == null) {
        _tasks.add(task);
      } else {
        _tasks[index] = task;
      }
    });
  }

  void _save() {
    context.read<SettingsStore>().setLlmRewriteTasks(_tasks);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: Text(context.l10n.llmRewriteTasks),
    width: 520,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.llmRewriteTasksHint),
        const SizedBox(height: kSpaceMd),
        for (var i = 0; i < _tasks.length; i++)
          ListTile(
            contentPadding: kModalRowPadding,
            shape: kRoundedShape,
            title: Text(_tasks[i].label),
            subtitle: Text(
              _tasks[i].prompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => _edit(i),
            trailing: IconButton(
              tooltip: context.l10n.llmRemoveTask(_tasks[i].label),
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _tasks.removeAt(i)),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _edit,
          icon: const Icon(Icons.add),
          label: Text(context.l10n.llmAddTask),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(context.l10n.save)),
    ],
  );
}

class _LlmRewriteTaskDialog extends StatefulWidget {
  final NoteRewriteTask? task;

  const _LlmRewriteTaskDialog(this.task);

  static Future<NoteRewriteTask?> show(
    BuildContext context,
    NoteRewriteTask? task,
  ) => showFormDialog<NoteRewriteTask>(
    context,
    builder: (_) => _LlmRewriteTaskDialog(task),
  );

  @override
  State<_LlmRewriteTaskDialog> createState() => _LlmRewriteTaskDialogState();
}

class _LlmRewriteTaskDialogState extends State<_LlmRewriteTaskDialog> {
  late final TextEditingController _name;
  late final TextEditingController _prompt;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.task?.name ?? '');
    _prompt = TextEditingController(text: widget.task?.prompt ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _prompt.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final prompt = _prompt.text.trim();
    if (name.isEmpty || prompt.isEmpty) return;
    Navigator.pop(
      context,
      NoteRewriteTask(
        id:
            widget.task?.id ??
            'custom-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        prompt: prompt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: Text(
      widget.task == null
          ? context.l10n.llmAddRewriteTask
          : context.l10n.llmEditRewriteTask,
    ),
    width: 520,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 64,
          decoration: InputDecoration(labelText: context.l10n.llmTaskName),
        ),
        const SizedBox(height: kSpaceMd),
        TextField(
          controller: _prompt,
          minLines: 5,
          maxLines: 12,
          maxLength: 4000,
          decoration: InputDecoration(labelText: context.l10n.llmPrompt),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(context.l10n.save)),
    ],
  );
}

class _LlmBehaviorDialog extends StatefulWidget {
  const _LlmBehaviorDialog();

  static Future<void> show(BuildContext context) {
    final settings = context.read<SettingsStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: settings,
        child: const _LlmBehaviorDialog(),
      ),
    );
  }

  @override
  State<_LlmBehaviorDialog> createState() => _LlmBehaviorDialogState();
}

class _LlmBehaviorDialogState extends State<_LlmBehaviorDialog> {
  late final TextEditingController _prompt;
  late bool _create;
  late bool _edit;
  late bool _organize;
  late bool _autoSummarizeLinks;
  late UrlSummaryLength _linkSummaryLength;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsStore>();
    _prompt = TextEditingController(text: settings.llmPrompt);
    _create = settings.llmChatCreateEnabled;
    _edit = settings.llmChatEditEnabled;
    _organize = settings.llmChatOrganizeEnabled;
    _autoSummarizeLinks = settings.autoSummarizeLinks;
    _linkSummaryLength = settings.linkSummaryLength;
  }

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  void _save() {
    context.read<SettingsStore>().setLlmBehavior(
      prompt: _prompt.text,
      create: _create,
      edit: _edit,
      organize: _organize,
    );
    context.read<SettingsStore>().setLinkSummarySettings(
      automatically: _autoSummarizeLinks,
      length: _linkSummaryLength,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: Text(context.l10n.llmBehavior),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _prompt,
          minLines: 3,
          maxLines: 6,
          maxLength: 4000,
          decoration: InputDecoration(
            labelText: context.l10n.llmCustomInstructions,
            hintText: context.l10n.llmCustomInstructionsExample,
            helperText: context.l10n.llmCustomInstructionsHint,
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: kSpaceSm),
        CheckboxListTile(
          contentPadding: kModalRowPadding,
          shape: kRoundedShape,
          title: Text(context.l10n.llmSummarizeLinks),
          subtitle: Text(context.l10n.llmSummarizeLinksHint),
          value: _autoSummarizeLinks,
          onChanged: (value) =>
              setState(() => _autoSummarizeLinks = value ?? false),
        ),
        DropdownButtonFormField<UrlSummaryLength>(
          initialValue: _linkSummaryLength,
          decoration: InputDecoration(labelText: context.l10n.llmSummaryLength),
          items: [
            DropdownMenuItem(
              value: UrlSummaryLength.short,
              child: Text(context.l10n.llmSummaryBrief),
            ),
            DropdownMenuItem(
              value: UrlSummaryLength.medium,
              child: Text(context.l10n.llmSummaryStandard),
            ),
            DropdownMenuItem(
              value: UrlSummaryLength.long,
              child: Text(context.l10n.llmSummaryDetailed),
            ),
          ],
          onChanged: (value) => setState(() => _linkSummaryLength = value!),
        ),
        const SizedBox(height: kSpaceSm),
        CheckboxListTile(
          contentPadding: kModalRowPadding,
          shape: kRoundedShape,
          title: Text(context.l10n.llmCreateNotes),
          value: _create,
          onChanged: (value) => setState(() => _create = value ?? false),
        ),
        CheckboxListTile(
          contentPadding: kModalRowPadding,
          shape: kRoundedShape,
          title: Text(context.l10n.llmEditContent),
          value: _edit,
          onChanged: (value) => setState(() => _edit = value ?? false),
        ),
        CheckboxListTile(
          contentPadding: kModalRowPadding,
          shape: kRoundedShape,
          title: Text(context.l10n.llmOrganize),
          subtitle: Text(context.l10n.llmOrganizeHint),
          value: _organize,
          onChanged: (value) => setState(() => _organize = value ?? false),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _save, child: Text(context.l10n.save)),
    ],
  );
}

/// Are any of the LLM config fields (endpoint/key/model) server-managed?
/// "model @ host", or null with no provider set up.
String? llmSummary(SettingsStore settings) {
  if (!settings.llmConfigured) {
    return null;
  }
  final host = Uri.tryParse(settings.llmBaseUrl)?.host ?? '';
  return '${settings.llmModel} @ ${host.isEmpty ? settings.llmBaseUrl : host}';
}

/// Whether the server pins any part of the provider.
bool llmManaged(SettingsStore s) =>
    s.isManaged('llm_base_url') ||
    s.isManaged('llm_api_key') ||
    s.isManaged('llm_model');

/// Endpoint / API key / model editor with a connection probe. Testing uses
/// the current field values (not the saved settings), so the config can be
/// validated before Save.
class _LlmConfigDialog extends StatefulWidget {
  const _LlmConfigDialog();

  static Future<void> show(BuildContext context) {
    final settings = context.read<SettingsStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: settings,
        child: const _LlmConfigDialog(),
      ),
    );
  }

  @override
  State<_LlmConfigDialog> createState() => _LlmConfigDialogState();
}

class _LlmConfigDialogState extends State<_LlmConfigDialog> {
  late final TextEditingController _url;
  late final TextEditingController _key;
  late final TextEditingController _model;
  bool _testing = false;
  ({bool ok, String? error})? _testResult;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsStore>();
    _url = TextEditingController(text: settings.llmBaseUrl);
    _key = TextEditingController(text: settings.llmApiKey);
    _model = TextEditingController(text: settings.llmModel);
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final api = context.read<SettingsStore>().api;
    final result = await runSettingsProbe(
      () => api.testLlm(
        baseUrl: _url.text.trim(),
        apiKey: _key.text.trim(),
        model: _model.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = result;
    });
  }

  void _save() {
    context.read<SettingsStore>().setLlmConfig(
      baseUrl: _url.text,
      apiKey: _key.text,
      model: _model.text,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<SettingsStore>();
    final urlManaged = settings.isManaged('llm_base_url');
    final keyManaged = settings.isManaged('llm_api_key');
    final modelManaged = settings.isManaged('llm_model');
    return FormDialog(
      title: Text(context.l10n.llmProvider),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _url,
            enabled: !urlManaged,
            decoration: InputDecoration(
              labelText: context.l10n.llmServerUrl,
              hintText: 'http://localhost:11434/v1',
              helperText: urlManaged
                  ? context.l10n.setByServer
                  : context.l10n.llmServerUrlHint,
              helperMaxLines: 2,
              suffixIcon: urlManaged
                  ? const Icon(Icons.lock_outline, size: 18)
                  : null,
            ),
          ),
          const SizedBox(height: kSpaceMd),
          TextField(
            controller: _key,
            enabled: !keyManaged,
            obscureText: !keyManaged,
            decoration: InputDecoration(
              labelText: context.l10n.llmApiKey,
              // The server never sends a managed key's value, so show a
              // masked placeholder rather than an empty field.
              hintText: keyManaged ? context.l10n.llmApiKeyManaged : null,
              helperText: keyManaged
                  ? context.l10n.setByServer
                  : context.l10n.llmApiKeyHint,
              suffixIcon: keyManaged
                  ? const Icon(Icons.lock_outline, size: 18)
                  : null,
            ),
          ),
          const SizedBox(height: kSpaceMd),
          TextField(
            controller: _model,
            enabled: !modelManaged,
            decoration: InputDecoration(
              labelText: context.l10n.embedModel,
              hintText: 'gpt-5-mini, llama3.1, …',
              helperText: modelManaged ? context.l10n.setByServer : null,
              suffixIcon: modelManaged
                  ? const Icon(Icons.lock_outline, size: 18)
                  : null,
            ),
          ),
          const SizedBox(height: kSpaceLg),
          ProbeRow(
            testing: _testing,
            result: _testResult,
            onTest: _test,
            icon: Icons.bolt_outlined,
            label: context.l10n.testConnection,
            successText: context.l10n.connected,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(context.l10n.save)),
      ],
    );
  }
}
