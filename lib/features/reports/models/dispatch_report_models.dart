import '../../../core/identity/identifiers.dart';
import '../../../core/types/business_date.dart';
import '../../../core/types/pkr_amount.dart';
import '../../../core/types/weight_mt.dart';
import '../../deliveries/models/delivery_status.dart';

/// Which actual event date field to filter by in the report (CT-066).
enum DispatchReportDateField {
  effectiveEventDate, // Delivery date, fallback to weighment date, fallback to dispatch date
  deliveryDate,
  weighmentDate,
  dispatchDate,
}

extension DispatchReportDateFieldX on DispatchReportDateField {
  String get label {
    switch (this) {
      case DispatchReportDateField.effectiveEventDate:
        return 'Operational Event Date';
      case DispatchReportDateField.deliveryDate:
        return 'Actual Delivery Date';
      case DispatchReportDateField.weighmentDate:
        return 'Scale Weighment Date';
      case DispatchReportDateField.dispatchDate:
        return 'Dispatch / Loading Date';
    }
  }
}

/// Filter criteria for the Dispatch & Weighment Report (CT-066).
class DispatchReportFilter {
  const DispatchReportFilter({
    this.fromDate,
    this.toDate,
    this.dateField = DispatchReportDateField.effectiveEventDate,
    this.dealNumberQuery,
    this.truckOrDriverQuery,
    this.shortageOnly = false,
    this.deliveryStatus,
  });

  final BusinessDate? fromDate;
  final BusinessDate? toDate;
  final DispatchReportDateField dateField;
  final String? dealNumberQuery;
  final String? truckOrDriverQuery;
  final bool shortageOnly;
  final DeliveryStatus? deliveryStatus;

