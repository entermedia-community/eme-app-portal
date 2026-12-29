import 'package:eme_app_sdk/eme_app_sdk.dart' show EmeAuthView;
import 'package:material_ui/material_ui.dart';

import '../../widgets/brand_logo.dart';

/// The page around the SDK's sign-in form. Change the branding here; the login
/// itself belongs to the SDK.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: const EmeAuthView(
                header: Align(
                  alignment: Alignment.centerLeft,
                  child: BrandLogo(height: 32),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
