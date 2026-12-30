import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../l10n/l10n.dart';
import '../../theme.dart';
import '../small_spinner.dart';
import '../state_cross_fade.dart';

/// Run a settings probe (LLM test, notification test), folding transport
/// errors into the same `(ok, error)` shape the server reports.
Future<({bool ok, String? error})> runSettingsProbe(
  Future<({bool ok, String? error})> Function() probe,
) async {
  try {
    return await probe();
  } on ApiException catch (e) {
    return (ok: false, error: e.serverMessage);
  } catch (_) {
    return (ok: false, error: L10n.current.probeUnreachable);
  }
}

/// The "test this configuration" row shared by the settings config dialogs:
/// a probe button (spinner while [testing]) with the latest [result] beside
/// it. A null [onTest] disables the button.
class ProbeRow extends StatelessWidget {
  final bool testing;
  final ({bool ok, String? error})? result;
  final VoidCallback? onTest;
  final IconData icon;
  final String label;

  /// Shown when the probe succeeded (e.g. "Connected").
  final String successText;

  const ProbeRow({
    super.key,
    required this.testing,
    required this.result,
    required this.onTest,
    required this.icon,
    required this.label,
    required this.successText,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final result = this.result;
    return Row(
      children: [
        OutlinedButton.icon(
          onPressed: testing ? null : onTest,
          icon: testing ? const SmallSpinner(size: 16) : Icon(icon, size: 18),
          label: Text(label),
        ),
        const SizedBox(width: kSpaceMd),
        // Fades in beside the button, and cross-fades when a retest flips it.
        Expanded(
          child: StateCrossFade(
            state: result,
            alignment: AlignmentDirectional.centerStart,
            child: result == null
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      Icon(
                        result.ok ? Icons.check_circle : Icons.error_outline,
                        size: 18,
                        color: result.ok ? scheme.primary : scheme.error,
                      ),
                      const SizedBox(width: kSpaceInline),
                      Expanded(
                        child: Text(
                          result.ok
                              ? successText
                              : switch (result.error) {
                                  final String error =>
                                    context.l10n.probeFailedWith(error),
                                  null => context.l10n.probeFailed,
                                },
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: result.ok
                                    ? scheme.onSurfaceVariant
                                    : scheme.error,
                              ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}
