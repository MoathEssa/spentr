import 'package:flutter/material.dart';
import '../widgets/optional_feature_screen.dart';

class ImportReviewScreen extends StatelessWidget {
  const ImportReviewScreen({super.key});

  @override
  Widget build(BuildContext context) => const OptionalFeatureScreen(
        title: 'Import a backup',
        feature: 'O2',
        icon: Icons.upload_file_outlined,
        description:
            'Importing shifts from a JSON backup is not available in this '
            'version. This screen does not read files or modify your saved shifts.',
      );
}
