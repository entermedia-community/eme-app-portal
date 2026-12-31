import 'package:material_ui/material_ui.dart';

/// Meaning of a status, independent of its color.
enum StatusTone { positive, info, warning, danger, neutral }

/// Text and background color per [StatusTone]; see `StatusBadge`.
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors(this._colors);

  final Map<StatusTone, (Color text, Color background)> _colors;

  Color text(StatusTone tone) => _colors[tone]!.$1;
  Color background(StatusTone tone) => _colors[tone]!.$2;

  static const light = StatusColors({
    StatusTone.positive: (Color(0xFF1B5E20), Color(0xFFDDF1DE)),
    StatusTone.info: (Color(0xFF0D4A85), Color(0xFFDCEBFA)),
    StatusTone.warning: (Color(0xFF7A4100), Color(0xFFFDE9CC)),
    StatusTone.danger: (Color(0xFF9B1C1C), Color(0xFFFBE0DE)),
    StatusTone.neutral: (Color(0xFF4A4D47), Color(0xFFE8E9E6)),
  });

  static const dark = StatusColors({
    StatusTone.positive: (Color(0xFF9FDCA3), Color(0xFF1E3A21)),
    StatusTone.info: (Color(0xFF9CCBF7), Color(0xFF17324C)),
    StatusTone.warning: (Color(0xFFF6C583), Color(0xFF43300F)),
    StatusTone.danger: (Color(0xFFF7ACA6), Color(0xFF4B1F1D)),
    StatusTone.neutral: (Color(0xFFC6C8C2), Color(0xFF343632)),
  });

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>()!;

  @override
  StatusColors copyWith() => this;

  @override
  StatusColors lerp(StatusColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// Fill, border and inner lines of a goal card.
typedef GoalSurface = ({Color fill, Color border, Color line});

/// A role on a task: its label, and the darker or lighter part with the count.
typedef RoleColors = ({Color text, Color fill, Color action});

/// The colors people know from the goals on the website. The border tells the
/// priority: blue is normal, yellow is high and gray is low.
class GoalColors extends ThemeExtension<GoalColors> {
  const GoalColors({
    required this._levels,
    required this._other,
    required this._done,
    required this.task,
    required this.role,
    required this.myRole,
    required this.myDoneRole,
    required this.due,
    required this.add,
    required this.resolve,
    required this.check,
  });

  final Map<String, GoalSurface> _levels;
  final GoalSurface _other;
  final GoalSurface _done;

  /// Behind a task that is still to do.
  final Color task;
  final RoleColors role;

  /// A role of the user, on a task to do and on a completed one.
  final RoleColors myRole;
  final RoleColors myDoneRole;

  /// Text and fill.
  final (Color, Color) due;
  final (Color, Color) add;
  final (Color, Color) resolve;

  /// The icon that resolves a task.
  final Color check;

  /// By ticketlevel id; a completed goal is green at any level.
  GoalSurface surface(String? level, {bool done = false}) =>
      done ? _done : _levels[level] ?? _other;

  static const light = GoalColors(
    levels: {
      '1': (
        fill: Color(0xFFEDF6FF),
        border: Color(0xFF4BACFF),
        line: Color(0xFFBEE1FF),
      ),
      '2': (
        fill: Color(0xFFFFF8E0),
        border: Color(0xFFFFC509),
        line: Color(0xFFFFE599),
      ),
      '3': (
        fill: Color(0xFFF2F2F2),
        border: Color(0xFFBDBDBD),
        line: Color(0xFFDADADA),
      ),
    },
    other: (
      fill: Colors.white,
      border: Color(0xFFDCDDD9),
      line: Color(0xFFDCDDD9),
    ),
    done: (
      fill: Color(0xFFDDFFDD),
      border: Color(0xFF7FE08B),
      line: Color(0xFF9FEFAA),
    ),
    task: Colors.white,
    role: (
      text: Color(0xFF444444),
      fill: Color(0xFFCFCFCF),
      action: Color(0xFFC4C4C4),
    ),
    myRole: (
      text: Colors.white,
      fill: Color(0xFFBB4747),
      action: Color(0xFFC25050),
    ),
    myDoneRole: (
      text: Colors.white,
      fill: Color(0xFF37752F),
      action: Color(0xFF418039),
    ),
    due: (Color(0xFF3D2E00), Color(0xFFFFC509)),
    add: (Colors.white, Color(0xFF1F6BE0)),
    resolve: (Color(0xFF06352A), Color(0xFF45C9A5)),
    check: Color(0xFF2E7D32),
  );

  static const dark = GoalColors(
    levels: {
      '1': (
        fill: Color(0xFF13202E),
        border: Color(0xFF4B9FEA),
        line: Color(0xFF27445F),
      ),
      '2': (
        fill: Color(0xFF2A2310),
        border: Color(0xFFD9A514),
        line: Color(0xFF5A4A1A),
      ),
      '3': (
        fill: Color(0xFF242523),
        border: Color(0xFF858882),
        line: Color(0xFF434540),
      ),
    },
    other: (
      fill: Color(0xFF1A1B19),
      border: Color(0xFF3A3C37),
      line: Color(0xFF3A3C37),
    ),
    done: (
      fill: Color(0xFF15271A),
      border: Color(0xFF4FA35A),
      line: Color(0xFF2C5233),
    ),
    task: Color(0xFF141513),
    role: (
      text: Color(0xFFE5E6E2),
      fill: Color(0xFF3D3F3B),
      action: Color(0xFF4B4D48),
    ),
    myRole: (
      text: Colors.white,
      fill: Color(0xFFB04040),
      action: Color(0xFFBF4D4D),
    ),
    myDoneRole: (
      text: Colors.white,
      fill: Color(0xFF37752F),
      action: Color(0xFF418039),
    ),
    due: (Color(0xFF2E2200), Color(0xFFE5B01A)),
    add: (Colors.white, Color(0xFF2A6FDB)),
    resolve: (Color(0xFF04291F), Color(0xFF3DB593)),
    check: Color(0xFF94E594),
  );

  static GoalColors of(BuildContext context) =>
      Theme.of(context).extension<GoalColors>()!;

  @override
  GoalColors copyWith() => this;

  @override
  GoalColors lerp(GoalColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// The app's look. Pages take colors and text styles from `Theme.of(context)`,
/// never fixed values, so a rebrand only touches this file.
abstract final class AppTheme {
  /// The green of the EME logo.
  static const seed = Color(0xFF405F00);

  static ThemeData light() => _build(
    ColorScheme.fromSeed(seedColor: seed).copyWith(
      primary: const Color(0xFF476800),
      onPrimary: Colors.white,
      surface: const Color(0xFFFAFAF9),
      onSurface: const Color(0xFF1B1C1A),
      onSurfaceVariant: const Color(0xFF55584F),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF5F5F3),
      surfaceContainer: const Color(0xFFF0F0EE),
      surfaceContainerHigh: const Color(0xFFEAEAE8),
      surfaceContainerHighest: const Color(0xFFE4E4E2),
      outline: const Color(0xFF75786F),
      outlineVariant: const Color(0xFFDCDDD9),
    ),
    StatusColors.light,
    GoalColors.light,
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark).copyWith(
      primary: const Color(0xFFB1D66B),
      onPrimary: const Color(0xFF1D3300),
      surface: const Color(0xFF141513),
      onSurface: const Color(0xFFE5E6E2),
      onSurfaceVariant: const Color(0xFFB4B7AE),
      surfaceContainerLowest: const Color(0xFF1A1B19),
      surfaceContainerLow: const Color(0xFF1C1D1B),
      surfaceContainer: const Color(0xFF20211F),
      surfaceContainerHigh: const Color(0xFF2A2B29),
      surfaceContainerHighest: const Color(0xFF353633),
      outline: const Color(0xFF8E9188),
      outlineVariant: const Color(0xFF3A3C37),
    ),
    StatusColors.dark,
    GoalColors.dark,
  );

  static ThemeData _build(
    ColorScheme scheme,
    StatusColors status,
    GoalColors goals,
  ) {
    const buttonSize = Size(64, 48);
    final corners = BorderRadius.circular(8);
    final shape = RoundedRectangleBorder(borderRadius: corners);
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [status, goals],
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: corners),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonSize, shape: shape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: buttonSize, shape: shape),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: scheme.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        width: 400,
      ),
    );
  }
}
