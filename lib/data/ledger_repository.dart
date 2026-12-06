import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';
import '../data.dart';
import 'ledger_logic.dart';

class LedgerSnapshot {
  const LedgerSnapshot({
    required this.records,
    required this.items,
    required this.contacts,
    this.deleted = const {},
  });

  final List<BorrowRecord> records;
  final List<LibraryItem> items;
  final List<ContactRecord> contacts;
  final Map<String, Map<String, DateTime>> deleted;
}

enum LedgerLoadStatus { missing, loaded, recovered, corrupted }

class LedgerLoadResult {
  const LedgerLoadResult({
    required this.status,
    this.snapshot,
    this.recoverySaved = false,
  });

  final LedgerLoadStatus status;
  final LedgerSnapshot? snapshot;
  final bool recoverySaved;
}

class LedgerRepository {
  static const _ledgerKey = 'shjj.ledger.v1';
  static const _backupKey = 'shjj.ledger.v1.backup';
  static const _recoveryKey = 'shjj.ledger.v1.recovery';
  Future<void> _writeTail = Future.value();
  String? _accountScope;
  bool _persistEnabled = true;

  String get _scopedLedgerKey =>
      _accountScope == null ? _ledgerKey : '$_ledgerKey.account.$_accountScope';
  String get _scopedBackupKey =>
      _accountScope == null ? _backupKey : '$_backupKey.account.$_accountScope';
  String get _scopedRecoveryKey => _accountScope == null
      ? _recoveryKey
      : '$_recoveryKey.account.$_accountScope';

  void useAccount(String? phone) {
    final normalized = phone?.replaceAll(RegExp(r'\D'), '');
    _accountScope = normalized == null || normalized.isEmpty
        ? null
        : normalized;
  }

  void setLocalPersist(bool enabled) {
    _persistEnabled = enabled;
  }

  Future<void> clearGuestScope() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_ledgerKey);
    await preferences.remove(_backupKey);
    await preferences.remove(_recoveryKey);
  }

  Future<LedgerLoadResult> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final primary = preferences.getString(_scopedLedgerKey);
      final backup = preferences.getString(_scopedBackupKey);
      if ((primary == null || primary.isEmpty) &&
          (backup == null || backup.isEmpty)) {
        return const LedgerLoadResult(status: LedgerLoadStatus.missing);
      }

      if (primary != null && primary.isNotEmpty) {
        try {
          return LedgerLoadResult(
            status: LedgerLoadStatus.loaded,
            snapshot: _decodeSnapshot(primary),
          );
        } catch (_) {
          await preferences.setString(_scopedRecoveryKey, primary);
        }
      }

      if (backup != null && backup.isNotEmpty) {
        try {
          return LedgerLoadResult(
            status: LedgerLoadStatus.recovered,
            snapshot: _decodeSnapshot(backup),
            recoverySaved: true,
          );
        } catch (_) {
          await preferences.setString(_scopedRecoveryKey, backup);
        }
      }

      return const LedgerLoadResult(
        status: LedgerLoadStatus.corrupted,
        recoverySaved: true,
      );
    } catch (_) {
      return const LedgerLoadResult(status: LedgerLoadStatus.corrupted);
    }
  }

  Future<bool> save(LedgerSnapshot snapshot) {
    if (!_persistEnabled) return Future.value(true);
    final primaryKey = _scopedLedgerKey;
    final backupKey = _scopedBackupKey;
    final completion = Completer<bool>();
    final encoded = jsonEncode({
      'records': snapshot.records.map((record) => record.toJson()).toList(),
      'items': snapshot.items.map((item) => item.toJson()).toList(),
      'contacts': snapshot.contacts.map((contact) => contact.toJson()).toList(),
      'deleted': {
        for (final entry in snapshot.deleted.entries)
          entry.key: {
            for (final item in entry.value.entries)
              item.key: item.value.toIso8601String(),
          },
      },
    });
    _writeTail = _writeTail.then((_) async {
      try {
        final preferences = await SharedPreferences.getInstance();
        final current = preferences.getString(primaryKey);
        if (current != null && current.isNotEmpty) {
          try {
            _decodeSnapshot(current);
            await preferences.setString(backupKey, current);
          } catch (_) {
            // Keep the last valid backup instead of replacing it with bad data.
          }
        }
        completion.complete(await preferences.setString(primaryKey, encoded));
      } catch (_) {
        completion.complete(false);
      }
    });
    return completion.future;
  }

  Future<bool> clear() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final removedPrimary = await preferences.remove(_scopedLedgerKey);
      final removedBackup = await preferences.remove(_scopedBackupKey);
      final removedRecovery = await preferences.remove(_scopedRecoveryKey);
      return removedPrimary && removedBackup && removedRecovery;
    } catch (_) {
      return false;
    }
  }

  LedgerSnapshot _decodeSnapshot(String encoded) {
    final json = jsonDecode(encoded);
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Ledger root must be an object');
    }
    final records = LedgerLogic.ensureUniqueRecordIds(
      (json['records'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(BorrowRecord.fromJson),
    );
    final items = (json['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(LibraryItem.fromJson)
        .toList();
    final contacts = (json['contacts'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ContactRecord.fromJson)
        .toList();
    final deleted = <String, Map<String, DateTime>>{};
    final rawDeleted = json['deleted'];
    if (rawDeleted is Map) {
      for (final entry in rawDeleted.entries) {
        final values = entry.value;
        if (values is! Map) continue;
        final parsed = <String, DateTime>{};
        for (final item in values.entries) {
          final time = DateTime.tryParse('${item.value}');
          if (time != null) parsed['${item.key}'] = time;
        }
        if (parsed.isNotEmpty) deleted['${entry.key}'] = parsed;
      }
    }
    return LedgerSnapshot(
      records: records,
      items: items,
      contacts: json.containsKey('contacts')
          ? contacts
          : List.of(SampleData.contacts),
      deleted: deleted,
    );
  }
}
