import 'package:eme_app_sdk/eme_app_sdk.dart' show currentUserProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The email being written. What is typed is in the window itself, which stays
/// open while the user goes to other pages.
class ComposeDraft {
  const ComposeDraft({
    required this.id,
    this.contactId,
    this.minimized = false,
    this.changed = false,
    this.sending = false,
  });

  /// Another one for every new email.
  final int id;

  /// Who it was started for.
  final String? contactId;
  final bool minimized;

  /// The user typed something that closing would throw away.
  final bool changed;
  final bool sending;

  ComposeDraft copyWith({bool? minimized, bool? changed, bool? sending}) =>
      ComposeDraft(
        id: id,
        contactId: contactId,
        minimized: minimized ?? this.minimized,
        changed: changed ?? this.changed,
        sending: sending ?? this.sending,
      );
}

/// Null when no email is being written.
final composeProvider = NotifierProvider<ComposeNotifier, ComposeDraft?>(
  ComposeNotifier.new,
);

class ComposeNotifier extends Notifier<ComposeDraft?> {
  int _lastId = 0;

  @override
  ComposeDraft? build() {
    // Gone when the user signs out.
    ref.watch(currentUserProvider.select((user) => user?.username));
    return null;
  }

  /// Replaces the current draft.
  void start([String? contactId]) =>
      state = ComposeDraft(id: ++_lastId, contactId: contactId);

  void setMinimized(bool value) => state = state?.copyWith(minimized: value);

  void setChanged(bool value) {
    if (state?.changed != value) state = state?.copyWith(changed: value);
  }

  void setSending(bool value) => state = state?.copyWith(sending: value);

  void close() => state = null;
}
