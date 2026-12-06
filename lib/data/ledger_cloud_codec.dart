import '../data/ledger_repository.dart';
import '../models.dart';
import 'ledger_logic.dart';

abstract final class LedgerCloudCodec {
  static Map<String, dynamic> encode(LedgerSnapshot snapshot) => {
    'version': 1,
    'savedAt': DateTime.now().toIso8601String(),
    'records': snapshot.records.map((item) => item.toJson()).toList(),
    'items': snapshot.items.map((item) => item.toJson()).toList(),
    'contacts': snapshot.contacts.map((item) => item.toJson()).toList(),
    'deleted': {
      for (final entry in snapshot.deleted.entries)
        entry.key: {
          for (final item in entry.value.entries)
            item.key: item.value.toIso8601String(),
        },
    },
  };

  static LedgerSnapshot decode(Map<String, dynamic> json) {
    final records = LedgerLogic.ensureUniqueRecordIds(
      _maps(json['records']).map(BorrowRecord.fromJson),
    );
    return LedgerSnapshot(
      records: records,
      items: _maps(json['items']).map(LibraryItem.fromJson).toList(),
      contacts: _maps(json['contacts']).map(ContactRecord.fromJson).toList(),
      deleted: _deleted(json['deleted']),
    );
  }

  static LedgerSnapshot merge(LedgerSnapshot remote, LedgerSnapshot local) {
    final deleted = <String, Map<String, DateTime>>{};
    for (final snapshot in [remote, local]) {
      for (final entry in snapshot.deleted.entries) {
        final target = deleted.putIfAbsent(entry.key, () => {});
        for (final item in entry.value.entries) {
          final existing = target[item.key];
          if (existing == null || item.value.isAfter(existing)) {
            target[item.key] = item.value;
          }
        }
      }
    }

    final records = <String, BorrowRecord>{
      for (final item in remote.records) item.id: item,
    };
    for (final item in local.records) {
      final existing = records[item.id];
      if (existing == null ||
          _preferLocal(item.updatedAt, existing.updatedAt)) {
        records[item.id] = item;
      }
    }
    final items = <String, LibraryItem>{
      for (final item in remote.items) item.name: item,
    };
    for (final item in local.items) {
      final existing = items[item.name];
      if (existing == null ||
          _preferLocal(item.updatedAt, existing.updatedAt)) {
        items[item.name] = item;
      }
    }
    final contacts = <String, ContactRecord>{
      for (final item in remote.contacts) item.name: item,
    };
    for (final item in local.contacts) {
      final existing = contacts[item.name];
      if (existing == null ||
          _preferLocal(item.updatedAt, existing.updatedAt)) {
        contacts[item.name] = item;
      }
    }

    deleted['records']?.keys.forEach(records.remove);
    deleted['items']?.keys.forEach(items.remove);
    deleted['contacts']?.keys.forEach(contacts.remove);

    return LedgerSnapshot(
      records: records.values.toList()
        ..sort((a, b) => _recordTime(b).compareTo(_recordTime(a))),
      items: items.values.toList()..sort((a, b) => a.name.compareTo(b.name)),
      contacts: contacts.values.toList()
        ..sort((a, b) => a.name.compareTo(b.name)),
      deleted: deleted,
    );
  }

  static DateTime _recordTime(BorrowRecord record) =>
      record.occurredAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  static bool _preferLocal(DateTime? local, DateTime? remote) {
    if (local == null) return remote == null;
    if (remote == null) return true;
    return !local.isBefore(remote);
  }

  static List<Map<String, dynamic>> _maps(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, Map<String, DateTime>> _deleted(dynamic value) {
    if (value is! Map) return const {};
    final result = <String, Map<String, DateTime>>{};
    for (final entry in value.entries) {
      final raw = entry.value;
      if (raw is! Map) continue;
      final values = <String, DateTime>{};
      for (final item in raw.entries) {
        final time = DateTime.tryParse('${item.value}');
        if (time != null) values['${item.key}'] = time;
      }
      if (values.isNotEmpty) result['${entry.key}'] = values;
    }
    return result;
  }
}
