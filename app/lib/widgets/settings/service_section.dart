import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/l10n.dart';
import '../../models/account_service.dart';
import '../../state/settings_store.dart';
import '../../theme.dart';
import '../form_dialog.dart';
import 'probe_row.dart';

/// Whose service this account uses: its own, the server's, or none.
String serviceSummary(BuildContext context, AccountService service) {
  final settings = context.watch<SettingsStore>();
  if (service.configuredIn(settings.serviceValues)) {
    final url = settings.serviceValues[service.urlKey] ?? '';
    final host = Uri.tryParse(url)?.host ?? '';
    return context.l10n.serviceYours(host.isEmpty ? url : host);
  }
  return settings.serverHas(service)
      ? context.l10n.serviceFromServer
      : context.l10n.serviceNotSetUp;
}

/// Summary row for one of the account's services; taps into its dialog.
class ServiceConfigTile extends StatelessWidget {
  final AccountService service;
  final IconData icon;

  /// The service's own name when null.
  final String? title;

  const ServiceConfigTile({
    super.key,
    required this.service,
    required this.icon,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title ?? service.title),
      subtitle: Text(serviceSummary(context, service)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _ServiceConfigDialog.show(context, service),
    );
  }
}

/// Address, key and model of one service, with a connection test over what is
/// typed. An empty address goes back to the server's service, or to none.
class _ServiceConfigDialog extends StatefulWidget {
  final AccountService service;

  const _ServiceConfigDialog({required this.service});

  static Future<void> show(BuildContext context, AccountService service) {
    final settings = context.read<SettingsStore>();
    return showFormDialog<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(
        value: settings,
        child: _ServiceConfigDialog(service: service),
      ),
    );
  }

  @override
  State<_ServiceConfigDialog> createState() => _ServiceConfigDialogState();
}

class _ServiceConfigDialogState extends State<_ServiceConfigDialog> {
  late final Map<String, TextEditingController> _fields;
  late String _type;
  bool _testing = false;
  ({bool ok, String? error})? _testResult;

  AccountService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    final values = context.read<SettingsStore>().serviceValues;
    _type = values[AccountService.typeKey] ?? '';
    // Both speech types' fields, so switching back and forth loses nothing.
    final keys = {
      for (final type in ['', AccountService.whisperType])
        for (final field in _service.fieldsFor({AccountService.typeKey: type}))
          field.key,
    };
    _fields = {
      for (final key in keys)
        key: TextEditingController(text: values[key])
          ..addListener(_fieldChanged),
    };
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fieldChanged() => setState(() {});

  Map<String, String> get _values => {
    for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
    if (_service == AccountService.transcription) AccountService.typeKey: _type,
  };

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    final api = context.read<SettingsStore>().api;
    final values = _values;
    final result = await runSettingsProbe(
      () => api.testService(_service, values),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _testing = false;
      _testResult = result;
    });
  }

  void _save() {
    context.read<SettingsStore>().setServiceValues(_values);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final serverHas = context.read<SettingsStore>().serverHas(_service);
    final values = _values;
    final complete = _service.configuredIn(values);
    final intro = serverHas ? l10n.serviceIntroServer : l10n.serviceIntro;
    final cleared = values[_service.urlKey]!.isEmpty;
    return FormDialog(
      title: Text(_service.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // No page of its own says what this one is for.
            _service == AccountService.imageText
                ? '${l10n.settingsTextInImagesHint}. $intro'
                : intro,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: kSpaceLg),
          if (_service == AccountService.transcription) ...[
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: '', label: Text(l10n.serviceOpenAi)),
                const ButtonSegment(
                  value: AccountService.whisperType,
                  label: Text('Whisper'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (choice) => setState(() {
                _type = choice.first;
                _testResult = null;
              }),
              showSelectedIcon: false,
            ),
            const SizedBox(height: kSpaceLg),
          ],
          for (final field in _service.fieldsFor(values)) ...[
            TextField(
              key: ValueKey(field.key),
              controller: _fields[field.key],
              obscureText: field.obscure,
              decoration: InputDecoration(
                labelText: field.label,
                hintText: field.hint,
                helperText: field.helper,
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: kSpaceMd),
          ],
          const SizedBox(height: kSpaceXs),
          ProbeRow(
            testing: _testing,
            result: _testResult,
            onTest: complete ? _test : null,
            icon: Icons.bolt_outlined,
            label: l10n.testConnection,
            successText: l10n.connected,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: complete || cleared ? _save : null,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
