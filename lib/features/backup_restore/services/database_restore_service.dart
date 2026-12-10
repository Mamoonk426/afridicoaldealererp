import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:path_provider/path_provider.dart';

import '../../../core/database/app_database.dart';
import '../models/backup_package.dart';
import '../models/restore_models.dart';
import 'backup_export_service.dart';
import 'backup_validation_service.dart';
import 'restore_reconciliation_service.dart';

/// Service responsible for validating impact and safely executing database restoration (CT-087 / CT-088 / Architecture §11).
///
/// Invariants:
/// - "Corrupt/foreign backup cannot replace local state; no automatic restore on file select" (CT-087 Acceptance).
/// - "Older restore cannot silently overwrite or duplicate newer remote/device events" (CT-088 Acceptance).
/// - Preserves a pre-restore safety snapshot of the live database before any destructive modification.
/// - Requires explicit deliberate user confirmation before modifying local records.
/// - Reconciles unpushed local operations and coordinates server watermarks and inbox_dedup.
/// - Atomic SQLite transaction guarantees all-or-nothing restoration.
/// - Verifies post-restore double-entry balance in SQLite before committing transaction.
class DatabaseRestoreService {
  const DatabaseRestoreService({
    required this.database,
    required this.validationService,
    required this.exportService,
    this.safetyBackupDirectory,
    this.reconciliationService,
  });

  final AppDatabase database;
  final BackupValidationService validationService;
  final BackupExportService exportService;
  final Directory? safetyBackupDirectory;
  final RestoreReconciliationService? reconciliationService;

  /// Calculates data-loss boundary and delta impact before restoration (CT-087).
  Future<RestoreImpactPreview> calculateImpact({
    required BackupPackage package,
    required String currentDealerId,
    String currentDealerBusinessName = 'Afridi Coal Traders',
  }) async {
    final manifest = package.manifest;
    final payload = package.payload;

    final parties = await database.select(database.parties).get();
    final bankAccounts = await database.select(database.bankAccounts).get();
    final deals = await database.select(database.deals).get();
    final purchases = await database.select(database.purchases).get();
    final sales = await database.select(database.sales).get();
    final payments = await database.select(database.paymentVouchers).get();
    final expenses = await database.select(database.expenseVouchers).get();
    final drawings = await database.select(database.ownerDrawings).get();
    final journalEntries = await database.select(database.journalEntries).get();
    final journalLines = await database.select(database.journalLines).get();

    // Query pending unsynced outbox events
    final unsyncedEvents = await (database.select(
      database.syncOutbox,
    )..where((t) => t.status.equals('pending'))).get();

    final currentCounts = {
      'parties': parties.length,
      'bankAccounts': bankAccounts.length,
      'deals': deals.length,
      'purchases': purchases.length,
      'sales': sales.length,
      'paymentVouchers': payments.length,
      'expenseVouchers': expenses.length,
      'ownerDrawings': drawings.length,
      'journalEntries': journalEntries.length,
      'journalLines': journalLines.length,
    };

    final incomingCounts = payload.getEntityCounts();

    final deltas = <TableDelta>[];
    for (final key in currentCounts.keys) {
      deltas.add(
        TableDelta(
          tableName: key,
          currentCount: currentCounts[key] ?? 0,
          incomingCount: incomingCounts[key] ?? 0,
        ),
      );
    }

    final currentTotal = currentCounts.values.fold(0, (sum, c) => sum + c);
    final incomingTotal = incomingCounts.values.fold(0, (sum, c) => sum + c);

    // Find latest local activity timestamp
    DateTime? latestLocalActivity;
    for (final d in deals) {
      if (latestLocalActivity == null ||
          d.updatedAt.isAfter(latestLocalActivity)) {
        latestLocalActivity = d.updatedAt;
      }
    }

    final warnings = <String>[];
    bool dataLossRisk = false;

    if (unsyncedEvents.isNotEmpty) {
      dataLossRisk = true;
      warnings.add(
        '${unsyncedEvents.length} pending offline operation(s) in outbox have not been synced to cloud and will be replaced.',
      );
    }

    if (latestLocalActivity != null &&
        manifest.exportedAt.isBefore(latestLocalActivity)) {
      dataLossRisk = true;
      warnings.add(
        'Incoming backup (${manifest.exportedAt.toLocal().toString().split('.').first}) is older than recent local activity (${latestLocalActivity.toLocal().toString().split('.').first}).',
      );
    }

    if (manifest.dealerId != currentDealerId && currentDealerId.isNotEmpty) {
      warnings.add(
        'Tenant Mismatch: Backup belongs to "${manifest.dealerBusinessName}" (${manifest.dealerId}), which does not match active dealer profile ($currentDealerId).',
      );
    }

    return RestoreImpactPreview(
      incomingManifest: manifest,
      currentDealerId: currentDealerId,
      currentDealerBusinessName: currentDealerBusinessName,
      currentTotalRecords: currentTotal,
      incomingTotalRecords: incomingTotal,
      tableDeltas: deltas,
      unsyncedOutboxCount: unsyncedEvents.length,
      lastLocalTransactionDate: latestLocalActivity,
      backupTimestamp: manifest.exportedAt,
      hasDataLossRisk: dataLossRisk,
      warningMessages: warnings,
    );
  }

