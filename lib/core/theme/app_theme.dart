import 'package:flutter/material.dart';

/// Immutable design tokens exposed through [ThemeData.extension].
@immutable
class ErpThemeTokens extends ThemeExtension<ErpThemeTokens> {
  const ErpThemeTokens({
    required this.spacing,
    required this.radii,
    required this.sizes,
    required this.typography,
    required this.semantic,
  });

  const ErpThemeTokens.light()
    : spacing = const ErpSpacingTokens(),
      radii = const ErpRadiusTokens(),
      sizes = const ErpSizeTokens(),
      typography = const ErpTypographyTokens(),
      semantic = const ErpSemanticTokens();

  final ErpSpacingTokens spacing;
  final ErpRadiusTokens radii;
  final ErpSizeTokens sizes;
  final ErpTypographyTokens typography;
  final ErpSemanticTokens semantic;

  @override
  ErpThemeTokens copyWith({
    ErpSpacingTokens? spacing,
    ErpRadiusTokens? radii,
    ErpSizeTokens? sizes,
    ErpTypographyTokens? typography,
    ErpSemanticTokens? semantic,
  }) => ErpThemeTokens(
    spacing: spacing ?? this.spacing,
    radii: radii ?? this.radii,
    sizes: sizes ?? this.sizes,
    typography: typography ?? this.typography,
    semantic: semantic ?? this.semantic,
  );

  @override
  ErpThemeTokens lerp(covariant ErpThemeTokens? other, double t) => this;
}

@immutable
class ErpSpacingTokens {
  const ErpSpacingTokens();

  double get xxs => ErpSpacing.xs;
  double get xs => ErpSpacing.sm;
  double get sm => ErpSpacing.md;
  double get md => ErpSpacing.lg;
  double get lg => ErpSpacing.xl;
  double get page => ErpSpacing.page;
  double get mobilePage => ErpSpacing.md;
}

@immutable
class ErpRadiusTokens {
  const ErpRadiusTokens();

  double get control => ErpRadii.control;
  double get card => ErpRadii.card;
  double get dialog => ErpRadii.dialog;
  double get pill => 999;
}

@immutable
class ErpSizeTokens {
  const ErpSizeTokens();

  double get desktopControl => 44;
  double get mobileTapTarget => 48;
  double get iconChip => 40;
  double get compactIconChip => 32;
  double get desktopBreakpoint => 900;
  double get mobileBreakpoint => 600;
  double get contentMaxWidth => 1200;
  double get shellHeader => 64;
  double get sidebarExpanded => 240;
  double get sidebarCollapsed => 72;
  double get shellBrandLogo => 48;
  double get bottomNavigationHeight => 72;
}

@immutable
class ErpTypographyTokens {
  const ErpTypographyTokens();

  TextStyle get pageTitle => const TextStyle(
    fontFamily: 'Inter',
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: ErpColors.charcoal,
    letterSpacing: -.36,
  );
  TextStyle get sectionTitle => const TextStyle(
    fontFamily: 'Inter',
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: ErpColors.charcoal,
  );
  TextStyle get label => const TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: ErpColors.muted,
    letterSpacing: .3,
  );
  TextStyle get value => const TextStyle(
    fontFamily: 'Inter',
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: ErpColors.charcoal,
  );
  TextStyle get tableHeader => const TextStyle(
    fontFamily: 'Inter',
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: ErpColors.muted,
    letterSpacing: .5,
  );
}

@immutable
class ErpSemanticTokens {
  const ErpSemanticTokens();

  Color get canvas => ErpColors.canvas;
  Color get surface => ErpColors.surface;
  Color get surfaceSubtle => ErpColors.surfaceLow;
  Color get surfaceStrong => ErpColors.surfaceContainer;
  Color get border => ErpColors.border;
  Color get borderStrong => ErpColors.borderStrong;
  Color get text => ErpColors.charcoal;
  Color get textMuted => ErpColors.muted;
  Color get primary => ErpColors.amber;
  Color get primarySurface => ErpColors.amberSurface;
  Color get success => ErpColors.success;
  Color get successSurface => ErpColors.successSurface;
  Color get error => ErpColors.error;
  Color get errorSurface => ErpColors.errorSurface;
  Color get warning => ErpColors.warning;
  Color get warningSurface => ErpColors.amberSurface;
  Color get info => ErpColors.info;
  Color get infoSurface => ErpColors.surfaceLow;
  Color get disabledSurface => ErpColors.border;
  Color get disabledContent => ErpColors.muted;
}

extension ErpThemeContext on BuildContext {
  ErpThemeTokens get erp =>
      Theme.of(this).extension<ErpThemeTokens>() ??
      const ErpThemeTokens.light();
}

