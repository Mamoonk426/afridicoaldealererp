import 'package:flutter/material.dart';

abstract final class ErpColors {
  static const canvas = Color(0xfff4f5f6);
  static const surface = Color(0xffffffff);
  static const surfaceLow = Color(0xffeef0f2);
  static const surfaceContainer = Color(0xffe3e7eb);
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
  static const warningSurface = Color(0xfffff7ed);
  static const infoSurface = Color(0xffeff6ff);

  // Navigation colors are part of the existing charcoal/amber identity. Keeping
  // them here prevents shell widgets from growing a second, implicit palette.
  static const navigationMuted = Color(0xff94a3b8);
  static const navigationText = Color(0xffe2e8f0);
  static const navigationDivider = Color(0xff1f2937);
  static const navigationSurface = Color(0xff1e293b);
  static const destructiveSoft = Color(0xfff87171);
  static const amberBright = Color(0xffffc247);
  static const amberHighlight = Color(0xffffd980);
}

abstract final class ErpSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 40.0;
  static const page = 24.0;
  static const compactPage = 14.0;
}

abstract final class ErpRadii {
  static const small = 8.0;
  static const control = 14.0;
  static const card = 24.0;
  static const featured = 28.0;
  static const dialog = 24.0;
  static const floatingNavigation = 40.0;
  static const pill = 999.0;
}

abstract final class ErpBreakpoints {
  static const compact = 600.0;
  static const dataTable = 900.0;
  static const desktop = 1024.0;
  static const largeDesktop = 1440.0;
}

abstract final class ErpDimensions {
  static const controlHeight = 48.0;
  static const compactControlHeight = 44.0;
  static const touchTarget = 48.0;
  static const iconSmall = 16.0;
  static const icon = 20.0;
  static const iconLarge = 24.0;
  static const sidebarExpanded = 240.0;
  static const sidebarCollapsed = 72.0;
  static const mobileNavigationHeight = 68.0;
  static const contentMaxWidth = 1200.0;
  static const formMaxWidth = 920.0;
}

abstract final class ErpShadows {
  // Low-contrast elevation for light dashboard surfaces.
  static const dashboard = <BoxShadow>[
    BoxShadow(color: Color(0x08111827), blurRadius: 18, offset: Offset(0, 5)),
  ];
  static const subtle = <BoxShadow>[
    BoxShadow(color: Color(0x0c111827), blurRadius: 22, offset: Offset(0, 7)),
  ];
  static const elevated = <BoxShadow>[
    BoxShadow(color: Color(0x18111827), blurRadius: 28, offset: Offset(0, 12)),
  ];
  static const floatingNavigation = <BoxShadow>[
    BoxShadow(color: Color(0x1c111827), blurRadius: 30, offset: Offset(0, 10)),
    BoxShadow(color: Color(0x0fffffff), blurRadius: 1, offset: Offset(0, -1)),
  ];
}

abstract final class ErpGradients {
  static const brand = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ErpColors.amberBright, ErpColors.amber],
  );
  static const industrial = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ErpColors.navySoft, ErpColors.charcoal],
  );
}

abstract final class ErpAssets {
  static const companyLogo = 'assets/icons/Sunset Coal Loading Site.png';
}

/// The approved frontend specification requires bundled Inter everywhere.
/// Keep the display hierarchy without introducing a second font family.
abstract final class ErpTypography {
  static const family = 'Inter';

  static const pageTitle = TextStyle(
    fontFamily: family,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: ErpColors.charcoal,
    letterSpacing: -0.8,
    height: 1.12,
  );

