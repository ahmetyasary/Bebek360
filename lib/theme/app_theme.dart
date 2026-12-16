import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'baby_palette.dart';

/// Widget'ların temaya özel renklere erişmesi için ThemeExtension.
/// Kullanım: `final c = context.baby;` → `c.accent`, `c.tint` ...
///
/// MaterialApp tema değişince ThemeData'yı kendisi animasyonla geçirir;
/// [lerp] sayesinde kız/erkek/nötr geçişi de yumuşak olur.
@immutable
class BabyColors extends ThemeExtension<BabyColors> {
  final BabyPalette palette;

  const BabyColors(this.palette);

  Color get accent => palette.accent;
  Color get button => palette.button;
  Color get tint => palette.tint;
  Color get deep => palette.deep;
  Color get ground => palette.ground;
  Color get soft => palette.soft;

  @override
  BabyColors copyWith({BabyPalette? palette}) =>
      BabyColors(palette ?? this.palette);

  @override
  BabyColors lerp(ThemeExtension<BabyColors>? other, double t) {
    if (other is! BabyColors) return this;
    return BabyColors(BabyPalette.lerp(palette, other.palette, t));
  }
}

extension BabyColorsX on BuildContext {
  BabyColors get baby => Theme.of(this).extension<BabyColors>()!;
}

class AppTheme {
  AppTheme._();

  // Köşe yarıçapları (tasarım: 16–28 px)
  static const radiusS = 16.0;
  static const radiusM = 20.0;
  static const radiusL = 24.0;
  static const radiusXL = 28.0;

  static ThemeData light(BabyTheme babyTheme) {
    final p = BabyPalette.of(babyTheme);

    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: Brightness.light,
    ).copyWith(
      primary: p.button,
      onPrimary: Colors.white,
      primaryContainer: p.tint,
      onPrimaryContainer: p.deep,
      secondary: AppColors.sage,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.sageTint,
      onSecondaryContainer: const Color(0xFF1F4A40),
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.line,
    );

    return _base(scheme, p, scaffold: p.ground);
  }

  static ThemeData dark(BabyTheme babyTheme) {
    final p = BabyPalette.of(babyTheme);

    // Koyu temada vurgu biraz açılır, zeminler koyulaşır.
    final accent = Color.lerp(p.accent, Colors.white, 0.15)!;
    final darkPalette = BabyPalette(
      accent: accent,
      button: p.accent,
      tint: Color.lerp(p.deep, const Color(0xFF1A1820), 0.6)!,
      deep: Color.lerp(p.soft, Colors.white, 0.3)!,
      ground: const Color(0xFF1A1820),
      soft: p.soft,
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: accent,
      onPrimary: const Color(0xFF1A1820),
      primaryContainer: darkPalette.tint,
      onPrimaryContainer: darkPalette.deep,
      secondary: const Color(0xFF86B7A9),
      secondaryContainer: const Color(0xFF26403A),
      surface: const Color(0xFF24212C),
      onSurface: const Color(0xFFEDE9F4),
      onSurfaceVariant: const Color(0xFF9C96A8),
      outline: const Color(0xFF35313F),
    );

    return _base(scheme, darkPalette, scaffold: darkPalette.ground);
  }

  static ThemeData _base(
    ColorScheme scheme,
    BabyPalette p, {
    required Color scaffold,
  }) {
    final textTheme = GoogleFonts.nunitoTextTheme().apply(
      bodyColor: scheme.onSurface,
      displayColor: scheme.onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      textTheme: textTheme.copyWith(
        // Büyük sayı 34 / Başlık 26 / Kart başlığı 15 / Gövde 14 / Yardımcı 12
        displaySmall: textTheme.displaySmall
            ?.copyWith(fontSize: 34, fontWeight: FontWeight.w900, height: 1),
        headlineSmall: textTheme.headlineSmall
            ?.copyWith(fontSize: 26, fontWeight: FontWeight.w900),
        titleMedium: textTheme.titleMedium
            ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
        bodyMedium: textTheme.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
        labelSmall: textTheme.labelSmall?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: scheme.onSurfaceVariant,
        ),
      ),
      extensions: [BabyColors(p)],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scaffold,
        foregroundColor: scheme.onSurface,
        titleTextStyle: GoogleFonts.nunito(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusL),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusS),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusS),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusS),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusS),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusS),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      // Ana buton: tam yuvarlak, 52 px yükseklik
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle:
              GoogleFonts.nunito(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle:
              GoogleFonts.nunito(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outline, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle:
              GoogleFonts.nunito(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.deep,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: const StadiumBorder(),
        elevation: 4,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.tint,
        labelStyle: GoogleFonts.nunito(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: p.deep,
        ),
        side: BorderSide.none,
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: p.tint,
          selectedForegroundColor: p.deep,
          side: BorderSide(color: scheme.outline),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: p.tint,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => GoogleFonts.nunito(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? p.deep
                : scheme.onSurfaceVariant,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? p.deep
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: p.deep,
        unselectedItemColor: scheme.onSurfaceVariant,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(color: scheme.outline, thickness: 1),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
