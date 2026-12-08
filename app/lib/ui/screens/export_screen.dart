import 'package:flutter/material.dart';
import '../../core/routes.dart';
import '../widgets/optional_feature_screen.dart';

class ExportScreen extends StatelessWidget {
  const ExportScreen({super.key});

  @override
  Widget build(BuildContext context) => OptionalFeatureScreen(
        title: 'Export your hours',
        feature: 'O2',
        icon: Icons.ios_share,
        description:
            'PDF, CSV and JSON file export are not available in this version. '
            'No report or backup file will be generated from this screen.',
        action: OutlinedButton(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.importReview),
          child: const Text('View import availability'),
        ),
      );
}