  static const eyebrow = TextStyle(
    fontFamily: family,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.5,
    color: ErpColors.muted,
  );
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
      visualDensity: VisualDensity.standard,
      colorScheme: scheme,
      scaffoldBackgroundColor: ErpColors.canvas,
      fontFamily: ErpTypography.family,
      focusColor: ErpColors.amber.withValues(alpha: 0.16),
      hoverColor: ErpColors.slate.withValues(alpha: 0.06),
      splashColor: ErpColors.amber.withValues(alpha: 0.12),
      textTheme: const TextTheme(
        displayLarge: ErpTypography.pageTitle,
        headlineLarge: ErpTypography.pageTitle,
        headlineMedium: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        titleLarge: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        titleMedium: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        bodyLarge: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 16,
          color: ErpColors.slate,
        ),
        bodyMedium: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 14,
          color: ErpColors.slate,
        ),
        bodySmall: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 12,
          color: ErpColors.muted,
        ),
        labelLarge: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: ErpColors.charcoal,
        ),
        labelMedium: TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.muted,
          letterSpacing: 0.3,
        ),
        labelSmall: TextStyle(
          fontFamily: ErpTypography.family,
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
          fontFamily: ErpTypography.family,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
        ),
      ),
      cardTheme: CardThemeData(
        color: ErpColors.surface,
        elevation: 1,
        shadowColor: const Color(0x18111827),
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
          minimumSize: const Size(0, ErpDimensions.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.pill),
          ),
          textStyle: const TextStyle(
            fontFamily: ErpTypography.family,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ErpColors.charcoal,
          minimumSize: const Size(0, ErpDimensions.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: ErpColors.borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.pill),
          ),
          textStyle: const TextStyle(
            fontFamily: ErpTypography.family,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ErpColors.slate,
          shape: const StadiumBorder(),
          minimumSize: const Size(0, ErpDimensions.compactControlHeight),
          textStyle: const TextStyle(
            fontFamily: ErpTypography.family,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ErpColors.amber,
          foregroundColor: ErpColors.charcoal,
          minimumSize: const Size(0, ErpDimensions.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ErpRadii.pill),
          ),
          textStyle: const TextStyle(
            fontFamily: ErpTypography.family,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(
            Size.square(ErpDimensions.compactControlHeight),
          ),
          iconSize: const WidgetStatePropertyAll(ErpDimensions.icon),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ErpRadii.control),
            ),
          ),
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
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.small),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: ErpColors.border,
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ErpColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.dialog),
          side: const BorderSide(color: ErpColors.border),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: ErpColors.charcoal,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ErpColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: ErpColors.surface,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ErpRadii.dialog),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ErpColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.control),
          side: const BorderSide(color: ErpColors.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: ErpColors.surface,
        selectedColor: ErpColors.amberSurface,
        disabledColor: ErpColors.surfaceLow,
        side: const BorderSide(color: ErpColors.borderStrong),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ErpRadii.pill),
        ),
        labelStyle: const TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.slate,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        shape: StadiumBorder(),
        backgroundColor: ErpColors.amber,
        foregroundColor: ErpColors.charcoal,
        elevation: 4,
        focusElevation: 5,
        hoverElevation: 6,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ErpColors.amber,
        linearTrackColor: ErpColors.surfaceContainer,
        circularTrackColor: ErpColors.surfaceContainer,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          ErpColors.muted.withValues(alpha: 0.55),
        ),
        radius: const Radius.circular(ErpRadii.pill),
        thickness: const WidgetStatePropertyAll(6),
      ),
      dataTableTheme: DataTableThemeData(
        headingRowHeight: 44,
        dataRowMinHeight: 52,
        dataRowMaxHeight: 64,
        horizontalMargin: 20,
        columnSpacing: 24,
        headingRowColor: const WidgetStatePropertyAll(ErpColors.surfaceLow),
        headingTextStyle: const TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: ErpColors.muted,
          letterSpacing: 0.5,
        ),
        dataTextStyle: const TextStyle(
          fontFamily: ErpTypography.family,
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
          fontFamily: ErpTypography.family,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: ErpColors.charcoal,
          borderRadius: BorderRadius.circular(ErpRadii.small),
        ),
        textStyle: const TextStyle(
          fontFamily: ErpTypography.family,
          fontSize: 12,
          color: Colors.white,
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(ErpRadii.control)),
        ),
      ),
    );
  }
}
