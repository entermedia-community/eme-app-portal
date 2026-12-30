import 'package:eme_app_sdk/eme_app_sdk.dart' show LibraryCollectionModel;
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/groups_provider.dart';

/// A square logo, or an icon when there is none (yet): the server needs a
/// moment to make the preview of a new one.
class LogoImage extends StatelessWidget {
  const LogoImage({super.key, required this.image, this.size = 36});

  LogoImage.of(LibraryCollectionModel group, {Key? key, double size = 36})
    : this(
        key: key,
        size: size,
        image: switch (groupLogoUrl(group)) {
          final url? => NetworkImage(url),
          null => null,
        },
      );

  final ImageProvider? image;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = Icon(
      Ph.usersThree,
      size: size * .55,
      color: scheme.onSurfaceVariant,
    );
    final image = this.image;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(size / 5),
        ),
        child: image == null
            ? fallback
            : Image(
                image: image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
