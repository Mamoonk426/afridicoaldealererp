import 'package:flutter/foundation.dart';

final _dealNumberRegex = RegExp(r'^D-([A-Za-z0-9_-]+)-([0-9]{6,})$');

/// Permanent, offline-safe human-facing deal reference: `D-<prefix>-<sequence>`.
/// Example: `D-DSK-000001`, `D-MOB-000001`.
///
/// Invariants:
/// - Immutable once assigned.
/// - Never renumbered after remote sync.
/// - Generated from provisioned device prefix and atomic increasing local sequence.
@immutable
class DealNumber implements Comparable<DealNumber> {
  const DealNumber._({
    required this.devicePrefix,
    required this.sequence,
    required this.formatted,
  });

  /// The unique installation device prefix (e.g. 'DSK', 'MOB', 'DSK-02').
  final String devicePrefix;

  /// The local monotonic sequence number (>= 1).
  final int sequence;

  /// The full formatted string (e.g. 'D-DSK-000001').
  final String formatted;

  /// Factory constructing a DealNumber from a validated device prefix and integer sequence.
  factory DealNumber.fromSequence({
    required String prefix,
    required int sequence,
  }) {
    final cleanPrefix = prefix.trim().toUpperCase();
    if (cleanPrefix.isEmpty) {
      throw ArgumentError.value(
        prefix,
        'prefix',
        'Device prefix cannot be empty.',
      );
    }
    if (!RegExp(r'^[A-Z0-9_-]+$').hasMatch(cleanPrefix)) {
      throw ArgumentError.value(
        prefix,
        'prefix',
        'Device prefix must contain only alphanumeric characters, underscores or hyphens. Got: "$prefix"',
      );
    }
    if (sequence < 1) {
      throw ArgumentError.value(
        sequence,
        'sequence',
        'Deal sequence number must be a positive integer >= 1. Got: $sequence',
      );
    }

    final formattedSeq = sequence.toString().padLeft(6, '0');
    final formatted = 'D-$cleanPrefix-$formattedSeq';

    return DealNumber._(
      devicePrefix: cleanPrefix,
      sequence: sequence,
      formatted: formatted,
    );
  }

  /// Parses an existing formatted deal number string (e.g. 'D-DSK-000001').
  factory DealNumber.parse(String input) {
    final trimmed = input.trim();
    final match = _dealNumberRegex.firstMatch(trimmed);
    if (match == null) {
      throw FormatException(
        'Invalid deal number format. Expected format "D-<prefix>-<sequence>" (e.g. "D-DSK-000001"). Got: "$input"',
      );
    }

    final prefix = match.group(1)!.toUpperCase();
    final sequence = int.parse(match.group(2)!);

    return DealNumber.fromSequence(prefix: prefix, sequence: sequence);
  }

  /// Tries to parse a deal number string, returning null if invalid.
  static DealNumber? tryParse(String? input) {
    if (input == null) return null;
    try {
      return DealNumber.parse(input);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DealNumber &&
          devicePrefix == other.devicePrefix &&
          sequence == other.sequence;

  @override
  int get hashCode => Object.hash(devicePrefix, sequence);

  @override
  int compareTo(DealNumber other) {
    final prefixComp = devicePrefix.compareTo(other.devicePrefix);
    if (prefixComp != 0) return prefixComp;
    return sequence.compareTo(other.sequence);
  }

  bool operator <(DealNumber other) => compareTo(other) < 0;
  bool operator <=(DealNumber other) => compareTo(other) <= 0;
  bool operator >(DealNumber other) => compareTo(other) > 0;
  bool operator >=(DealNumber other) => compareTo(other) >= 0;

  @override
  String toString() => formatted;
}
