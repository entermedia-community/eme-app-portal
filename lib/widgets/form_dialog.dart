import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Window width from which a form is a dialog over the page it belongs to.
/// Below it, the form fills the window.
const _dialogWidth = 720.0;

bool _isDialog(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= _dialogWidth;

/// The page of a form route. One page type for every size, so a form being
/// filled in survives a resize.
Page<void> formDialogPage({required LocalKey key, required Widget child}) =>
    CustomTransitionPage(
      key: key,
      opaque: false,
      fullscreenDialog: true, // a close button instead of a back arrow
      barrierDismissible: true, // Escape while no field has the focus
      barrierLabel: 'Close',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 150),
      reverseTransitionDuration: const Duration(milliseconds: 100),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      child: _FormDialog(child: child),
    );

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.child});

  final Widget child;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_keepFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_keepFocus);
    super.dispose();
  }

  /// Opened by its address, the page behind it takes the focus once it has
  /// loaded. Take it back, or Tab and Escape work on that page.
  void _keepFocus() {
    final focus = FocusManager.instance;
    // The root has the focus while the window does not.
    if (!mounted || focus.primaryFocus == focus.rootScope) return;
    final scope = FocusScope.of(context);
    if (!scope.hasFocus && (ModalRoute.of(context)?.isCurrent ?? false)) {
      scope.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dialog = _isDialog(context);
    void close() => Navigator.of(context).maybePop();
    // Its own messenger: messages show above the barrier, and not a second
    // time on the page behind it.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(child: ModalBarrier(onDismiss: close)),
            SafeArea(
              left: dialog,
              top: dialog,
              right: dialog,
              bottom: dialog,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(dialog ? 24 : 0),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: dialog ? 640 : double.infinity,
                    ),
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(dialog ? 16 : 0),
                      clipBehavior: Clip.antiAlias,
                      // Escape in a field; the scaffold keeps it from the route.
                      child: Actions(
                        actions: {
                          DismissIntent: CallbackAction<DismissIntent>(
                            onInvoke: (_) => close(),
                          ),
                        },
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title, content and footer of a form: as high as its content in a dialog,
/// else as high as the window. With an empty title it is part of another frame,
/// which it fills.
class FormFrame extends StatelessWidget {
  const FormFrame({
    super.key,
    required this.title,
    required this.body,
    this.footer,
  });

  /// For a [message] such as a spinner or an error instead of the form.
  FormFrame.message({Key? key, required String title, required Widget message})
    : this(
        key: key,
        title: title,
        body: Builder(
          builder: (context) =>
              SizedBox(height: _isDialog(context) ? 280 : null, child: message),
        ),
      );

  final String title;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final dialog = title.isNotEmpty && _isDialog(context);
    return Column(
      mainAxisSize: dialog ? MainAxisSize.min : MainAxisSize.max,
      children: [
        if (title.isNotEmpty) AppBar(title: Text(title)),
        Flexible(fit: dialog ? FlexFit.loose : FlexFit.tight, child: body),
        ?footer,
      ],
    );
  }
}
