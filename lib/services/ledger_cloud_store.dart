import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'api/config_api.dart';

class LedgerCloudStore {
  LedgerCloudStore(this.configApi);

  static const _prefix = 'SHJJ_USER_DATA_V1';
  static const _gzipPrefix = 'SHJJ_GZIP_V1:';
  final ConfigApi configApi;
  Future<void> _writeQueue = Future<void>.value();

  static String configKeyFor(String phone) {
    final normalized = phone.replaceAll(RegExp(r'\D'), '');
    return normalized.isEmpty ? _prefix : '${_prefix}_$normalized';
  }

  static String pendingKeyFor(String phone) {
    return 'shjj.cloud.pending.${phone.replaceAll(RegExp(r'\D'), '')}';
  }

  Future<bool> hasPendingChanges(String phone) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(pendingKeyFor(phone)) ?? false;
  }

  Future<void> markPending(String phone) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(pendingKeyFor(phone), true);
  }

  Future<void> clearPending(String phone) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(pendingKeyFor(phone));
  }

  Future<Map<String, dynamic>?> load(String phone) async {
    dynamic value;
    try {
      value = await configApi.getUserConfig(configKeyFor(phone));
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
    for (var depth = 0; depth < 5; depth++) {
      if (value == null) return null;
      if (value is String) {
        final trimmed = value.trim();
        if (trimmed.isEmpty || trimmed == 'null') return null;
        if (trimmed.startsWith(_gzipPrefix)) {
          final bytes = base64Decode(trimmed.substring(_gzipPrefix.length));
          value = utf8.decode(gzip.decode(bytes));
          continue;
        }
        try {
          value = jsonDecode(trimmed);
        } on FormatException {
          return null;
        }
        continue;
      }
      if (value is List) {
        value = value.isEmpty ? null : value.first;
        continue;
      }
      if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        if (map.containsKey('records') &&
            map.containsKey('items') &&
            map.containsKey('contacts')) {
          return map;
        }
        value =
            map['paramValue'] ?? map['value'] ?? map['data'] ?? map['config'];
        continue;
      }
      return null;
    }
    return null;
  }

  Future<void> save(String phone, Map<String, dynamic> data) {
    final key = configKeyFor(phone);
    final encoded = _encode(data);
    _writeQueue = _writeQueue.catchError((Object _) {}).then((_) async {
      await configApi.saveUserConfig(key, encoded);
    });
    return _writeQueue;
  }

  String _encode(Map<String, dynamic> data) {
    final raw = jsonEncode(data);
    if (raw.length < 4096) return raw;
    final compressed = gzip.encode(utf8.encode(raw));
    return '$_gzipPrefix${base64Encode(compressed)}';
  }
}
