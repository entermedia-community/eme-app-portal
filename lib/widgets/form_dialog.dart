import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Window width from which a form is a dialog over the page it belongs to.
/// Below it, the form fills the window.
const _dialogWidth = 720.0;

bool _isDialog(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= _dialogWidth;

/// Where a [formDialogPage] that is a sheet stands, at least [_sheetMargin]
/// from the sides of the window.
const _sheetCorner = Alignment.bottomLeft;
const _sheetWidth = 560.0;
const _sheetMargin = 24.0;

/// The page of a form route. One page type for every size, so a form being
/// filled in survives a resize.
///
/// With [sheet], it slides up from the bottom and stays in a corner instead of
/// opening in the middle.
Page<void> formDialogPage({
  required LocalKey key,
  required Widget child,
  bool sheet = false,
}) => CustomTransitionPage(
  key: key,
  opaque: false,
  fullscreenDialog: true, // a close button instead of a back arrow
  barrierDismissible: true, // Escape while no field has the focus
  barrierLabel: 'Close',
  barrierColor: sheet ? Colors.black12 : Colors.black54,
  transitionDuration: Duration(milliseconds: sheet ? 250 : 150),
  reverseTransitionDuration: Duration(milliseconds: sheet ? 150 : 100),
  transitionsBuilder: (_, animation, _, child) => sheet
      ? SlideTransition(
          position: animation.drive(
            Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).chain(CurveTween(curve: Curves.easeOutCubic)),
          ),
          child: child,
        )
      : FadeTransition(opacity: animation, child: child),
  child: _FormDialog(sheet: sheet, child: child),
);

class _FormDialog extends StatefulWidget {
  const _FormDialog({required this.sheet, required this.child});

  final bool sheet;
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

  /// Messages in the footer of the sheet, beside its button: elsewhere they
  /// would cover the button that has to be pressed again.
  SnackBarThemeData _sheetMessages(BuildContext context) {
    final free =
        MediaQuery.sizeOf(context).width - _sheetWidth - 2 * _sheetMargin;
    const side = _sheetMargin + 16;
    const button = 136;
    // Not a copy of the app's: its width would center them in the window.
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      insetPadding: EdgeInsets.fromLTRB(
        side + free * (_sheetCorner.x + 1) / 2,
        0,
        side + button + free * (1 - _sheetCorner.x) / 2,
        12,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dialog = _isDialog(context);
    final sheet = dialog && widget.sheet;
    void close() => Navigator.of(context).maybePop();
    // Its own messenger: messages show above the barrier, and not a second
    // time on the page behind it.
    final theme = Theme.of(context);
    return ScaffoldMessenger(
      child: Theme(
        data: sheet
            ? theme.copyWith(snackBarTheme: _sheetMessages(context))
            : theme,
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
                child: Align(
                  alignment: sheet ? _sheetCorner : Alignment.center,
                  child: Padding(
                    padding: sheet
                        ? const EdgeInsets.fromLTRB(
                            _sheetMargin,
                            _sheetMargin,
                            _sheetMargin,
                            0,
                          )
                        : EdgeInsets.all(dialog ? 24 : 0),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: sheet
                            ? _sheetWidth
                            : dialog
                            ? 640
                            : double.infinity,
                      ),
                      child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        elevation: sheet ? 12 : 0,
                        borderRadius: sheet
                            ? const BorderRadius.vertical(
                                top: Radius.circular(16),
                              )
                            : BorderRadius.circular(dialog ? 16 : 0),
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
      ),
    );
  }
}

/// Title, content and footer of a form: as high as its content in a dialog,
/// else as high as the window.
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
    final dialog = _isDialog(context);
    return Column(
      mainAxisSize: dialog ? MainAxisSize.min : MainAxisSize.max,
      children: [
        AppBar(title: Text(title)),
        Flexible(fit: dialog ? FlexFit.loose : FlexFit.tight, child: body),
        ?footer,
      ],
    );
  }
}
