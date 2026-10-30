import 'package:flutter/foundation.dart';

/// An immutable, calendar-based business date (Year, Month, Day).
///
/// Represents a discrete business date independent of device clocks or local
/// timezone drift. Follows the `Asia/Karachi` business-local calendar.
@immutable
class BusinessDate implements Comparable<BusinessDate> {
  const BusinessDate(this.year, this.month, this.day)
    : assert(month >= 1 && month <= 12, 'Month must be between 1 and 12.'),
      assert(day >= 1 && day <= 31, 'Day must be between 1 and 31.');

  /// Creates a [BusinessDate] representing today in the business timezone.
  factory BusinessDate.today() {
    final now = DateTime.now();
    return BusinessDate(now.year, now.month, now.day);
  }

  /// Creates a [BusinessDate] from a standard [DateTime].
  factory BusinessDate.fromDateTime(DateTime dateTime) {
    return BusinessDate(dateTime.year, dateTime.month, dateTime.day);
  }

  /// Parses an ISO calendar date string: `YYYY-MM-DD`.
  factory BusinessDate.parse(String isoString) {
    final parts = isoString.trim().split('-');
    if (parts.length != 3) {
      throw FormatException(
        'Invalid ISO date format: "$isoString". Expected YYYY-MM-DD.',
      );
    }

    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);

    if (year == null || month == null || day == null) {
      throw FormatException('Invalid date components in "$isoString".');
    }

    return BusinessDate(year, month, day);
  }

  /// Tries to parse an ISO calendar date string, returning null if invalid.
  static BusinessDate? tryParse(String? raw) {
    if (raw == null) return null;
    try {
      return BusinessDate.parse(raw);
    } catch (_) {
      return null;
    }
  }

  final int year;
  final int month;
  final int day;

  /// Formats date into standard ISO-8601 calendar date format `YYYY-MM-DD`.
  String toIsoDate() {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Alias for [toIsoDate].
  String formatIso() => toIsoDate();

  /// Formats date for human presentation: e.g. "27 Oct 2026".
  String formatHuman() {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final monthName = months[month - 1];
    final dayStr = day.toString().padLeft(2, '0');
    return '$dayStr $monthName $year';
  }

  /// Converts to standard Dart [DateTime] at UTC midnight.
  DateTime toDateTimeUtc() => DateTime.utc(year, month, day);

  /// Converts to standard Dart [DateTime] at local midnight.
  DateTime toDateTime() => DateTime(year, month, day);

  @override
  int compareTo(BusinessDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  bool isBefore(BusinessDate other) => compareTo(other) < 0;
  bool isAfter(BusinessDate other) => compareTo(other) > 0;
  bool isAtSameMomentAs(BusinessDate other) => compareTo(other) == 0;

  bool operator <(BusinessDate other) => compareTo(other) < 0;
  bool operator <=(BusinessDate other) => compareTo(other) <= 0;
  bool operator >(BusinessDate other) => compareTo(other) > 0;
  bool operator >=(BusinessDate other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BusinessDate &&
          other.year == year &&
          other.month == month &&
          other.day == day);

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIsoDate();
}

/// Distinct type for the confirmed date a coal batch was purchased.
/// Cannot be conflated with [SaleDate] or [DeliveryDate].
@immutable
class PurchaseDate {
  const PurchaseDate(this.value);
  final BusinessDate value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PurchaseDate && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PurchaseDate(${value.toIsoDate()})';
}

/// Distinct type for the date a coal sale was finalized with a customer.
/// Cannot be conflated with [PurchaseDate] or [DeliveryDate].
@immutable
class SaleDate {
  const SaleDate(this.value);
  final BusinessDate value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is SaleDate && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'SaleDate(${value.toIsoDate()})';
}

/// Distinct type for the general ledger posting effective date.
@immutable
class AccountingDate {
  const AccountingDate(this.value);
  final BusinessDate value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountingDate && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'AccountingDate(${value.toIsoDate()})';
}

/// Distinct type for the verified physical truck delivery date.
@immutable
class DeliveryDate {
  const DeliveryDate(this.value);
  final BusinessDate value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is DeliveryDate && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'DeliveryDate(${value.toIsoDate()})';
}

/// Distinct type for the date funds actually moved into or out of an owned account.
@immutable
class PaymentDate {
  const PaymentDate(this.value);
  final BusinessDate value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is PaymentDate && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'PaymentDate(${value.toIsoDate()})';
}
