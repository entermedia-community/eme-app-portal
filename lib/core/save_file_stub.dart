import 'dart:typed_data';

/// Non-web fallback: browser downloads are not available.
void saveFile(String name, Uint8List bytes) {}
