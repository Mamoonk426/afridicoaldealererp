import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../errors/app_failure.dart';
import '../types/business_date.dart';

/// Exception thrown when a standard transaction is dated prior to the global go-live date.
class PreCutoffPostingException implements Exception {
  final BusinessDate attemptedDate;
  final BusinessDate goLiveDate;

  PreCutoffPostingException(this.attemptedDate, this.goLiveDate);

  @override
  String toString() =>
      'PreCutoffPostingException: Standard posting dated ${attemptedDate.formatIso()} before go-live cut-off date ${goLiveDate.formatIso()} is prohibited. Opening balances must be posted via opening vouchers.';
}

/// Service managing business-local accounting periods and the immutable go-live cut-off.
///
/// Follows Pakistan Standard Time (Asia/Karachi, UTC+05:00).
class PeriodManagementService {
  PeriodManagementService(this._db);

  final AppDatabase _db;

  static const String goLiveSettingsKey = 'GO_LIVE_DATE';

  /// Retrieves the configured global go-live cut-off date, or null if not yet initialized.
  Future<BusinessDate?> getGoLiveDate() async {
    final setting = await (_db.select(
      _db.systemSettings,
    )..where((tbl) => tbl.key.equals(goLiveSettingsKey))).getSingleOrNull();

    if (setting == null) return null;
    return BusinessDate.tryParse(setting.value);
  }

  /// Sets the immutable go-live cut-off date in system preferences.
  Future<void> setGoLiveDate(BusinessDate date) async {
    await _db
        .into(_db.systemSettings)
        .insertOnConflictUpdate(
          SystemSettingsCompanion.insert(
            key: goLiveSettingsKey,
            value: date.formatIso(),
            updatedAt: DateTime.now(),
          ),
        );
  }

  /// Derives the canonical month-period name for a date: e.g. "2026-10".
  static String periodNameForDate(BusinessDate date) {
    final m = date.month.toString().padLeft(2, '0');
    return '${date.year}-$m';
  }

  /// Derives start and end calendar dates for a month in `Asia/Karachi`.
  static (BusinessDate startDate, BusinessDate endDate) boundsForMonth(
    int year,
    int month,
  ) {
    final startDate = BusinessDate(year, month, 1);
    // Find last day of month
    final nextMonth = month == 12
        ? DateTime.utc(year + 1, 1, 1)
        : DateTime.utc(year, month + 1, 1);
    final lastDayDate = nextMonth.subtract(const Duration(days: 1));
    final endDate = BusinessDate(
      lastDayDate.year,
      lastDayDate.month,
      lastDayDate.day,
    );
    return (startDate, endDate);
  }

  /// Retrieves or provisions the accounting period for a given business date.
  Future<AccountingPeriod> getOrCreatePeriodForDate(BusinessDate date) async {
    final periodName = periodNameForDate(date);
    final existing = await (_db.select(
      _db.accountingPeriods,
    )..where((tbl) => tbl.periodName.equals(periodName))).getSingleOrNull();

    if (existing != null) {
      return existing;
    }

    final (start, end) = boundsForMonth(date.year, date.month);
    final newId = 'period-$periodName';

    await _db
        .into(_db.accountingPeriods)
        .insert(
          AccountingPeriodsCompanion.insert(
            id: newId,
            periodName: periodName,
            startDate: start.formatIso(),
            endDate: end.formatIso(),
            isClosed: const Value(false),
          ),
        );

    return (_db.select(
      _db.accountingPeriods,
    )..where((tbl) => tbl.id.equals(newId))).getSingle();
  }

  /// Closes an accounting period, preventing any direct financial edits or postings to that month.
  Future<void> closePeriod(
    String periodName, {
    required String closedBy,
  }) async {
    final period = await (_db.select(
      _db.accountingPeriods,
    )..where((tbl) => tbl.periodName.equals(periodName))).getSingleOrNull();

    if (period == null) {
      throw ValidationFailure(
        message: 'Accounting period "$periodName" does not exist.',
      );
    }

    if (period.isClosed) {
      return; // Already closed
    }

    await (_db.update(
      _db.accountingPeriods,
    )..where((tbl) => tbl.periodName.equals(periodName))).write(
      AccountingPeriodsCompanion(
        isClosed: const Value(true),
        closedAt: Value(DateTime.now()),
        closedBy: Value(closedBy),
      ),
    );
  }

  /// Checks if a date falls inside a closed accounting period.
  Future<bool> isPeriodClosed(BusinessDate date) async {
    final dateStr = date.formatIso();
    final closedPeriod =
        await (_db.select(_db.accountingPeriods)..where(
              (tbl) =>
                  tbl.isClosed.equals(true) &
                  tbl.startDate.isSmallerOrEqualValue(dateStr) &
                  tbl.endDate.isBiggerOrEqualValue(dateStr),
            ))
            .getSingleOrNull();

    return closedPeriod != null;
  }

  /// Validates that a posting date adheres to go-live cutoff and accounting period closure rules.
  ///
  /// Throws [PreCutoffPostingException] if a standard transaction precedes the go-live cut-off.
  /// Throws [LockedPeriodFailure] if posting to a closed month.
  Future<void> validatePostingDate(
    BusinessDate date, {
    bool isOpeningVoucher = false,
  }) async {
    // 1. Enforce global go-live cutoff
    final goLive = await getGoLiveDate();
    if (goLive != null && !isOpeningVoucher && date.isBefore(goLive)) {
      throw PreCutoffPostingException(date, goLive);
    }

    // 2. Enforce period lock
    final closed = await isPeriodClosed(date);
    if (closed) {
      final periodName = periodNameForDate(date);
      throw LockedPeriodFailure(
        message:
            'Cannot post financial operations into closed accounting period "$periodName".',
        periodName: periodName,
      );
    }
  }

  /// Lists all accounting periods recorded in the system.
  Future<List<AccountingPeriod>> getAllPeriods() async {
    return _db.select(_db.accountingPeriods).get();
  }
}

/// Provider for PeriodManagementService.
final periodManagementServiceProvider = Provider<PeriodManagementService>((
  ref,
) {
  final db = ref.watch(appDatabaseProvider);
  return PeriodManagementService(db);
});