  DispatchReportFilter copyWith({
    BusinessDate? fromDate,
    BusinessDate? toDate,
    bool clearDates = false,
    DispatchReportDateField? dateField,
    String? dealNumberQuery,
    String? truckOrDriverQuery,
    bool? shortageOnly,
    DeliveryStatus? deliveryStatus,
    bool clearDeliveryStatus = false,
  }) {
    return DispatchReportFilter(
      fromDate: clearDates ? null : (fromDate ?? this.fromDate),
      toDate: clearDates ? null : (toDate ?? this.toDate),
      dateField: dateField ?? this.dateField,
      dealNumberQuery: dealNumberQuery ?? this.dealNumberQuery,
      truckOrDriverQuery: truckOrDriverQuery ?? this.truckOrDriverQuery,
      shortageOnly: shortageOnly ?? this.shortageOnly,
      deliveryStatus: clearDeliveryStatus
          ? null
          : (deliveryStatus ?? this.deliveryStatus),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DispatchReportFilter &&
          runtimeType == other.runtimeType &&
          fromDate == other.fromDate &&
          toDate == other.toDate &&
          dateField == other.dateField &&
          dealNumberQuery == other.dealNumberQuery &&
          truckOrDriverQuery == other.truckOrDriverQuery &&
          shortageOnly == other.shortageOnly &&
          deliveryStatus == other.deliveryStatus;

  @override
  int get hashCode => Object.hash(
    fromDate,
    toDate,
    dateField,
    dealNumberQuery,
    truckOrDriverQuery,
    shortageOnly,
    deliveryStatus,
  );
}

/// Itemized row for a single deal truck dispatch and its operational logistics events (CT-066).
///
/// Invariants:
/// - Represents real operational events and weighbridge readings (CT-061 / CT-062).
/// - Missing weighments or deliveries remain unrecorded (never fabricated or inferred from sales).
/// - Transit shortage is strictly derived from Loading MT minus Delivered MT when delivery is confirmed.
class DispatchWeighmentReportItem {
  const DispatchWeighmentReportItem({
    required this.dealId,
    required this.dealNumber,
    required this.dealStatus,
    required this.dispatchDate,
    required this.loadingWeight,
    this.truckPlate,
    this.driverName,
    this.driverPhone,
    this.originLocation,
    this.supplierName,
    this.hasWeighment = false,
    this.weighmentDate,
    this.scaleName,
    this.slipNumber,
    this.grossWeight,
    this.tareWeight,
    this.netWeight,
    this.weighmentShortage,
    this.hasDelivery = false,
    this.deliveryDate,
    this.destinationLocation,
    this.receiverName,
    this.receivingSlipNumber,
    this.deliveredWeight,
    this.deliveryStatus,
    this.transitShortage,
    this.customerName,
    this.finalizedSoldWeight,
    this.totalFreightPaid = const PkrAmount.zero(),
    this.freightVoucherCount = 0,
    this.biltyNumbers = const [],
  });

  final DealId dealId;
  final String dealNumber;
  final String dealStatus;
  final BusinessDate dispatchDate;
  final WeightMt loadingWeight;

  final String? truckPlate;
  final String? driverName;
  final String? driverPhone;
  final String? originLocation;
  final String? supplierName;

  // Weighbridge slip reading (CT-061)
  final bool hasWeighment;
  final BusinessDate? weighmentDate;
  final String? scaleName;
  final String? slipNumber;
  final WeightMt? grossWeight;
  final WeightMt? tareWeight;
  final WeightMt? netWeight;
  final WeightMt? weighmentShortage;

  // Delivery confirmation (CT-062)
  final bool hasDelivery;
  final BusinessDate? deliveryDate;
  final String? destinationLocation;
  final String? receiverName;
  final String? receivingSlipNumber;
  final WeightMt? deliveredWeight;
  final DeliveryStatus? deliveryStatus;
  final WeightMt? transitShortage;

  // Customer reference
  final String? customerName;
  final WeightMt? finalizedSoldWeight;

  // Transport Freight (CT-065)
  final PkrAmount totalFreightPaid;
  final int freightVoucherCount;
  final List<String> biltyNumbers;

  /// Effective operational event date: actual delivery date, fallback to weighment date,
  /// fallback to dispatch date (CT-066 invariant: uses event timestamp, not purchase date).
  BusinessDate get effectiveEventDate =>
      deliveryDate ?? weighmentDate ?? dispatchDate;

  /// Transit shortage percentage compared to initial loading weight.
  double get shortagePercentage {
    if (transitShortage == null ||
        loadingWeight.inKg <= 0 ||
        transitShortage!.inKg <= 0) {
      return 0.0;
    }
    return (transitShortage!.inKg / loadingWeight.inKg) * 100.0;
  }

  /// Whether a transit shortage has occurred upon delivery confirmation.
  bool get hasTransitShortage => (transitShortage?.inKg ?? 0) > 0;
}

/// Aggregate KPI metrics for the filtered Dispatch & Weighment Report (CT-066).
class DispatchWeighmentReportSummary {
  const DispatchWeighmentReportSummary({
    required this.totalDispatches,
    required this.deliveredCount,
    required this.inTransitCount,
    required this.weighmentRecordedCount,
    required this.shortageCount,
    required this.totalLoadingWeight,
    required this.totalDeliveredWeight,
    required this.totalTransitShortage,
    required this.totalFreightPaid,
  });

  final int totalDispatches;
  final int deliveredCount;
  final int inTransitCount;
  final int weighmentRecordedCount;
  final int shortageCount;

  final WeightMt totalLoadingWeight;
  final WeightMt totalDeliveredWeight;
  final WeightMt totalTransitShortage;
  final PkrAmount totalFreightPaid;

  /// Overall average shortage percentage across all delivered dispatches.
  double get averageShortagePercentage {
    if (totalLoadingWeight.inKg <= 0 || totalTransitShortage.inKg <= 0) {
      return 0.0;
    }
    return (totalTransitShortage.inKg / totalLoadingWeight.inKg) * 100.0;
  }

  factory DispatchWeighmentReportSummary.fromItems(
    List<DispatchWeighmentReportItem> items,
  ) {
    int totalDispatches = items.length;
    int deliveredCount = 0;
    int inTransitCount = 0;
    int weighmentRecordedCount = 0;
    int shortageCount = 0;

    int totalLoadingKg = 0;
    int totalDeliveredKg = 0;
    int totalTransitShortageKg = 0;
    int totalFreightPaisa = 0;

    for (final item in items) {
      totalLoadingKg += item.loadingWeight.inKg;

      if (item.hasWeighment) {
        weighmentRecordedCount++;
      }

      if (item.hasDelivery) {
        deliveredCount++;
        totalDeliveredKg += item.deliveredWeight?.inKg ?? 0;
        if (item.hasTransitShortage) {
          shortageCount++;
          totalTransitShortageKg += item.transitShortage?.inKg ?? 0;
        }
      } else {
        inTransitCount++;
      }

      totalFreightPaisa += item.totalFreightPaid.paisa;
    }

    return DispatchWeighmentReportSummary(
      totalDispatches: totalDispatches,
      deliveredCount: deliveredCount,
      inTransitCount: inTransitCount,
      weighmentRecordedCount: weighmentRecordedCount,
      shortageCount: shortageCount,
      totalLoadingWeight: WeightMt.fromKg(totalLoadingKg),
      totalDeliveredWeight: WeightMt.fromKg(totalDeliveredKg),
      totalTransitShortage: WeightMt.fromKg(totalTransitShortageKg),
      totalFreightPaid: PkrAmount.fromPaisa(totalFreightPaisa),
    );
  }
}
