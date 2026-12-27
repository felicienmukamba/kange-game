import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Type system: Space Grotesk for display and numbers, Inter for everything else.
/// Both are bundled (assets/fonts, SIL Open Font License) so the app looks the
/// same offline and on every platform.
abstract final class AppType {
  static const display = 'SpaceGrotesk';
  static const body = 'Inter';

  /// Chess pieces (subset of Noto Sans Symbols 2).
  static const chess = 'ChessGlyphs';

  static const _tabular = [FontFeature.tabularFigures()];

  /// Big numbers: scores, coins, timers.
  static TextStyle number(double size, {Color color = AppColors.text, FontWeight weight = FontWeight.w700}) =>
      TextStyle(fontFamily: display, fontSize: size, fontWeight: weight, color: color, height: 1.05, letterSpacing: -0.5, fontFeatures: _tabular);

  /// Small uppercase label above titles ("DÉFI DU JOUR").
  static const overline = TextStyle(fontFamily: body, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.1, color: AppColors.textMuted);

  static TextTheme textTheme() => const TextTheme(
    displayLarge: TextStyle(fontFamily: display, fontSize: 48, fontWeight: FontWeight.w700, letterSpacing: -1.5, height: 1.05),
    displayMedium: TextStyle(fontFamily: display, fontSize: 38, fontWeight: FontWeight.w700, letterSpacing: -1.2, height: 1.05),
    displaySmall: TextStyle(fontFamily: display, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.8, height: 1.1),
    headlineMedium: TextStyle(fontFamily: display, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.15),
    headlineSmall: TextStyle(fontFamily: display, fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1.2),
    titleLarge: TextStyle(fontFamily: display, fontSize: 19, fontWeight: FontWeight.w600, letterSpacing: -0.2, height: 1.25),
    titleMedium: TextStyle(fontFamily: body, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.3),
    titleSmall: TextStyle(fontFamily: body, fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.3),
    bodyLarge: TextStyle(fontFamily: body, fontSize: 16, fontWeight: FontWeight.w400, height: 1.45),
    bodyMedium: TextStyle(fontFamily: body, fontSize: 14, fontWeight: FontWeight.w400, height: 1.45),
    bodySmall: TextStyle(fontFamily: body, fontSize: 12.5, fontWeight: FontWeight.w400, height: 1.4, color: AppColors.textMuted),
    labelLarge: TextStyle(fontFamily: body, fontSize: 14.5, fontWeight: FontWeight.w600, letterSpacing: 0.1),
    labelMedium: TextStyle(fontFamily: body, fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.2),
    labelSmall: TextStyle(fontFamily: body, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.6),
  );
}
