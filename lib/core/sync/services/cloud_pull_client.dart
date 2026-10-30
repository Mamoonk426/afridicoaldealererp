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

      final events = <CloudSyncEvent>[];

      for (final row in response) {
        final rowMap = Map<String, dynamic>.from(row as Map);
        final opId = rowMap['operation_id']?.toString() ?? '';

        // Query corresponding journal entry if any
        CloudJournalEntryDto? journalDto;
        try {
          final journalRes = await supabase
              .from('journal_entries')
              .select(
                'id, operation_id, accounting_date, memo, reversal_of_entry_id, is_reversed, journal_lines(id, account_id, party_id, account_type, debit_paisa, credit_paisa, memo)',
              )
              .eq('operation_id', opId)
              .maybeSingle();

          if (journalRes != null) {
            final jMap = Map<String, dynamic>.from(journalRes);
            final lines =
                (jMap['journal_lines'] as List?)
                    ?.map(
                      (l) => CloudJournalLineDto.fromJson(
                        Map<String, dynamic>.from(l as Map),
                      ),
                    )
                    .toList() ??
                [];
            journalDto = CloudJournalEntryDto(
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
          // If no journal exists or query fails, leave null
        }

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
