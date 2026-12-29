import 'package:material_ui/material_ui.dart';

import '../config.dart';

/// The EME logo. Its dark green disappears on a dark background, so there it
/// takes the theme's light green.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 24});

  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Image.asset(
      'assets/images/eme-logo.png',
      height: height,
      semanticLabel: appTitle,
      color: theme.brightness == Brightness.dark
          ? theme.colorScheme.primary
          : null,
    );
  }
}
