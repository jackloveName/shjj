import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/ledger_cloud_codec.dart';
import '../data/ledger_repository.dart';

class GuestLedgerStore {
  GuestLedgerStore({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const _key = 'shjj.guest.temp.v1';
  static const retention = Duration(days: 3);
  final DateTime Function() _now;

  Future<LedgerSnapshot?> load() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        await clear();
        return null;
      }
      final expiresAt = DateTime.tryParse('${decoded['expiresAt']}');
      final data = decoded['data'];
      if (expiresAt == null ||
          !expiresAt.isAfter(_now()) ||
          data is! Map<String, dynamic>) {
        await clear();
        return null;
      }
      return LedgerCloudCodec.decode(data);
    } on Object {
      await clear();
      return null;
    }
  }

  Future<void> save(LedgerSnapshot snapshot) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _key,
      jsonEncode({
        'expiresAt': _now().add(retention).toIso8601String(),
        'data': LedgerCloudCodec.encode(snapshot),
      }),
    );
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_key);
  }
}
