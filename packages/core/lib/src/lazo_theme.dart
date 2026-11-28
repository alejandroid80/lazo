// ignore: deprecated_member_use
import 'package:flutter/material.dart';

abstract final class LazoPalette {
  static const background = Color(0xFF282A36);
  static const backgroundDark = Color(0xFF21222C);
  static const backgroundDarkest = Color(0xFF191A21);
  static const surface = Color(0xFF343746);
  static const surfaceRaised = Color(0xFF424450);
  static const selection = Color(0xFF44475A);
  static const primaryContainer = Color(0xFF493A60);
  static const secondaryContainer = Color(0xFF55394B);
  static const tertiaryContainer = Color(0xFF354953);
  static const errorContainer = Color(0xFF5A3035);
  static const foreground = Color(0xFFF8F8F2);
  static const foregroundMuted = Color(0xFFC6C7D4);
  static const comment = Color(0xFF6272A4);
  static const error = Color(0xFFFF5555);
  static const errorText = Color(0xFFFF8080);
  static const warning = Color(0xFFFFB86C);
  static const success = Color(0xFF50FA7B);
  static const info = Color(0xFF8BE9FD);
  static const primary = Color(0xFFBD93F9);
  static const secondary = Color(0xFFFF79C6);
  static const inversePrimary = Color(0xFF815CD6);
}

abstract final class LazoTheme {
  static final ThemeData dracula = _createDracula();

  static ThemeData _createDracula() {
    final scheme =
        const ColorScheme.dark(
          primary: LazoPalette.primary,
          onPrimary: LazoPalette.background,
          secondary: LazoPalette.secondary,
          onSecondary: LazoPalette.background,
          error: LazoPalette.errorText,
          onError: LazoPalette.background,
          surface: LazoPalette.background,
          onSurface: LazoPalette.foreground,
        ).copyWith(
          primaryContainer: LazoPalette.primaryContainer,
          onPrimaryContainer: LazoPalette.foreground,
          secondaryContainer: LazoPalette.secondaryContainer,
          onSecondaryContainer: LazoPalette.foreground,
          tertiary: LazoPalette.info,
          onTertiary: LazoPalette.background,
          tertiaryContainer: LazoPalette.tertiaryContainer,
          onTertiaryContainer: LazoPalette.foreground,
          errorContainer: LazoPalette.errorContainer,
          onErrorContainer: LazoPalette.foreground,
          surfaceDim: LazoPalette.backgroundDark,
          surfaceBright: LazoPalette.surfaceRaised,
          surfaceContainerLowest: LazoPalette.backgroundDarkest,
          surfaceContainerLow: LazoPalette.backgroundDark,
          surfaceContainer: LazoPalette.surface,
          surfaceContainerHigh: LazoPalette.surfaceRaised,
          surfaceContainerHighest: LazoPalette.selection,
          onSurfaceVariant: LazoPalette.foregroundMuted,
          outline: LazoPalette.comment,
          outlineVariant: LazoPalette.selection,
          inverseSurface: LazoPalette.foreground,
          onInverseSurface: LazoPalette.background,
          inversePrimary: LazoPalette.inversePrimary,
          surfaceTint: Colors.transparent,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: LazoPalette.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: LazoPalette.backgroundDark,
        foregroundColor: LazoPalette.foreground,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: LazoPalette.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: LazoPalette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: const DividerThemeData(
        color: LazoPalette.selection,
        thickness: 1,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: LazoPalette.primary,
        foregroundColor: LazoPalette.background,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LazoPalette.surface,
        labelStyle: const TextStyle(color: LazoPalette.foregroundMuted),
        hintStyle: const TextStyle(color: LazoPalette.foregroundMuted),
        border: _inputBorder(LazoPalette.selection),
        enabledBorder: _inputBorder(LazoPalette.comment),
        focusedBorder: _inputBorder(LazoPalette.primary, width: 1.5),
        errorBorder: _inputBorder(LazoPalette.error),
        focusedErrorBorder: _inputBorder(LazoPalette.error, width: 1.5),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: LazoPalette.foregroundMuted,
        selectedColor: LazoPalette.primary,
        selectedTileColor: LazoPalette.selection,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: LazoPalette.surfaceRaised,
        contentTextStyle: TextStyle(color: LazoPalette.foreground),
        actionTextColor: LazoPalette.info,
        behavior: SnackBarBehavior.floating,
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: LazoPalette.primary,
        unselectedLabelColor: LazoPalette.foregroundMuted,
        indicatorColor: LazoPalette.primary,
        dividerColor: LazoPalette.selection,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: LazoPalette.info,
        selectionColor: LazoPalette.info.withValues(alpha: 0.28),
        selectionHandleColor: LazoPalette.primary,
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
}
