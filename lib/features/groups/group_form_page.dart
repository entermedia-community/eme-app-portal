import 'package:eme_app_sdk/eme_app_sdk.dart' show LibraryCollectionModel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ph.dart';
import '../../providers/groups_provider.dart';
import '../../widgets/form_dialog.dart';
import '../../widgets/record_form.dart';
import '../../widgets/states.dart';
import 'group_logo.dart';

/// The group's chat.
String groupPath(String id) => '/groups/${Uri.encodeComponent(id)}';

/// The group's description and members.
String groupDetailsPath(String id) => '${groupPath(id)}/details';

/// The group's goals.
String groupGoalsPath(String id) => '${groupPath(id)}/goals';

/// Creates a group, or edits the one with [groupId].
class GroupFormPage extends ConsumerWidget {
  const GroupFormPage({super.key, this.groupId});

  final String? groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = groupId;
    if (id == null) return const _GroupForm();
    Widget page(Widget body) =>
        FormFrame.message(title: 'Edit group', message: body);
    return ref
        .watch(groupsProvider)
        .when(
          // A refresh must not throw away a form being filled in.
          skipError: true,
          skipLoadingOnReload: true,
          loading: () => page(const LoadingState()),
          error: (e, _) => page(
            ErrorState(
              title: 'Could not load the group',
              error: e,
              onRetry: () => ref.invalidate(groupsProvider),
            ),
          ),
          data: (groups) {
            final group = groups.where((g) => g.id == id).firstOrNull;
            return group == null
                ? page(
                    const EmptyState(
                      icon: Ph.usersThree,
                      title: 'You are not in this group',
                    ),
                  )
                : _GroupForm(group: group);
          },
        );
  }
}

class _GroupForm extends ConsumerStatefulWidget {
  const _GroupForm({this.group});

  final LibraryCollectionModel? group;

  @override
  ConsumerState<_GroupForm> createState() => _GroupFormState();
}

class _GroupFormState extends ConsumerState<_GroupForm> {
  late final _name = TextEditingController(text: widget.group?.name);
  late final _description = TextEditingController(
    text: widget.group?.displayDescription,
  );
  PickedLogo? _logo;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<String> _save() async {
    final groups = ref.read(groupsProvider.notifier);
    final name = _name.text.trim();
    final description = _description.text.trim();
    final id = widget.group?.id;
    if (id == null) {
      return groups.create(name: name, description: description, logo: _logo);
    }
    await groups.save(id, name: name, description: description, logo: _logo);
    return id;
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return RecordFormPage(
      title: group == null ? 'New group' : 'Edit group',
      saveLabel: group == null ? 'Create group' : 'Save changes',
      savedMessage: group == null ? 'Group created' : 'Group saved',
      onSave: _save,
      onSaved: (id) => context.go(groupDetailsPath(id)),
      sections: [
        FormSection('Group', [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name',
              helperText: 'Required',
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Name is required' : null,
          ),
          _LogoField(group: group, onPicked: (logo) => _logo = logo),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Description',
              alignLabelWithHint: true,
            ),
            maxLines: 4,
          ),
        ]),
      ],
    );
  }
}

/// A form field, so a chosen logo counts as an unsaved change.
class _LogoField extends ConsumerWidget {
  const _LogoField({required this.group, required this.onPicked});

  final LibraryCollectionModel? group;
  final ValueChanged<PickedLogo> onPicked;

  static const _maxBytes = 10 * 1024 * 1024;

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    FormFieldState<PickedLogo> field,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    void refuse(String message) {
      if (!messenger.mounted) return; // the form was closed meanwhile
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      final logo = await ref.read(logoPickerProvider)();
      if (logo == null || !field.mounted) return;
      if (!RegExp(
        r'\.(png|jpe?g|gif|webp)$',
        caseSensitive: false,
      ).hasMatch(logo.name)) {
        return refuse('Choose a PNG, JPG, GIF or WebP image');
      }
      if (logo.bytes.length > _maxBytes) {
        return refuse('Choose an image smaller than 10 MB');
      }
      field.didChange(logo);
      onPicked(logo);
    } catch (e) {
      refuse('Could not open the image: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => FormField<PickedLogo>(
    builder: (field) {
      final group = this.group;
      final logo = field.value;
      final hasLogo = logo != null || group?.logoUrl != null;
      return Row(
        children: [
          if (logo == null && group != null)
            LogoImage.of(group, size: 72)
          else
            LogoImage(
              size: 72,
              image: logo == null ? null : MemoryImage(logo.bytes),
            ),
          const SizedBox(width: 16),
          Flexible(
            child: OutlinedButton.icon(
              onPressed: () => _pick(context, ref, field),
              icon: const Icon(Ph.image, size: 18),
              label: Text(hasLogo ? 'Change logo' : 'Choose logo'),
            ),
          ),
        ],
      );
    },
  );
}
