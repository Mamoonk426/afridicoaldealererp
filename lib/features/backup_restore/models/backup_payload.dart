/// Container for all business data tables included in a versioned export (CT-084).
///
/// Invariants:
/// - Pure business data; contains NO credentials, PIN hashes, or OAuth tokens (SEC-AUTH-02).
/// - Contains immutable double-entry journal lines for financial balance verification.
/// - Serializes to/from structured JSON with deterministic keys.
class BackupPayload {
  const BackupPayload({
    this.dealerProfile,
    this.systemSettings = const [],
    this.accountingPeriods = const [],
    this.parties = const [],
    this.trucks = const [],
    this.drivers = const [],
    this.bankAccounts = const [],
    this.deals = const [],
    this.purchases = const [],
    this.sales = const [],
    this.weighments = const [],
    this.deliveries = const [],
    this.virtualInventoryLots = const [],
    this.paymentVouchers = const [],
    this.expenseVouchers = const [],
    this.expenseLines = const [],
    this.ownerDrawings = const [],
    this.journalEntries = const [],
    this.journalLines = const [],
    this.devices = const [],
  });

  final Map<String, dynamic>? dealerProfile;
  final List<Map<String, dynamic>> systemSettings;
  final List<Map<String, dynamic>> accountingPeriods;
  final List<Map<String, dynamic>> parties;
  final List<Map<String, dynamic>> trucks;
  final List<Map<String, dynamic>> drivers;
  final List<Map<String, dynamic>> bankAccounts;
  final List<Map<String, dynamic>> deals;
  final List<Map<String, dynamic>> purchases;
  final List<Map<String, dynamic>> sales;
  final List<Map<String, dynamic>> weighments;
  final List<Map<String, dynamic>> deliveries;
  final List<Map<String, dynamic>> virtualInventoryLots;
  final List<Map<String, dynamic>> paymentVouchers;
  final List<Map<String, dynamic>> expenseVouchers;
  final List<Map<String, dynamic>> expenseLines;
  final List<Map<String, dynamic>> ownerDrawings;
  final List<Map<String, dynamic>> journalEntries;
  final List<Map<String, dynamic>> journalLines;
  final List<Map<String, dynamic>> devices;

  /// Returns the exact count of records for each table.
  Map<String, int> getEntityCounts() {
    return {
      'dealerProfile': dealerProfile != null ? 1 : 0,
      'systemSettings': systemSettings.length,
      'accountingPeriods': accountingPeriods.length,
      'parties': parties.length,
      'trucks': trucks.length,
      'drivers': drivers.length,
      'bankAccounts': bankAccounts.length,
      'deals': deals.length,
      'purchases': purchases.length,
      'sales': sales.length,
      'weighments': weighments.length,
      'deliveries': deliveries.length,
      'virtualInventoryLots': virtualInventoryLots.length,
      'paymentVouchers': paymentVouchers.length,
      'expenseVouchers': expenseVouchers.length,
      'expenseLines': expenseLines.length,
      'ownerDrawings': ownerDrawings.length,
      'journalEntries': journalEntries.length,
      'journalLines': journalLines.length,
      'devices': devices.length,
    };
  }

  /// Calculates total debit and credit amounts in paisas across all journal lines in this payload.
  ({int totalDebits, int totalCredits, bool isBalanced})
  calculateJournalTotals() {
    int debits = 0;
    int credits = 0;
    for (final line in journalLines) {
      final debit =
          line['debitPaisa'] as int? ??
          int.tryParse(line['debitPaisa']?.toString() ?? '0') ??
          line['debitAmount'] as int? ??
          int.tryParse(line['debitAmount']?.toString() ?? '0') ??
          0;
      final credit =
          line['creditPaisa'] as int? ??
          int.tryParse(line['creditPaisa']?.toString() ?? '0') ??
          line['creditAmount'] as int? ??
          int.tryParse(line['creditAmount']?.toString() ?? '0') ??
          0;
      debits += debit;
      credits += credit;
    }
    return (
      totalDebits: debits,
      totalCredits: credits,
      isBalanced: debits == credits,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (dealerProfile != null) 'dealerProfile': dealerProfile,
      'systemSettings': systemSettings,
      'accountingPeriods': accountingPeriods,
      'parties': parties,
      'trucks': trucks,
      'drivers': drivers,
      'bankAccounts': bankAccounts,
      'deals': deals,
      'purchases': purchases,
      'sales': sales,
      'weighments': weighments,
      'deliveries': deliveries,
      'virtualInventoryLots': virtualInventoryLots,
      'paymentVouchers': paymentVouchers,
      'expenseVouchers': expenseVouchers,
      'expenseLines': expenseLines,
      'ownerDrawings': ownerDrawings,
      'journalEntries': journalEntries,
      'journalLines': journalLines,
      'devices': devices,
    };
  }

  factory BackupPayload.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> parseList(String key) {
      final list = json[key] as List<dynamic>?;
      if (list == null) return const [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }

    return BackupPayload(
      dealerProfile: json['dealerProfile'] != null
          ? Map<String, dynamic>.from(json['dealerProfile'] as Map)
          : null,
      systemSettings: parseList('systemSettings'),
      accountingPeriods: parseList('accountingPeriods'),
      parties: parseList('parties'),
      trucks: parseList('trucks'),
      drivers: parseList('drivers'),
      bankAccounts: parseList('bankAccounts'),
      deals: parseList('deals'),
      purchases: parseList('purchases'),
      sales: parseList('sales'),
      weighments: parseList('weighments'),
      deliveries: parseList('deliveries'),
      virtualInventoryLots: parseList('virtualInventoryLots'),
      paymentVouchers: parseList('paymentVouchers'),
      expenseVouchers: parseList('expenseVouchers'),
      expenseLines: parseList('expenseLines'),
      ownerDrawings: parseList('ownerDrawings'),
      journalEntries: parseList('journalEntries'),
      journalLines: parseList('journalLines'),
      devices: parseList('devices'),
    );
  }
}
