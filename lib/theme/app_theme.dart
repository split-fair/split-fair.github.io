import 'package:flutter/material.dart';

/// Design tokens for redesign direction C "Delta" (Nov 2026).
///
/// Source of truth: `redesign_2026-11/direction_c_delta.html`. Light, soft
/// green-grey ground, white cards at 22–28px radius, Plus Jakarta Sans 800 for
/// headlines, and three distinct hues so the even-vs-fair bars stay legible.
class AppColors {
  // ── Delta palette (names match the mock's CSS variables) ──────────────────
  static const bg = Color(0xFFF2F5F2); // --bg
  static const card = Color(0xFFFFFFFF); // --card
  static const ink = Color(0xFF0E1A15); // --ink
  static const mut = Color(0xFF67756E); // --mut
  static const faint = Color(0xFFA3AFA9); // --faint
  static const line = Color(0xFFE4EAE6); // --line
  static const green = Color(0xFF0B6E4F); // --green
  static const greenDeep = Color(0xFF07543C); // share-card gradient end
  static const greenL = Color(0xFFDFF3EA); // --greenL
  static const coral = Color(0xFFF2663C); // --coral
  static const coralL = Color(0xFFFDE9E2); // --coralL
  static const violet = Color(0xFF6B5BD2); // --violet
  static const violetL = Color(0xFFEBE8FB); // --violetL
  static const ghostTrack = Color(0xFFEEF2F0); // ghost bar track / neutral chip
  static const ghostSeg = Color(0xFFDDE4E0); // ghost bar segments

  // ── Legacy names, remapped onto the Delta palette so every screen that still
  //    uses them (onboarding, paywall, saved configs) picks up the new look. ──
  static const primary = green;
  static const primaryLight = greenL;
  static const primaryDark = greenDeep;
  static const accent = coral;
  static const accentLight = coralL;
  static const surface = card;
  static const surfaceVariant = bg;
  static const border = line;
  static const borderMed = Color(0xFFCFD8D3);
  static const textPrimary = ink;
  static const textSecondary = mut;
  static const textTertiary = faint;
  static const error = Color(0xFFD64545);
  static const errorLight = Color(0xFFFBE7E7);

  /// Per-person identity colours. The first three are the mock's green /
  /// violet / coral; the rest keep 4+ person splits distinguishable.
  static const roomColors = [
    green,
    violet,
    coral,
    Color(0xFF2F7FD0), // blue
    Color(0xFFC9932B), // ochre
    Color(0xFFCB4F86), // rose
    Color(0xFF14918A), // teal
    Color(0xFF8A6A55), // umber
    Color(0xFF5E7D2A), // olive
    Color(0xFF8B5FBF), // plum
  ];

  /// Tinted background behind a person's avatar initial.
  static Color roomTint(int index) {
    switch (index % roomColors.length) {
      case 0:
        return greenL;
      case 1:
        return violetL;
      case 2:
        return coralL;
      default:
        return Color.alphaBlend(roomColors[index % roomColors.length].withValues(alpha: 0.13), card);
    }
  }

  static Color roomColor(int index) => roomColors[index % roomColors.length];
}

/// Plus Jakarta Sans, bundled under assets/fonts (OFL) so nothing is fetched
/// at runtime and goldens render the real face.
class AppFonts {
  static const family = 'PlusJakartaSans';
}

/// Reusable text styles from the mock. Money uses tabular figures and tight
/// tracking (`.num{letter-spacing:-.04em}`).
class DeltaText {
  static const _f = AppFonts.family;
  static const _tab = [FontFeature.tabularFigures()];

  static TextStyle num(double size, {FontWeight weight = FontWeight.w800, Color color = AppColors.ink}) => TextStyle(
        fontFamily: _f,
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: -0.04 * size,
        fontFeatures: _tab,
        height: 1.05,
      );

  static const eyebrow = TextStyle(
    fontFamily: _f,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: AppColors.faint,
  );

  static const title = TextStyle(
    fontFamily: _f,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.34,
    color: AppColors.ink,
  );

  static const name = TextStyle(
    fontFamily: _f,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.16,
    color: AppColors.ink,
  );

  static const meta = TextStyle(
    fontFamily: _f,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: AppColors.mut,
  );

  static const link = TextStyle(
    fontFamily: _f,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: AppColors.green,
  );

  static const button = TextStyle(
    fontFamily: _f,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.16,
  );

  static const caption = TextStyle(
    fontFamily: _f,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.faint,
  );
}

/// Shadows used by cards in the mock.
class DeltaShadows {
  /// `box-shadow:0 2px 14px rgba(14,26,21,.05)` — large tiles.
  static const tile = [BoxShadow(color: Color(0x0D0E1A15), blurRadius: 14, offset: Offset(0, 2))];

  /// `box-shadow:0 1px 3px rgba(14,26,21,.04)` — rows and cards.
  static const row = [BoxShadow(color: Color(0x0A0E1A15), blurRadius: 3, offset: Offset(0, 1))];

  /// `box-shadow:0 1px 2px rgba(14,26,21,.05)` — icon buttons.
  static const icon = [BoxShadow(color: Color(0x0D0E1A15), blurRadius: 2, offset: Offset(0, 1))];
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);
    const f = AppFonts.family;
    TextStyle s(double size, FontWeight w, Color c, {double? h, double ls = 0}) =>
        TextStyle(fontFamily: f, fontSize: size, fontWeight: w, color: c, height: h, letterSpacing: ls);

    return base.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.green,
        brightness: Brightness.light,
        primary: AppColors.green,
        surface: AppColors.card,
        error: AppColors.error,
      ),
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: base.textTheme.apply(fontFamily: f).copyWith(
            displayLarge: s(32, FontWeight.w800, AppColors.ink, h: 1.15, ls: -0.96),
            displayMedium: s(26, FontWeight.w800, AppColors.ink, h: 1.2, ls: -0.78),
            titleLarge: s(20, FontWeight.w700, AppColors.ink, ls: -0.4),
            titleMedium: s(16, FontWeight.w700, AppColors.ink, ls: -0.16),
            bodyLarge: s(16, FontWeight.w500, AppColors.ink, h: 1.5),
            bodyMedium: s(14, FontWeight.w500, AppColors.mut, h: 1.45),
            bodySmall: s(12, FontWeight.w500, AppColors.mut),
            labelLarge: s(14, FontWeight.w700, AppColors.ink),
            labelSmall: s(11, FontWeight.w700, AppColors.faint, ls: 1.1),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: DeltaText.title,
        iconTheme: IconThemeData(color: AppColors.ink),
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.green, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.error)),
        hintStyle: s(15, FontWeight.w500, AppColors.faint),
        labelStyle: s(14, FontWeight.w600, AppColors.mut),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.green,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          textStyle: DeltaText.button,
          minimumSize: const Size(double.infinity, 56),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          side: const BorderSide(color: AppColors.line, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
          textStyle: DeltaText.button.copyWith(fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.green, textStyle: DeltaText.link.copyWith(fontSize: 14)),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.green,
        inactiveTrackColor: AppColors.ghostTrack,
        thumbColor: Colors.white,
        overlayColor: Color(0x1F0B6E4F),
        trackHeight: 12,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.green : null),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 0),
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.card, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: s(19, FontWeight.w800, AppColors.ink, ls: -0.4),
        contentTextStyle: s(14, FontWeight.w500, AppColors.mut, h: 1.45),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: s(14, FontWeight.w600, Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
