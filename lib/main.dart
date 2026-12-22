import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DioUtil.init();
  await OpenI().initialize({
    'mediadb': '$emeServer/site/mediadb',
    'siteroot': emeServer,
    'catalogid': 'site/catalog',
  });
  runApp(const ProviderScope(child: App()));
}
