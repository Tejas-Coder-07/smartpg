import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// SmartPG's visual system. Deep "ledger green" for anything that moves
/// money or commits an action, turmeric as the one accent for attention
/// states (pending, due soon, coming next), and frosted-glass surfaces that
/// float over a slowly drifting backdrop — the building lit up at night.
abstract final class AppColors {
  static const brand = Color(0xFF1E6B4A);
  static const brandDeep = Color(0xFF0F3D2A);
  static const brandBright = Color(0xFF7FD3A8);
  static const mint = Color(0xFFB9E6CF);
  static const teal = Color(0xFF2A8C84);
  static const turmeric = Color(0xFFD38B1C);
  static const turmericSoft = Color(0xFFF2B65A);
  static const coral = Color(0xFFE0614A);

  /// Light backdrop: a cool sage, so white glass reads as glass.
  static const sage = Color(0xFFE6EFE9);
  static const ink = Color(0xFF14201A);

  /// Dark backdrop: green-black, never pure black.
  static const night = Color(0xFF09130F);
}

abstract final class AppRadii {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 22.0;
  static const xl = 30.0;
}

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const page = 20.0;
}

/// Durations and curves shared by every animation, so the app moves with
/// one rhythm.
abstract final class AppMotion {
  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 560);
  static const page = Duration(milliseconds: 460);

  /// Gap between items in a staggered entrance.
  static const stagger = Duration(milliseconds: 55);

  static const enter = Curves.easeOutCubic;
  static const spring = Curves.easeOutBack;

  /// Endless ambient animations: the drifting light behind every screen,
  /// the bobbing building in the hero card, the swaying logo, floating
  /// empty-state icons. Off by default — while any of them runs, every
  /// frosted-glass pane on screen re-blurs every frame, which is what
  /// made scrolling stutter on emulators and budget phones. Taps, page
  /// changes, entrances and the tilt under your finger still animate.
  static const loops = false;
}

/// Glass surface tokens, resolved per brightness.
class GlassStyle {
  const GlassStyle({
    required this.fillTop,
    required this.fillBottom,
    required this.border,
    required this.highlight,
    required this.shadow,
    required this.blur,
  });

  final Color fillTop;
  final Color fillBottom;
  final Color border;

  /// The lit top edge of every glass pane.
  final Color highlight;
  final Color shadow;
  final double blur;

  static GlassStyle of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  static const light = GlassStyle(
    fillTop: Color(0xB8FFFFFF),
    fillBottom: Color(0x80FFFFFF),
    border: Color(0xCCFFFFFF),
    highlight: Color(0xFFFFFFFF),
    shadow: Color(0x22113A27),
    blur: 22,
  );

  static const dark = GlassStyle(
    fillTop: Color(0x1FFFFFFF),
    fillBottom: Color(0x0AFFFFFF),
    border: Color(0x24FFFFFF),
    highlight: Color(0x40FFFFFF),
    shadow: Color(0x66000000),
    blur: 26,
  );
}

