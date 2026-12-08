import 'package:flutter/material.dart';
import '../widgets/optional_feature_screen.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) => const OptionalFeatureScreen(
        title: 'Your work, in view',
        feature: 'O1',
        icon: Icons.bar_chart_outlined,
        description: 'Advanced statistics and charts are not available in this '
            'version. You can view recorded hours and earnings on Home and in History.',
      );
}
