import 'package:flutter/material.dart';
import '../widgets/optional_feature_screen.dart';

class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context) => const OptionalFeatureScreen(
        title: 'Your time is private',
        feature: 'O2',
        icon: Icons.fingerprint,
        description:
            'An additional biometric or device-passcode app lock is not '
            'available in this version. This screen does not enable an app lock.',
      );
}
