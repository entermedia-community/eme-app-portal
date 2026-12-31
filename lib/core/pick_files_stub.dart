import 'picked_file.dart';

/// Non-web fallback: there is no file dialog.
Future<List<PickedFile>> pickFiles() async => const [];