abstract final class ErpColors {
  static const canvas = Color(0xfff8fafc);
  static const surface = Color(0xffffffff);
  static const surfaceLow = Color(0xffeff4ff);
  static const surfaceContainer = Color(0xffe6eeff);
  static const navy = Color(0xff141b2b);
  static const navySoft = Color(0xff1c2438);
  static const charcoal = Color(0xff111827);
  static const slate = Color(0xff334155);
  static const muted = Color(0xff64748b);
  static const border = Color(0xffe2e8f0);
  static const borderStrong = Color(0xffcbd5e1);
  static const amber = Color(0xfff59e0b);
  static const amberDark = Color(0xffd97706);
  static const amberSurface = Color(0xfffffbeb);
  static const success = Color(0xff059669);
  static const successSurface = Color(0xffecfdf5);
  static const error = Color(0xffdc2626);
  static const errorSurface = Color(0xfffef2f2);
  static const info = Color(0xff2563eb);
  static const warning = Color(0xffd97706);
}

abstract final class ErpSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const page = 24.0;
}

abstract final class ErpRadii {
  static const control = 10.0;
  static const card = 16.0;
  static const dialog = 16.0;
}

abstract final class ErpAssets {
  static const companyLogo = 'assets/icons/Sunset Coal Loading Site.png';
}

abstract final class AppTheme {
  static ThemeData get light {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: ErpColors.amber,
          brightness: Brightness.light,
        ).copyWith(
          primary: ErpColors.amber,
          onPrimary: ErpColors.charcoal,
          secondary: ErpColors.slate,
          surface: ErpColors.surface,
          error: ErpColors.error,
        );

    return ThemeData(
      useMaterial3: true,
      extensions: const [ErpThemeTokens.light()],
      colorScheme: scheme,
      scaffoldBackgroundColor: ErpColors.canvas,
      fontFamily: 'Inter',
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
          letterSpacing: -0.64,
        ),
        headlineLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
          letterSpacing: -0.36,
        ),
        headlineMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          color: ErpColors.slate,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: ErpColors.slate,
        ),
        bodySmall: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: ErpColors.muted,
        ),
        labelLarge: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        labelMedium: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.muted,
          letterSpacing: 0.3,
        ),
        labelSmall: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: ErpColors.muted,
          letterSpacing: 0.55,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: ErpColors.surface,
        foregroundColor: ErpColors.charcoal,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
        ),
      ),
      cardTheme: CardThemeData(
        color: ErpColors.surface,
        elevation: 0,
        shadowColor: const Color(0x0d111827),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.card),
          side: const BorderSide(color: ErpColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ErpColors.surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: const TextStyle(color: ErpColors.slate, fontSize: 14),
        hintStyle: const TextStyle(color: ErpColors.muted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          borderSide: const BorderSide(color: ErpColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          borderSide: const BorderSide(color: ErpColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          borderSide: const BorderSide(color: ErpColors.amber, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          borderSide: const BorderSide(color: ErpColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          borderSide: const BorderSide(color: ErpColors.error, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ErpColors.amber,
          foregroundColor: ErpColors.charcoal,
          elevation: 0,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ErpColors.charcoal,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: ErpColors.borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ErpColors.slate,
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ErpColors.amber,
          foregroundColor: ErpColors.charcoal,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: ErpColors.slate,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.control),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ErpColors.surfaceLow,
        selectedColor: ErpColors.amberSurface,
        disabledColor: ErpColors.border,
        side: const BorderSide(color: ErpColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
        ),
        labelStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.slate,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? ErpColors.amber
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(ErpColors.charcoal),
        side: const BorderSide(color: ErpColors.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      dividerTheme: const DividerThemeData(
        color: ErpColors.border,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ErpColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: ErpColors.border),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
        ),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowHeight: 44,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 64,
        horizontalMargin: 20,
        columnSpacing: 24,
        headingRowColor: const WidgetStatePropertyAll(ErpColors.surfaceLow),
        headingTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.muted,
          letterSpacing: 0.5,
        ),
        dataTextStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          color: ErpColors.charcoal,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        dividerThickness: 1,
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: ErpColors.charcoal,
        unselectedLabelColor: ErpColors.muted,
        indicatorColor: ErpColors.amber,
        dividerColor: ErpColors.border,
        labelStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ErpColors.charcoal,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: Colors.white,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ErpColors.amber,
        linearTrackColor: ErpColors.surfaceContainer,
        circularTrackColor: ErpColors.surfaceContainer,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(ErpColors.surface),
          side: const WidgetStatePropertyAll(
            BorderSide(color: ErpColors.border),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.control),
            ),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
