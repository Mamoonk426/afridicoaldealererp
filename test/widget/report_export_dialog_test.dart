import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:afridicoaldealererp/app/theme/app_theme.dart';
import 'package:afridicoaldealererp/core/identity/identifiers.dart';
import 'package:afridicoaldealererp/core/types/business_date.dart';
import 'package:afridicoaldealererp/core/types/pkr_amount.dart';
import 'package:afridicoaldealererp/core/types/weight_mt.dart';
import 'package:afridicoaldealererp/features/deals/providers/deal_providers.dart';
import 'package:afridicoaldealererp/features/deals/ui/deals_screen.dart';
import 'package:afridicoaldealererp/features/deliveries/providers/delivery_providers.dart';
import 'package:afridicoaldealererp/features/dispatches/ui/dispatches_screen.dart';
import 'package:afridicoaldealererp/features/reports/export/report_export_dialog.dart';
import 'package:afridicoaldealererp/features/reports/export/report_export_models.dart';
import 'package:afridicoaldealererp/features/settings/providers/settings_providers.dart';

class _FakeDealerProfileService implements DealerProfileService {
  @override
  Future<DealerProfile> getProfile() async => DealerProfile(
    id: 'dealer-1',
    businessName: 'Afridi Coal Traders',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final sampleDeal = Deal(
    id: DealId('00000000-0000-4000-8000-000000000001'),
    dealerId: 'dealer-1',
    dealNumber: 'D-01-0001',
    devicePrefix: '01',
    localSequence: 1,
    status: DealStatus.completed,
    purchaseDate: BusinessDate.fromDateTime(DateTime.utc(2026, 3, 1)),
    supplierName: 'Khyber Mines',
    customerName: 'Lahore Cement',
    purchasedWeight: WeightMt.fromKg(25000),
    purchaseTotal: PkrAmount.fromPaisa(50000000),
    saleTotal: PkrAmount.fromPaisa(60000000),
    createdAt: DateTime.utc(2026, 3, 1),
    updatedAt: DateTime.utc(2026, 3, 1),
  );

  final sampleDelivery = DeliveryRecord(
    id: DeliveryId('00000000-0000-4000-8000-000000000002'),
    dealId: DealId('00000000-0000-4000-8000-000000000001'),
    dealNumber: 'D-01-0001',
    deliveryDate: BusinessDate.fromDateTime(DateTime.utc(2026, 3, 2)),
    deliveredWeight: WeightMt.fromKg(24500),
    shortage: WeightMt.fromKg(500),
    status: DeliveryStatus.confirmed,
    confirmedAt: DateTime.utc(2026, 3, 2),
    destinationLocation: 'Lahore Depot',
    createdAt: DateTime.utc(2026, 3, 2),
  );

  group('ReportExportDialog & Export Controls', () {
    testWidgets('DealsScreen Export button opens Excel and PDF dialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dealsStreamProvider.overrideWith((_) => Stream.value([sampleDeal])),
            dealerProfileServiceProvider.overrideWithValue(
              _FakeDealerProfileService(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: DealsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('btn_export_report')));
      await tester.pumpAndSettle();

      expect(find.text('Export Report'), findsOneWidget);
      expect(find.text('Coal Deals Report'), findsOneWidget);
      expect(find.text('1 record'), findsOneWidget);
      expect(find.byKey(const ValueKey('export_option_excel')), findsOneWidget);
      expect(find.byKey(const ValueKey('export_option_pdf')), findsOneWidget);
      expect(find.text('Excel Workbook (.xlsx)'), findsOneWidget);
      expect(find.text('PDF Document (.pdf)'), findsOneWidget);
    });

    testWidgets(
      'DispatchesScreen shows date range and Export button opening Excel/PDF dialog',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              allDeliveriesStreamProvider.overrideWith(
                (_) => Stream.value([sampleDelivery]),
              ),
              dealerProfileServiceProvider.overrideWithValue(
                _FakeDealerProfileService(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const Scaffold(body: DispatchesScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('All Dates'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('btn_export_report')));
        await tester.pumpAndSettle();

        expect(find.text('Export Report'), findsOneWidget);
        expect(find.text('Destination Deliveries Report'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('export_option_excel')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('export_option_pdf')), findsOneWidget);
      },
    );

    testWidgets(
      'showReportExportDialog renders cleanly with date scope label',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) => Center(
                    child: ReportExportButton(
                      onPressed: () => showReportExportDialog(
                        context: context,
                        ref: ref,
                        title: 'Sample Report',
                        dateScopeLabel: '2026-03-01 to 2026-03-31',
                        recordCount: 12,
                        suggestedFileName: 'sample.xlsx',
                        buildDocument: (profile) => ReportExportDocument(
                          metadata: ReportExportMetadata(
                            title: 'Sample Report',
                            ticketCode: 'TEST',
                            profile: profile,
                            dateScopeLabel: '2026-03-01 to 2026-03-31',
                          ),
                          columns: const [ReportTableColumn(header: 'Col')],
                          rows: const [],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const ValueKey('btn_export_report')));
        await tester.pumpAndSettle();

        expect(find.text('2026-03-01 to 2026-03-31'), findsOneWidget);
        expect(find.text('12 records'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('export_option_excel')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('export_option_pdf')), findsOneWidget);
      },
    );
  });
}
