import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Single double-entry journal leg received from cloud synchronization (CT-080).
@immutable
class CloudJournalLineDto {
  const CloudJournalLineDto({
    required this.id,
    this.accountId,
    this.partyId,
    required this.accountType,
    required this.debitPaisa,
    required this.creditPaisa,
    this.memo,
  });

  final String id;
  final String? accountId;
  final String? partyId;
  final String accountType;
  final int debitPaisa;
  final int creditPaisa;
  final String? memo;

  factory CloudJournalLineDto.fromJson(Map<String, dynamic> json) {
    return CloudJournalLineDto(
      id: json['id']?.toString() ?? '',
      accountId: json['account_id']?.toString(),
      partyId: json['party_id']?.toString(),
      accountType: json['account_type']?.toString() ?? 'asset',
      debitPaisa: (json['debit_paisa'] as num?)?.toInt() ?? 0,
      creditPaisa: (json['credit_paisa'] as num?)?.toInt() ?? 0,
      memo: json['memo']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'account_id': accountId,
    'party_id': partyId,
    'account_type': accountType,
    'debit_paisa': debitPaisa,
    'credit_paisa': creditPaisa,
    'memo': memo,
  };
}

/// Balanced journal entry header received from cloud synchronization (CT-080).
@immutable
class CloudJournalEntryDto {
  const CloudJournalEntryDto({
    required this.id,
    required this.operationId,
    required this.accountingDate,
    this.memo,
    this.reversalOfEntryId,
    this.isReversed = false,
    required this.lines,
  });

  final String id;
  final String operationId;
  final String accountingDate;
  final String? memo;
  final String? reversalOfEntryId;
  final bool isReversed;
  final List<CloudJournalLineDto> lines;

  factory CloudJournalEntryDto.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'] as List? ?? [];
    return CloudJournalEntryDto(
      id: json['id']?.toString() ?? '',
      operationId: json['operation_id']?.toString() ?? '',
      accountingDate: json['accounting_date']?.toString() ?? '',
      memo: json['memo']?.toString(),
      reversalOfEntryId: json['reversal_of_entry_id']?.toString(),
      isReversed: json['is_reversed'] == true,
      lines: rawLines
          .map(
            (l) => CloudJournalLineDto.fromJson(
              Map<String, dynamic>.from(l as Map),
            ),
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'operation_id': operationId,
    'accounting_date': accountingDate,
    'memo': memo,
    'reversal_of_entry_id': reversalOfEntryId,
    'is_reversed': isReversed,
    'lines': lines.map((l) => l.toJson()).toList(),
  };
}

/// Remote sync event pulled from the authoritative cloud stream (CT-080 / Architecture §7).
@immutable
class CloudSyncEvent {
  const CloudSyncEvent({
    required this.id,
    required this.operationId,
    required this.dealerId,
    required this.aggregateType,
    required this.aggregateId,
    required this.eventType,
    required this.payload,
    required this.createdAt,
    required this.cursor,
    this.journalEntry,
  });

  final String id;
  final String operationId;
  final String dealerId;
  final String aggregateType;
  final String aggregateId;
  final String eventType;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final String cursor;
  final CloudJournalEntryDto? journalEntry;

  factory CloudSyncEvent.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> payloadMap = {};
    final rawPayload = json['payload_json'] ?? json['payload'];
    if (rawPayload is Map) {
      payloadMap = Map<String, dynamic>.from(rawPayload);
    } else if (rawPayload is String && rawPayload.isNotEmpty) {
      try {
        payloadMap = jsonDecode(rawPayload) as Map<String, dynamic>;
      } catch (_) {
        payloadMap = {};
      }
    }

    final createdAtParsed =
        DateTime.tryParse(json['created_at']?.toString() ?? '') ??
        DateTime.now();

    return CloudSyncEvent(
      id: json['id']?.toString() ?? '',
      operationId: json['operation_id']?.toString() ?? '',
      dealerId: json['dealer_id']?.toString() ?? '',
      aggregateType: json['aggregate_type']?.toString() ?? '',
      aggregateId: json['aggregate_id']?.toString() ?? '',
      eventType: json['event_type']?.toString() ?? '',
      payload: payloadMap,
      createdAt: createdAtParsed,
      cursor:
          json['cursor']?.toString() ??
          json['created_at']?.toString() ??
          createdAtParsed.toIso8601String(),
      journalEntry: json['journal_entry'] != null
          ? CloudJournalEntryDto.fromJson(
              Map<String, dynamic>.from(json['journal_entry'] as Map),
            )
          : null,
    );
  }
}
