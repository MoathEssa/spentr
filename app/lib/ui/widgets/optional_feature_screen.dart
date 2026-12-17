import 'package:flutter/material.dart';

/// Honest final-build status for optional work that has not been implemented.
class OptionalFeatureScreen extends StatelessWidget {
  const OptionalFeatureScreen({
    super.key,
    required this.title,
    required this.feature,
    required this.description,
    required this.icon,
    this.action,
  });

  final String title;
  final String feature;
  final String description;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 56,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Not completed',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Optional feature $feature',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 12),
                  Text(description, textAlign: TextAlign.center),
                  if (action != null) ...[const SizedBox(height: 24), action!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