  /// Executes atomic database restoration with pre-restore safety copy and deliberate confirmation (CT-087).
  Future<RestoreExecutionResult> executeRestore({
    required BackupPackage package,
    required String currentDealerId,
    required bool userConfirmed,
    Directory? safetyBackupDir,
    bool allowSafetyBackupFailure = false,
  }) async {
    // 1. Strict deliberate confirmation gate (CT-087 Acceptance)
    if (!userConfirmed) {
      throw StateError(
        'Restore rejected: Explicit deliberate confirmation is required before replacing live database.',
      );
    }

    // 2. Strict validation check
    final validation = validationService.validatePackage(
      package,
      expectedDealerId: currentDealerId,
    );
    if (!validation.isValid) {
      final reasons = validation.issues
          .where((i) => i.isError)
          .map((i) => i.message)
          .join(' | ');
      throw StateError(
        'Restore rejected: Invariant validation failed: $reasons',
      );
    }

    final now = DateTime.now().toUtc();
    String? safetyBackupPath;

    // 3. Pre-restore safety snapshot (Architecture §11 / CT-087)
    try {
      final safetyJson = await exportService.exportToJsonString();
      Directory? targetDir = safetyBackupDir ?? safetyBackupDirectory;
      if (targetDir == null) {
        try {
          targetDir = await getApplicationDocumentsDirectory().timeout(
            const Duration(milliseconds: 300),
            onTimeout: () => Directory.systemTemp,
          );
        } catch (_) {
          targetDir = Directory.systemTemp;
        }
      }
      final safetyFile = File(
        '${targetDir.path}/pre_restore_safety_${now.millisecondsSinceEpoch}.cdeb.json',
      );
      safetyFile.writeAsStringSync(safetyJson);
      safetyBackupPath = safetyFile.path;
    } catch (e) {
      if (!allowSafetyBackupFailure) {
        throw StateError(
          'Failed to create pre-restore safety snapshot ($e). Restoration aborted to prevent permanent data loss.',
        );
      }
    }

    if (safetyBackupPath == null && !allowSafetyBackupFailure) {
      throw StateError(
        'Pre-restore safety snapshot was not created. Restoration aborted to protect local state.',
      );
    }

    final payload = package.payload;
    final manifest = package.manifest;

    // 4. Capture pre-restore sync state (CT-088)
    final preSyncState = reconciliationService != null
        ? await reconciliationService!.capturePreRestoreState()
        : null;

    // 5. Atomic Database Restoration
    await database.transaction(() async {
      // Temporarily drop immutable delete triggers on journal tables
      await database.customStatement(
        'DROP TRIGGER IF EXISTS prevent_journal_entries_delete;',
      );
      await database.customStatement(
        'DROP TRIGGER IF EXISTS prevent_journal_lines_delete;',
      );
      await database.customStatement(
        'DROP TRIGGER IF EXISTS prevent_journal_entries_update;',
      );
      await database.customStatement(
        'DROP TRIGGER IF EXISTS prevent_journal_lines_update;',
      );

      // Clear existing records in dependency order
      await database.delete(database.syncOutbox).go();
      await database.delete(database.journalLines).go();
      await database.delete(database.journalEntries).go();
      await database.delete(database.expenseLines).go();
      await database.delete(database.expenseVouchers).go();
      await database.delete(database.paymentVouchers).go();
      await database.delete(database.ownerDrawings).go();
      await database.delete(database.virtualInventoryLots).go();
      await database.delete(database.weighments).go();
      await database.delete(database.deliveries).go();
      await database.delete(database.sales).go();
      await database.delete(database.purchases).go();
      await database.delete(database.deals).go();
      await database.delete(database.bankAccounts).go();
      await database.delete(database.parties).go();
      await database.delete(database.trucks).go();
      await database.delete(database.drivers).go();
      await database.delete(database.accountingPeriods).go();
      await database.delete(database.systemSettings).go();
      await database.delete(database.dealerProfiles).go();

      // Hydrate from payload:
      // Dealer Profile
      if (payload.dealerProfile != null) {
        final dp = payload.dealerProfile!;
        await database
            .into(database.dealerProfiles)
            .insert(
              DealerProfilesCompanion.insert(
                id: dp['id']?.toString() ?? manifest.dealerId,
                businessName:
                    dp['businessName']?.toString() ??
                    manifest.dealerBusinessName,
                contactPhone: drift.Value(dp['contactPhone']?.toString()),
                address: drift.Value(dp['address']?.toString()),
                currency: drift.Value(dp['currency']?.toString() ?? 'PKR'),
                weightUnit: drift.Value(dp['weightUnit']?.toString() ?? 'MT'),
                createdAt:
                    DateTime.tryParse(dp['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                updatedAt:
                    DateTime.tryParse(dp['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // System Settings
      for (final s in payload.systemSettings) {
        await database
            .into(database.systemSettings)
            .insert(
              SystemSettingsCompanion.insert(
                key: s['key']?.toString() ?? '',
                value: s['value']?.toString() ?? '',
                updatedAt:
                    DateTime.tryParse(s['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Accounting Periods
      for (final ap in payload.accountingPeriods) {
        await database
            .into(database.accountingPeriods)
            .insert(
              AccountingPeriodsCompanion.insert(
                id: ap['id']?.toString() ?? '',
                periodName: ap['periodName']?.toString() ?? '',
                startDate: ap['startDate']?.toString() ?? '',
                endDate: ap['endDate']?.toString() ?? '',
                isClosed: drift.Value(ap['isClosed'] == true),
                closedAt: drift.Value(
                  DateTime.tryParse(ap['closedAt']?.toString() ?? ''),
                ),
                closedBy: drift.Value(ap['closedBy']?.toString()),
              ),
            );
      }

      // Parties
      for (final p in payload.parties) {
        await database
            .into(database.parties)
            .insert(
              PartiesCompanion.insert(
                id: p['id']?.toString() ?? '',
                dealerId: p['dealerId']?.toString() ?? manifest.dealerId,
                name: p['name']?.toString() ?? '',
                normalizedName: p['normalizedName']?.toString() ?? '',
                phone: drift.Value(p['phone']?.toString()),
                email: drift.Value(p['email']?.toString()),
                address: drift.Value(p['address']?.toString()),
                notes: drift.Value(p['notes']?.toString()),
                isSupplier: drift.Value(p['isSupplier'] == true),
                isCustomer: drift.Value(p['isCustomer'] == true),
                isTransporter: drift.Value(p['isTransporter'] == true),
                isMiner: drift.Value(p['isMiner'] == true),
                isServiceProvider: drift.Value(p['isServiceProvider'] == true),
                createdAt:
                    DateTime.tryParse(p['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                updatedAt:
                    DateTime.tryParse(p['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Trucks
      for (final tr in payload.trucks) {
        await database
            .into(database.trucks)
            .insert(
              TrucksCompanion.insert(
                id: tr['id']?.toString() ?? '',
                plateNumber: tr['plateNumber']?.toString() ?? '',
                notes: drift.Value(tr['notes']?.toString()),
                archivedAt: drift.Value(
                  DateTime.tryParse(tr['archivedAt']?.toString() ?? ''),
                ),
                createdAt:
                    DateTime.tryParse(tr['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Drivers
      for (final dr in payload.drivers) {
        await database
            .into(database.drivers)
            .insert(
              DriversCompanion.insert(
                id: dr['id']?.toString() ?? '',
                name: dr['name']?.toString() ?? '',
                phone: drift.Value(dr['phone']?.toString()),
                cnic: drift.Value(dr['cnic']?.toString()),
                notes: drift.Value(dr['notes']?.toString()),
                archivedAt: drift.Value(
                  DateTime.tryParse(dr['archivedAt']?.toString() ?? ''),
                ),
                createdAt:
                    DateTime.tryParse(dr['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Bank Accounts
      for (final b in payload.bankAccounts) {
        await database
            .into(database.bankAccounts)
            .insert(
              BankAccountsCompanion.insert(
                id: b['id']?.toString() ?? '',
                dealerId: b['dealerId']?.toString() ?? manifest.dealerId,
                accountType: b['accountType']?.toString() ?? 'BANK',
                accountLabel: b['accountLabel']?.toString() ?? '',
                bankName: drift.Value(b['bankName']?.toString()),
                accountNumber: drift.Value(b['accountNumber']?.toString()),
                iban: drift.Value(b['iban']?.toString()),
                branchName: drift.Value(b['branchName']?.toString()),
                isSystemCash: drift.Value(b['isSystemCash'] == true),
                createdAt:
                    DateTime.tryParse(b['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Deals
      for (final d in payload.deals) {
        await database
            .into(database.deals)
            .insert(
              DealsCompanion.insert(
                id: d['id']?.toString() ?? '',
                dealerId: d['dealerId']?.toString() ?? manifest.dealerId,
                dealNumber: d['dealNumber']?.toString() ?? '',
                devicePrefix: d['devicePrefix']?.toString() ?? '',
                localSequence: (d['localSequence'] as num?)?.toInt() ?? 1,
                status: d['status']?.toString() ?? 'draft',
                isReversed: drift.Value(d['isReversed'] == true),
                reversalReason: drift.Value(d['reversalReason']?.toString()),
                reversalDealId: drift.Value(d['reversalDealId']?.toString()),
                createdAt:
                    DateTime.tryParse(d['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
                updatedAt:
                    DateTime.tryParse(d['updatedAt']?.toString() ?? '') ??
                    DateTime.now(),
                closedAt: drift.Value(
                  DateTime.tryParse(d['closedAt']?.toString() ?? ''),
                ),
              ),
            );
      }

      // Purchases
      for (final p in payload.purchases) {
        await database
            .into(database.purchases)
            .insert(
              PurchasesCompanion.insert(
                id: p['id']?.toString() ?? '',
                operationId: drift.Value(p['operationId']?.toString()),
                dealId: p['dealId']?.toString() ?? '',
                supplierPartyId: p['supplierPartyId']?.toString() ?? '',
                truckId: drift.Value(p['truckId']?.toString()),
                driverId: drift.Value(p['driverId']?.toString()),
                purchaseDate: p['purchaseDate']?.toString() ?? '',
                purchasedWeightKg:
                    (p['purchasedWeightKg'] as num?)?.toInt() ?? 0,
                ratePaisaPerMt: (p['ratePaisaPerMt'] as num?)?.toInt() ?? 0,
                totalAmountPaisa: (p['totalAmountPaisa'] as num?)?.toInt() ?? 0,
                mineName: drift.Value(p['mineName']?.toString()),
                status: p['status']?.toString() ?? 'draft',
                createdAt:
                    DateTime.tryParse(p['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Sales
      for (final s in payload.sales) {
        await database
            .into(database.sales)
            .insert(
              SalesCompanion.insert(
                id: s['id']?.toString() ?? '',
                operationId: drift.Value(s['operationId']?.toString()),
                dealId: s['dealId']?.toString() ?? '',
                customerPartyId: s['customerPartyId']?.toString() ?? '',
                saleDate: s['saleDate']?.toString() ?? '',
                soldWeightKg: (s['soldWeightKg'] as num?)?.toInt() ?? 0,
                ratePaisaPerMt: (s['ratePaisaPerMt'] as num?)?.toInt() ?? 0,
                totalAmountPaisa: (s['totalAmountPaisa'] as num?)?.toInt() ?? 0,
                mineNo: drift.Value(s['mineNo']?.toString()),
                status: s['status']?.toString() ?? 'draft',
                paymentStatus: s['paymentStatus']?.toString() ?? 'unpaid',
                createdAt:
                    DateTime.tryParse(s['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Weighments
      for (final w in payload.weighments) {
        await database
            .into(database.weighments)
            .insert(
              WeighmentsCompanion.insert(
                id: w['id']?.toString() ?? '',
                dealId: w['dealId']?.toString() ?? '',
                grossWeightKg: drift.Value(
                  (w['grossWeightKg'] as num?)?.toInt(),
                ),
                tareWeightKg: drift.Value((w['tareWeightKg'] as num?)?.toInt()),
                netWeightKg: (w['netWeightKg'] as num?)?.toInt() ?? 0,
                shortageKg: drift.Value(
                  (w['shortageKg'] as num?)?.toInt() ?? 0,
                ),
                weighmentDate: w['weighmentDate']?.toString() ?? '',
                scaleName: drift.Value(w['scaleName']?.toString()),
                slipNumber: drift.Value(w['slipNumber']?.toString()),
                createdAt:
                    DateTime.tryParse(w['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Virtual Inventory Lots
      for (final v in payload.virtualInventoryLots) {
        await database
            .into(database.virtualInventoryLots)
            .insert(
              VirtualInventoryLotsCompanion.insert(
                id: v['id']?.toString() ?? '',
                dealId: v['dealId']?.toString() ?? '',
                weightKg: (v['weightKg'] as num?)?.toInt() ?? 0,
                costBasisPaisa: (v['costBasisPaisa'] as num?)?.toInt() ?? 0,
                isReleased: drift.Value(v['isReleased'] == true),
                releasedAt: drift.Value(
                  DateTime.tryParse(v['releasedAt']?.toString() ?? ''),
                ),
                cogsAmountPaisa: drift.Value(
                  (v['cogsAmountPaisa'] as num?)?.toInt(),
                ),
                createdAt:
                    DateTime.tryParse(v['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Payment Vouchers
      for (final pv in payload.paymentVouchers) {
        await database
            .into(database.paymentVouchers)
            .insert(
              PaymentVouchersCompanion.insert(
                id: pv['id']?.toString() ?? '',
                operationId: pv['operationId']?.toString() ?? '',
                dealerId: pv['dealerId']?.toString() ?? manifest.dealerId,
                voucherType:
                    pv['voucherType']?.toString() ?? 'party_payment_made',
                accountId: pv['accountId']?.toString() ?? '',
                destinationAccountId: drift.Value(
                  pv['destinationAccountId']?.toString(),
                ),
                partyId: drift.Value(pv['partyId']?.toString()),
                dealId: drift.Value(pv['dealId']?.toString()),
                amountPaisa: (pv['amountPaisa'] as num?)?.toInt() ?? 0,
                paymentDate: pv['paymentDate']?.toString() ?? '',
                notes: drift.Value(pv['notes']?.toString()),
                isReversed: drift.Value(pv['isReversed'] == true),
                reversalOfId: drift.Value(pv['reversalOfId']?.toString()),
                createdAt:
                    DateTime.tryParse(pv['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Expense Vouchers
      for (final ev in payload.expenseVouchers) {
        final rawAccountId = ev['accountId']?.toString();
        final accountId = (rawAccountId == null || rawAccountId.isEmpty)
            ? null
            : rawAccountId;
        final rawPayeeId = ev['payeePartyId']?.toString();
        final payeePartyId = (rawPayeeId == null || rawPayeeId.isEmpty)
            ? null
            : rawPayeeId;
        final settlementMode =
            ev['settlementMode']?.toString() ??
            (payeePartyId != null ? 'on_account' : 'paid');
        await database
            .into(database.expenseVouchers)
            .insert(
              ExpenseVouchersCompanion.insert(
                id: ev['id']?.toString() ?? '',
                operationId: ev['operationId']?.toString() ?? '',
                dealerId: ev['dealerId']?.toString() ?? manifest.dealerId,
                accountId: drift.Value(accountId),
                settlementMode: drift.Value(settlementMode),
                payeePartyId: drift.Value(payeePartyId),
                totalAmountPaisa:
                    (ev['totalAmountPaisa'] as num?)?.toInt() ?? 0,
                expenseDate: ev['expenseDate']?.toString() ?? '',
                description: drift.Value(ev['description']?.toString()),
                isReversed: drift.Value(ev['isReversed'] == true),
                createdAt:
                    DateTime.tryParse(ev['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Expense Lines
      for (final el in payload.expenseLines) {
        await database
            .into(database.expenseLines)
            .insert(
              ExpenseLinesCompanion.insert(
                id: el['id']?.toString() ?? '',
                expenseVoucherId: el['expenseVoucherId']?.toString() ?? '',
                category: el['category']?.toString() ?? 'General',
                dealId: drift.Value(el['dealId']?.toString()),
                amountPaisa: (el['amountPaisa'] as num?)?.toInt() ?? 0,
                notes: drift.Value(el['notes']?.toString()),
              ),
            );
      }

      // Owner Drawings
      for (final od in payload.ownerDrawings) {
        await database
            .into(database.ownerDrawings)
            .insert(
              OwnerDrawingsCompanion.insert(
                id: od['id']?.toString() ?? '',
                operationId: od['operationId']?.toString() ?? '',
                dealerId: od['dealerId']?.toString() ?? manifest.dealerId,
                accountId: od['accountId']?.toString() ?? '',
                amountPaisa: (od['amountPaisa'] as num?)?.toInt() ?? 0,
                drawingDate: od['drawingDate']?.toString() ?? '',
                notes: drift.Value(od['notes']?.toString()),
                isReversed: drift.Value(od['isReversed'] == true),
                createdAt:
                    DateTime.tryParse(od['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Journal Entries
      for (final je in payload.journalEntries) {
        await database
            .into(database.journalEntries)
            .insert(
              JournalEntriesCompanion.insert(
                id: je['id']?.toString() ?? '',
                operationId: je['operationId']?.toString() ?? '',
                accountingDate: je['accountingDate']?.toString() ?? '',
                memo: drift.Value(je['memo']?.toString()),
                reversalOfEntryId: drift.Value(
                  je['reversalOfEntryId']?.toString(),
                ),
                isReversed: drift.Value(je['isReversed'] == true),
                createdAt:
                    DateTime.tryParse(je['createdAt']?.toString() ?? '') ??
                    DateTime.now(),
              ),
            );
      }

      // Journal Lines
      for (final jl in payload.journalLines) {
        final debit =
            (jl['debitPaisa'] ?? jl['debit_paisa'] ?? jl['debitAmount'] ?? 0)
                as num;
        final credit =
            (jl['creditPaisa'] ?? jl['credit_paisa'] ?? jl['creditAmount'] ?? 0)
                as num;

        await database
            .into(database.journalLines)
            .insert(
              JournalLinesCompanion.insert(
                id: jl['id']?.toString() ?? '',
                entryId:
                    jl['entryId']?.toString() ??
                    jl['entry_id']?.toString() ??
                    '',
                accountId: drift.Value(
                  jl['accountId']?.toString() ?? jl['account_id']?.toString(),
                ),
                partyId: drift.Value(
                  jl['partyId']?.toString() ?? jl['party_id']?.toString(),
                ),
                accountType:
                    jl['accountType']?.toString() ??
                    jl['account_type']?.toString() ??
                    'asset',
                debitPaisa: drift.Value(debit.toInt()),
                creditPaisa: drift.Value(credit.toInt()),
                memo: drift.Value(jl['memo']?.toString()),
              ),
            );
      }

      // Re-create immutable triggers on journal tables
      await database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS prevent_journal_entries_update
        BEFORE UPDATE ON journal_entries
        BEGIN
          SELECT RAISE(ABORT, 'Posted journal entries are immutable; post a linked reversal.');
        END;
      ''');
      await database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS prevent_journal_entries_delete
        BEFORE DELETE ON journal_entries
        BEGIN
          SELECT RAISE(ABORT, 'Posted journal entries are immutable; post a linked reversal.');
        END;
      ''');
      await database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS prevent_journal_lines_update
        BEFORE UPDATE ON journal_lines
        BEGIN
          SELECT RAISE(ABORT, 'Posted journal lines are immutable; post a linked reversal.');
        END;
      ''');
      await database.customStatement('''
        CREATE TRIGGER IF NOT EXISTS prevent_journal_lines_delete
        BEFORE DELETE ON journal_lines
        BEGIN
          SELECT RAISE(ABORT, 'Posted journal lines are immutable; post a linked reversal.');
        END;
      ''');

      // Verify post-restore balance in SQLite directly
      final glCheck = await database
          .customSelect(
            'SELECT COALESCE(SUM(debit_paisa), 0) AS total_debits, '
            '       COALESCE(SUM(credit_paisa), 0) AS total_credits '
            'FROM journal_lines;',
          )
          .getSingle();

      final totalDebits = glCheck.read<int>('total_debits');
      final totalCredits = glCheck.read<int>('total_credits');
      if (totalDebits != totalCredits) {
        throw StateError(
          'DoubleEntryInvariantViolation: Restored general ledger is unbalanced. Debits=$totalDebits != Credits=$totalCredits.',
        );
      }

      // Coordinate post-restore sync invariants (CT-088)
      if (reconciliationService != null && preSyncState != null) {
        await reconciliationService!.coordinatePostRestoreInvariants(
          preState: preSyncState,
          package: package,
        );
      }
    });

    // Reconcile unpushed operations after transaction commits (CT-088)
    RestoreReconciliationReport? reconciliationReport;
    if (reconciliationService != null && preSyncState != null) {
      reconciliationReport = await reconciliationService!
          .reconcileUnpushedOperations(
            preState: preSyncState,
            package: package,
          );
    }

    final restoredParties =
        (await database.select(database.parties).get()).length;
    final restoredDeals = (await database.select(database.deals).get()).length;
    final restoredJournals =
        (await database.select(database.journalEntries).get()).length;
    final restoredLines =
        (await database.select(database.journalLines).get()).length;

    final tableCounts = {
      'parties': restoredParties,
      'deals': restoredDeals,
      'journalEntries': restoredJournals,
      'journalLines': restoredLines,
    };
    final totalRestored = tableCounts.values.fold(0, (sum, c) => sum + c);

    final finalGl = await database
        .customSelect(
          'SELECT COALESCE(SUM(debit_paisa), 0) AS total_debits, '
          '       COALESCE(SUM(credit_paisa), 0) AS total_credits '
          'FROM journal_lines;',
        )
        .getSingle();

    return RestoreExecutionResult(
      isSuccess: true,
      preRestoreSafetyBackupPath: safetyBackupPath,
      recordsRestored: totalRestored,
      restoredTableCounts: tableCounts,
      glTotalDebitsPaisa: finalGl.read<int>('total_debits'),
      glTotalCreditsPaisa: finalGl.read<int>('total_credits'),
      glIsBalanced: true,
      completedAt: DateTime.now().toUtc(),
      reconciliationReport: reconciliationReport,
    );
  }
}
