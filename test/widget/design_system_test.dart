import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/shell/models/mobile_tab.dart';
import 'package:afridicoaldealererp/app/shell/navigation_provider.dart';
import 'package:afridicoaldealererp/app/shell/widgets/mobile_bottom_navigation.dart';
import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/widgets/erp_components.dart';

void main() {
  test('design tokens preserve the confirmed charcoal and amber identity', () {
    expect(ErpColors.charcoal, const Color(0xff111827));
    expect(ErpColors.amber, const Color(0xfff59e0b));
    expect(ErpBreakpoints.compact, 600);
    expect(ErpBreakpoints.desktop, 1024);
    expect(ErpDimensions.touchTarget, greaterThanOrEqualTo(44));
  });

  test('all application typography uses the approved Inter family', () {
    final theme = AppTheme.light;
    expect(ErpTypography.family, 'Inter');
    expect(ErpTypography.pageTitle.fontFamily, 'Inter');
    expect(ErpTypography.eyebrow.fontFamily, 'Inter');
    expect(theme.textTheme.headlineLarge!.fontFamily, 'Inter');
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
    expect(theme.appBarTheme.titleTextStyle!.fontFamily, 'Inter');
    expect(ErpTypography.pageTitle.fontFamilyFallback, isNull);
  });

  test('material components share the rounded design system', () {
    final theme = AppTheme.light;
    final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;
    final inputBorder =
        theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
    final chipShape = theme.chipTheme.shape! as RoundedRectangleBorder;
    final sheetShape =
        theme.bottomSheetTheme.shape! as RoundedRectangleBorder;
    final buttonShape =
        theme.elevatedButtonTheme.style!.shape!.resolve({})!
            as RoundedRectangleBorder;

    expect(cardShape.borderRadius, BorderRadius.circular(ErpRadii.card));
    expect(inputBorder.borderRadius, BorderRadius.circular(ErpRadii.control));
    expect(chipShape.borderRadius, BorderRadius.circular(ErpRadii.pill));
    expect(buttonShape.borderRadius, BorderRadius.circular(ErpRadii.pill));
    expect(
      sheetShape.borderRadius,
      const BorderRadius.vertical(top: Radius.circular(ErpRadii.dialog)),
    );
  });

  testWidgets('shared states remain readable at compact width and text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(14),
              child: Column(
                children: [
                  ErpLoadingState(label: 'Loading financial records…'),
                  SizedBox(height: 16),
                  ErpErrorState(
                    message:
                        'The records are still safe locally. Retry when ready.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('Loading financial records…'), findsOneWidget);
    expect(find.text('Unable to load this view'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('premium surface exposes tap semantics', (tester) async {
    var tapped = false;
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ErpSurface(
            semanticLabel: 'Open sales summary',
            onTap: () => tapped = true,
            child: const Text('Sales summary'),
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Open sales summary'), findsOneWidget);
    await tester.tap(find.text('Sales summary'));
    expect(tapped, isTrue);
    semantics.dispose();
  });

  testWidgets('capsule navigation keeps all destinations accessible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MobileTab? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          bottomNavigationBar: MobileBottomNavigation(
            currentDestination: AppNavDestination.dashboard,
            onTabSelected: (tab) => tapped = tab,
          ),
        ),
      ),
    );
    expect(find.text('Home'), findsOneWidget);
    for (final tab in MobileTab.values) {
      final item = find.byKey(ValueKey('mobile-nav-${tab.name}'));
      expect(item, findsOneWidget);
      await tester.tap(item);
      expect(tapped, tab);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('capsule navigation handles compact accessibility scaling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            bottomNavigationBar: MobileBottomNavigation(
              currentDestination: AppNavDestination.dispatches,
              onTabSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    for (final tab in MobileTab.values) {
      expect(
        find.byKey(ValueKey('mobile-nav-${tab.name}')),
        findsOneWidget,
      );
    }
    expect(tester.takeException(), isNull);
  });

}
