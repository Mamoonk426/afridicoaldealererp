/// Standard expense category classification for coal trading operations.
///
/// Direct costs are attached to a specific deal (CT-051) and capitalized into inventory (or COGS post-sale).
/// General costs are operating overheads without deal attribution (CT-052).
enum ExpenseCategory {
  freight('Freight / Transport'),
  loading('Loading / Labour'),
  unloading('Unloading / Dumper'),
  weighbridge('Weighbridge Fee'),
  munshiana('Munshiana / Commission'),
  taxRoyalty('Tax / Cess / Royalty'),
  miscLanded('Miscellaneous Landed Cost'),
  officeRent('Office Rent'),
  utilities('Electricity & Utilities'),
  salaries('Staff Salaries'),
  teaRefreshment('Tea & Refreshments'),
  generalOverhead('General Operating Overhead');

  const ExpenseCategory(this.displayName);

  final String displayName;

  /// Whether this category represents a direct landed cost attached to a coal deal.
  bool get isDirectLandedCost =>
      this == freight ||
      this == loading ||
      this == unloading ||
      this == weighbridge ||
      this == munshiana ||
      this == taxRoyalty ||
      this == miscLanded;

  /// Whether this category represents general operating overhead (CT-052).
  bool get isGeneralOverhead => !isDirectLandedCost;

  /// Available categories for general overhead expense vouchers (CT-052).
  static List<ExpenseCategory> get generalCategories =>
      values.where((c) => c.isGeneralOverhead).toList();

  /// Available categories for direct landed cost vouchers (CT-051).
  static List<ExpenseCategory> get directCategories =>
      values.where((c) => c.isDirectLandedCost).toList();

  static ExpenseCategory parse(String value) {
    return ExpenseCategory.values.firstWhere(
      (e) =>
          e.name.toLowerCase() == value.toLowerCase() ||
          e.displayName.toLowerCase() == value.toLowerCase(),
      orElse: () => ExpenseCategory.miscLanded,
    );
  }
}
