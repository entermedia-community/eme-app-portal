import 'package:eme_app_sdk/eme_app_sdk.dart' show DioUtil;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'config.dart';
import 'theme/theme_mode.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DioUtil.init();
  await initSdk();
  final themeMode = await loadThemeMode();
  runApp(
    ProviderScope(
      // A failed request shows its error; it is not silently sent again.
      retry: (_, _) => null,
      overrides: [savedThemeModeProvider.overrideWithValue(themeMode)],
      child: const App(),
    ),
  );
}