abstract final class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.brand,
      onPrimary: Colors.white,
      primaryContainer: AppColors.mint,
      onPrimaryContainer: AppColors.brandDeep,
      tertiary: const Color(0xFFB8730E),
      onTertiary: Colors.white,
      error: const Color(0xFFC2412B),
      surface: AppColors.sage,
      onSurface: AppColors.ink,
      onSurfaceVariant: const Color(0xFF4C5C53),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF2F6F3),
      surfaceContainer: const Color(0xFFE9EFEA),
      surfaceContainerHigh: const Color(0xFFE1E9E3),
      surfaceContainerHighest: const Color(0xFFD9E2DC),
      outline: const Color(0xFF8A9A90),
      outlineVariant: const Color(0xFFCAD6CE),
    );
    return _build(scheme);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.brandBright,
      onPrimary: const Color(0xFF00381F),
      primaryContainer: const Color(0xFF1C4D37),
      onPrimaryContainer: AppColors.mint,
      tertiary: AppColors.turmericSoft,
      onTertiary: const Color(0xFF3F2A00),
      error: const Color(0xFFFF8E78),
      surface: AppColors.night,
      onSurface: const Color(0xFFE5EEE8),
      onSurfaceVariant: const Color(0xFFA3B3AA),
      surfaceContainerLowest: const Color(0xFF060D0A),
      surfaceContainerLow: const Color(0xFF111C17),
      surfaceContainer: const Color(0xFF16221C),
      surfaceContainerHigh: const Color(0xFF1C2A23),
      surfaceContainerHighest: const Color(0xFF23332B),
      outline: const Color(0xFF5E7066),
      outlineVariant: const Color(0xFF2A3A32),
    );
    return _build(scheme);
  }

  static ThemeData _build(ColorScheme scheme) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
    );

    // Figtree for reading, Bricolage Grotesque for anything that announces
    // itself — headings, big numbers, the wordmark.
    final body = GoogleFonts.figtreeTextTheme(base.textTheme);
    TextStyle? display(TextStyle? s, {FontWeight weight = FontWeight.w700}) =>
        GoogleFonts.bricolageGrotesque(textStyle: s, fontWeight: weight);

    final textTheme = body.copyWith(
      displayLarge: display(body.displayLarge)?.copyWith(letterSpacing: -2),
      displayMedium: display(body.displayMedium)?.copyWith(letterSpacing: -1.6),
      displaySmall: display(body.displaySmall)?.copyWith(
        letterSpacing: -1.2,
        height: 1.05,
      ),
      headlineLarge: display(body.headlineLarge)?.copyWith(letterSpacing: -1),
      headlineMedium: display(body.headlineMedium)?.copyWith(
        letterSpacing: -0.8,
        height: 1.1,
      ),
      headlineSmall: display(body.headlineSmall)?.copyWith(
        letterSpacing: -0.5,
        height: 1.15,
      ),
      titleLarge: display(body.titleLarge, weight: FontWeight.w600)?.copyWith(
        letterSpacing: -0.3,
      ),
      titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: body.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      bodyLarge: body.bodyLarge?.copyWith(height: 1.45),
      bodyMedium: body.bodyMedium?.copyWith(height: 1.45),
      bodySmall: body.bodySmall?.copyWith(height: 1.4),
      labelLarge: body.labelLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
      ),
      labelMedium: body.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: body.labelSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.md)),
    );
    const buttonSize = Size.fromHeight(54);
    final glass = scheme.brightness == Brightness.dark
        ? GlassStyle.dark
        : GlassStyle.light;

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: glass.fillTop,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          side: BorderSide(color: glass.border),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          elevation: 0,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          side: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
          backgroundColor: glass.fillBottom,
          textStyle: textTheme.labelLarge?.copyWith(fontSize: 16),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: const CircleBorder(),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.white.withValues(alpha: 0.75),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 18,
        ),
        border: inputBorder(scheme.outlineVariant),
        enabledBorder: inputBorder(scheme.outlineVariant),
        focusedBorder: inputBorder(scheme.primary, 2),
        errorBorder: inputBorder(scheme.error),
        focusedErrorBorder: inputBorder(scheme.error, 2),
        hintStyle: TextStyle(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(color: scheme.outlineVariant),
        shape: const StadiumBorder(),
        backgroundColor: glass.fillBottom,
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        checkmarkColor: scheme.primary,
        labelStyle: textTheme.labelMedium,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: glass.fillBottom,
          selectedBackgroundColor: scheme.primary.withValues(alpha: 0.16),
          selectedForegroundColor: scheme.primary,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: textTheme.labelMedium,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Icon(Icons.check_rounded, size: 16)
              : null,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.brightness == Brightness.dark
            ? const Color(0xFF1F2E26)
            : AppColors.ink,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        actionTextColor: AppColors.turmericSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.brightness == Brightness.dark
            ? const Color(0xFF14201A)
            : const Color(0xFFF7FAF8),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.xl),
        ),
        titleTextStyle: textTheme.headlineSmall,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.7),
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.ink.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        textStyle: textTheme.bodySmall?.copyWith(color: Colors.white),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.brightness == Brightness.dark
            ? const Color(0xFF16221C)
            : const Color(0xFFF7FAF8),
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: glass.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.md),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}
