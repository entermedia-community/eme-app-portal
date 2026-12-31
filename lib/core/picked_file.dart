import 'dart:typed_data';

/// A file the user chose. It is not read before [read], so [size] can be
/// checked first.
class PickedFile {
  const PickedFile({
    required this.name,
    required this.size,
    required this.read,
  });

  final String name;
  final int size;
  final Future<Uint8List> Function() read;
}
