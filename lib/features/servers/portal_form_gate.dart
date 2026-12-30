import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/portal_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/states.dart';

/// Loads the picklists and records a form needs before showing it.
class PortalFormGate extends ConsumerWidget {
  const PortalFormGate({super.key, required this.title, required this.builder});

  final String title;

  /// Returns null when the record to edit does not exist.
  final Widget? Function(PortalData portal) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget page(Widget body) => FormFrame.message(title: title, message: body);
    return ref
        .watch(portalDataProvider)
        .when(
          // A failed refresh must not throw away a form being filled in.
          skipError: true,
          loading: () => page(const LoadingState()),
          error: (e, _) => page(
            ErrorState(
              title: 'Could not load the form',
              error: e,
              onRetry: () => ref.invalidate(portalDataProvider),
            ),
          ),
          data: (portal) =>
              builder(portal) ??
              page(
                const EmptyState(
                  icon: Ph.database,
                  title: 'This record does not exist',
                ),
              ),
        );
  }
}
