import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for the dark "aurora glass" theme.
abstract final class AppColors {
  static const Color bg = Color(0xFF070B14);
  static const Color bgTop = Color(0xFF0A1020);
  static const Color surface = Color(0xFF111A2C);
  static const Color surfaceHigh = Color(0xFF182438);
  static const Color field = Color(0xFF0E1627);
  static const Color text = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFFCBD5E1);
  static const Color muted = Color(0xFF94A3B8);
  static const Color accent = Color(0xFF22C55E);
  static const Color accentBright = Color(0xFF4ADE80);
  static const Color accentDeep = Color(0xFF16A34A);
  static const Color cyan = Color(0xFF38BDF8);
  static const Color violet = Color(0xFFA78BFA);
  static const Color warning = Color(0xFFFBBF24);
  static const Color danger = Color(0xFFF87171);
  static const Color onAccent = Color(0xFF05210F);
  static const Color divider = Color(0x1FFFFFFF);
  static const Color border = Color(0x26FFFFFF);
}

abstract final class AppTypography {
  static const String sans = 'PlusJakartaSans';
  static const String mono = 'JetBrainsMono';

  static const TextStyle display = TextStyle(
    fontFamily: sans,
    fontSize: 31,
    height: 1.16,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.9,
    color: AppColors.text,
  );

  static const TextStyle heading = TextStyle(
    fontFamily: sans,
    fontSize: 20,
    height: 1.28,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.text,
  );

  static const TextStyle title = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    color: AppColors.text,
  );

  static const TextStyle body = TextStyle(
    fontFamily: sans,
    fontSize: 14.5,
    height: 1.55,
    fontWeight: FontWeight.w500,
    color: AppColors.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: sans,
    fontSize: 12.5,
    height: 1.45,
    fontWeight: FontWeight.w500,
    color: AppColors.muted,
  );

  static const TextStyle label = TextStyle(
    fontFamily: sans,
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
  );

  static TextStyle monoText({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color color = AppColors.textSecondary,
    double letterSpacing = 0.1,
  }) {
    return TextStyle(
      fontFamily: mono,
      fontSize: fontSize,
      height: 1.45,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color,
    );
  }
}

ThemeData buildAppTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.accent,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.accent,
        onPrimary: AppColors.onAccent,
        secondary: AppColors.cyan,
        onSecondary: const Color(0xFF05202C),
        surface: AppColors.surface,
        onSurface: AppColors.text,
        error: AppColors.danger,
        onError: const Color(0xFF2A0606),
        outline: AppColors.border,
        outlineVariant: AppColors.divider,
      );

  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    fontFamily: AppTypography.sans,
    // Chinese text falls back to the platform CJK font (bundled Latin fonts
    // only cover Latin glyphs).
    fontFamilyFallback: const [
      'Noto Sans SC',
      'PingFang SC',
      'Microsoft YaHei',
      'sans-serif',
    ],
  );

  const fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    borderSide: BorderSide(color: Color(0x1FFFFFFF), width: 1),
  );

  return base.copyWith(
    textTheme: base.textTheme
        .apply(
          fontFamily: AppTypography.sans,
          bodyColor: AppColors.text,
          displayColor: AppColors.text,
        )
        .copyWith(
          bodyMedium: AppTypography.body,
          labelLarge: AppTypography.title,
        ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.accentBright,
      selectionColor: Color(0x5522C55E),
      selectionHandleColor: AppColors.accentBright,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: AppTypography.body.copyWith(color: AppColors.muted),
      labelStyle: AppTypography.label,
      floatingLabelStyle: AppTypography.label.copyWith(
        color: AppColors.accentBright,
      ),
      helperStyle: AppTypography.caption,
      errorStyle: AppTypography.caption.copyWith(
        color: AppColors.danger,
        fontWeight: FontWeight.w600,
      ),
      errorMaxLines: 2,
      helperMaxLines: 2,
      prefixIconColor: AppColors.muted,
      suffixIconColor: AppColors.muted,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder.copyWith(
        borderSide: const BorderSide(color: Color(0x10FFFFFF), width: 1),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: AppColors.accentBright, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: Color(0x99F87171), width: 1),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: AppColors.danger, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.surfaceHigh,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      contentTextStyle: AppTypography.body.copyWith(color: AppColors.text),
      insetPadding: const EdgeInsets.all(16),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      elevation: 0,
    ),
    iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 1,
    ),
  );
}
