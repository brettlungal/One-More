import 'package:flutter/material.dart';

class TrackStyle {
  static const ink = Color(0xFF0B1118);
  static const panel = Color(0xFF151F29);
  static const raised = Color(0xFF202C36);
  static const chalk = Color(0xFFF4EBDD);
  static const muted = Color(0xFFA8B2B7);
  static const quiet = Color(0xFF72818A);
  static const rule = Color(0xFF394852);
  static const coral = Color(0xFFFF665E);
  static const amber = Color(0xFFF3C86A);
  static const cyan = Color(0xFF6BD1D0);
  static const violet = Color(0xFFB89BEA);

  static const display = TextStyle(
    fontFamily: 'BarlowCondensed',
    fontWeight: FontWeight.w800,
    color: chalk,
    height: 0.96,
  );

  static const title = TextStyle(
    fontFamily: 'BarlowCondensed',
    fontWeight: FontWeight.w700,
    color: chalk,
    height: 1,
  );

  static const label = TextStyle(
    fontFamily: 'BarlowCondensed',
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
  );

  static const metric = TextStyle(
    fontFamily: 'monospace',
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData get theme {
    final base = ThemeData(
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: coral,
        brightness: Brightness.dark,
        surface: ink,
      ),
      scaffoldBackgroundColor: ink,
      useMaterial3: true,
    );
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        displayLarge: display.copyWith(fontSize: 64),
        displayMedium: display.copyWith(fontSize: 48),
        headlineLarge: title.copyWith(fontSize: 32),
        headlineMedium: title.copyWith(fontSize: 25),
        titleLarge: title.copyWith(fontSize: 20),
        labelLarge: label.copyWith(fontSize: 15),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: coral,
          foregroundColor: ink,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
          textStyle: label.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: chalk,
          side: const BorderSide(color: rule),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
          textStyle: label.copyWith(fontSize: 14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: raised,
        contentTextStyle: TextStyle(color: chalk),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
    );
  }
}
