import 'package:flutter/material.dart';

import '../theme.dart';
import 'app_logo.dart';
import 'screen_width.dart';

/// The page someone meets before they are signed in: the logo over [form],
/// which is wrapped in a card on wide screens and spans a phone edge to edge,
/// so the inputs get all the available space.
class AuthPage extends StatelessWidget {
  final Widget form;

  /// Shown under the form, outside its card.
  final Widget? footer;

  const AuthPage({super.key, required this.form, this.footer});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isWide = MediaQuery.sizeOf(context).width >= kWideBreakpoint;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 24 : 20,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isWide ? 400 : double.infinity,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppLogo(size: 72),
                  const SizedBox(height: 20),
                  Text(
                    'Skippy',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: isWide
                        ? const EdgeInsets.all(24)
                        : EdgeInsets.zero,
                    decoration: isWide
                        ? BoxDecoration(
                            color: scheme.surface,
                            borderRadius: kBorderRadius,
                            border: Border.all(color: scheme.outlineVariant),
                          )
                        : null,
                    child: form,
                  ),
                  if (footer case final footer?) ...[
                    const SizedBox(height: kSpaceLg),
                    footer,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
