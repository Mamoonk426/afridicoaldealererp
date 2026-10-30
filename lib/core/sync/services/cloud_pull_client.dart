import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/cloud_sync_event.dart';

/// Interface for pulling chronological sync events from the cloud backend (CT-080).
abstract class CloudPullClient {
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  });
}

/// Supabase PostgREST client implementation for cloud event pull (CT-080 / Architecture §7).
class SupabaseCloudPullClient implements CloudPullClient {
  const SupabaseCloudPullClient({this.client});

  final SupabaseClient? client;

  @override
  Future<List<CloudSyncEvent>> pullEvents({
    required String dealerId,
    String? afterCursor,
    int limit = 100,
  }) async {
    final supabase = client;
    if (supabase == null) {
      return [];
    }

    try {
      var filter = supabase
          .from('sync_events')
          .select('''
            id,
            operation_id,
            dealer_id,
            aggregate_type,
            aggregate_id,
            event_type,
            payload_json,
            created_at
          ''')
          .eq('dealer_id', dealerId);

      if (afterCursor != null && afterCursor.isNotEmpty) {
        filter = filter.gt('created_at', afterCursor);
      }

      final response = await filter
          .order('created_at', ascending: true)
          .limit(limit);

      if (response.isEmpty) return [];

      // Collect all operation IDs in this batch to query corresponding journal entries in a single round-trip
      final opIds = response
          .map((r) => (r as Map)['operation_id']?.toString())
          .where((id) => id != null && id.isNotEmpty)
          .cast<String>()
          .toSet()
          .toList();

      final journalMap = <String, CloudJournalEntryDto>{};
      if (opIds.isNotEmpty) {
        try {
          final journalResList = await supabase
              .from('journal_entries')
              .select(
                'id, operation_id, accounting_date, memo, reversal_of_entry_id, is_reversed, journal_lines(id, account_id, party_id, account_type, debit_paisa, credit_paisa, memo)',
              )
              .inFilter('operation_id', opIds);

          for (final jRes in journalResList) {
            final jMap = Map<String, dynamic>.from(jRes as Map);
            final opId = jMap['operation_id']?.toString() ?? '';
            final lines =
                (jMap['journal_lines'] as List?)
                    ?.map(
                      (l) => CloudJournalLineDto.fromJson(
                        Map<String, dynamic>.from(l as Map),
                      ),
                    )
                    .toList() ??
                [];
            journalMap[opId] = CloudJournalEntryDto(
              id: jMap['id']?.toString() ?? '',
              operationId: opId,
              accountingDate: jMap['accounting_date']?.toString() ?? '',
              memo: jMap['memo']?.toString(),
              reversalOfEntryId: jMap['reversal_of_entry_id']?.toString(),
              isReversed: jMap['is_reversed'] == true,
              lines: lines,
            );
          }
        } catch (_) {
          // If journal query fails or table empty, proceed with empty map
        }
      }

      final events = <CloudSyncEvent>[];

      for (final row in response) {
        final rowMap = Map<String, dynamic>.from(row as Map);
        final opId = rowMap['operation_id']?.toString() ?? '';
        final journalDto = journalMap[opId];

        events.add(
          CloudSyncEvent(
            id: rowMap['id']?.toString() ?? '',
            operationId: opId,
            dealerId: rowMap['dealer_id']?.toString() ?? dealerId,
            aggregateType: rowMap['aggregate_type']?.toString() ?? '',
            aggregateId: rowMap['aggregate_id']?.toString() ?? '',
            eventType: rowMap['event_type']?.toString() ?? '',
            payload: rowMap['payload_json'] is Map
                ? Map<String, dynamic>.from(rowMap['payload_json'] as Map)
                : {},
            createdAt:
                DateTime.tryParse(rowMap['created_at']?.toString() ?? '') ??
                DateTime.now(),
            cursor: rowMap['created_at']?.toString() ?? '',
            journalEntry: journalDto,
          ),
        );
      }

      return events;
    } catch (_) {
      return [];
    }
  }
}
