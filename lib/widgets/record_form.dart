import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/ph.dart';
import 'form_dialog.dart';
import 'states.dart';

/// True while the open form has changes that are not saved. The form routes
/// ask before leaving (`confirmLeave` in router.dart).
final unsavedChangesProvider = NotifierProvider<UnsavedChanges, bool>(
  UnsavedChanges.new,
);

class UnsavedChanges extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

/// Asks whether what was typed may be thrown away.
Future<bool> confirmDiscard(
  BuildContext context, {
  String title = 'Discard changes?',
  String message = 'Your changes are not saved.',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    ) ??
    false;

/// A group of fields, with a title unless that is empty.
class FormSection {
  const FormSection(this.title, this.fields);

  final String title;
  final List<Widget> fields;
}

/// Frame around a create or edit form: grouped fields, and a save button that
/// stays in view.
class RecordFormPage extends ConsumerStatefulWidget {
  const RecordFormPage({
    super.key,
    required this.title,
    required this.saveLabel,
    required this.savedMessage,
    required this.sections,
    required this.onSave,
    this.onSaved,
    this.onUnsaved,
    this.saveIcon = Ph.floppyDisk,
    this.savingLabel = 'Saving...',
    this.failedMessage = 'Could not save',
  });

  final String title;
  final String saveLabel;
  final IconData saveIcon;
  final String savingLabel;

  /// Shown before the error.
  final String failedMessage;
  final String savedMessage;
  final List<FormSection> sections;

  /// Saves and returns the record's id.
  final Future<String> Function() onSave;

  /// Where to go afterwards; by default back.
  final void Function(String id)? onSaved;

  /// Told about unsaved changes instead of [unsavedChangesProvider], by a form
  /// that stays open when the user goes to another page.
  final ValueChanged<bool>? onUnsaved;

  @override
  ConsumerState<RecordFormPage> createState() => _RecordFormPageState();
}

class _RecordFormPageState extends ConsumerState<RecordFormPage> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  void _setUnsaved(bool value) {
    final onUnsaved = widget.onUnsaved;
    onUnsaved == null
        ? ref.read(unsavedChangesProvider.notifier).set(value)
        : onUnsaved(value);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    // Of the page behind the form, which stays.
    final pageMessenger = ScaffoldMessenger.of(
      Navigator.of(context, rootNavigator: true).context,
    );
    setState(() => _saving = true);
    try {
      final id = await widget.onSave();
      if (!mounted) return;
      _setUnsaved(false);
      pageMessenger.showSnackBar(SnackBar(content: Text(widget.savedMessage)));
      final onSaved = widget.onSaved;
      onSaved == null ? context.pop() : onSaved(id);
    } catch (e) {
      (mounted ? messenger : pageMessenger).showSnackBar(
        SnackBar(content: Text('${widget.failedMessage}: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget centered(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: child,
      ),
    );

    return FormFrame(
      title: widget.title,
      body: Form(
        key: _formKey,
        onChanged: () => _setUnsaved(true),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: centered(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in widget.sections) ...[
                  if (section.title.isNotEmpty) ...[
                    Text(section.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 16),
                  ],
                  for (final field in section.fields) ...[
                    field,
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ),
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Divider(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Align(
                    alignment: Alignment.centerRight,
                    heightFactor: 1,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: BusyIcon(widget.saveIcon, busy: _saving),
                      label: Text(
                        _saving ? widget.savingLabel : widget.saveLabel,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
