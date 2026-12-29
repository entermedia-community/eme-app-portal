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
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ).copyWith(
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
  );

  static ThemeData _build(ColorScheme scheme, StatusColors status) {
    const buttonSize = Size(64, 48);
    final corners = BorderRadius.circular(8);
    final shape = RoundedRectangleBorder(borderRadius: corners);
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [status],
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
