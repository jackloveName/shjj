import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginResult {
  const LoginResult({
    required this.token,
    required this.phone,
    required this.user,
  });

  final String token;
  final String phone;
  final RemoteUserProfile user;
}

class RemoteUserProfile {
  const RemoteUserProfile({
    required this.displayName,
    required this.avatarUrl,
    required this.raw,
  });

  final String displayName;
  final String? avatarUrl;
  final Map<String, dynamic> raw;

  int? get borrowFlag {
    for (final key in const ['borrowFlag', 'borrow_flag']) {
      final value = raw[key];
      if (value is num) return value.toInt();
      final parsed = int.tryParse(value?.toString().trim() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  factory RemoteUserProfile.fromJson(dynamic value) {
    final raw = _findMap(value) ?? <String, dynamic>{};
    final nickName = _field(raw, const [
      'nickName',
      'nickname',
      'userName',
      'realName',
      'name',
    ]);
    final avatar = _field(raw, const [
      'avatarUrl',
      'avatar',
      'headImg',
      'headImage',
      'userAvatar',
      'pic',
    ]);
    return RemoteUserProfile(
      displayName: nickName ?? '已登录用户',
      avatarUrl:
          avatar != null &&
              (avatar.startsWith('https://') || avatar.startsWith('http://'))
          ? avatar
          : null,
      raw: raw,
    );
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'avatarUrl': avatarUrl,
    'raw': raw,
  };

  factory RemoteUserProfile.fromStoredJson(Map<String, dynamic> json) {
    final raw = json['raw'];
    return RemoteUserProfile(
      displayName: json['displayName']?.toString() ?? '已登录用户',
      avatarUrl: json['avatarUrl']?.toString(),
      raw: raw is Map ? Map<String, dynamic>.from(raw) : const {},
    );
  }

  static Map<String, dynamic>? _findMap(dynamic value, [int depth = 0]) {
    if (depth > 4) return null;
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      if (map.keys.any(
        (key) => const {
          'nickName',
          'nickname',
          'userName',
          'avatarUrl',
          'pic',
          'borrowFlag',
          'borrow_flag',
        }.contains(key),
      )) {
        return map;
      }
      for (final key in const ['data', 'result', 'user', 'userInfo']) {
        final nested = _findMap(map[key], depth + 1);
        if (nested != null) return nested;
      }
    }
    return null;
  }

  static String? _field(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key]?.toString().trim();
      if (value != null && value.isNotEmpty && value != 'null') return value;
    }
    return null;
  }
}

class AppSession {
  AppSession({FlutterSecureStorage? secureStorage})
    : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _tokenKey = 'shjj.auth.token';
  static const _phoneKey = 'shjj.auth.phone';
  static const _userKey = 'shjj.auth.user';
  static final bool _secureStorageEnabled = !Platform.environment.containsKey(
    'FLUTTER_TEST',
  );
  final FlutterSecureStorage _secureStorage;

  String token = '';
  String phone = '';
  RemoteUserProfile? user;

  bool get loggedIn => token.isNotEmpty;
  bool get isGuest => !loggedIn;

  Future<void> restore() async {
    final preferences = await SharedPreferences.getInstance();
    token = await _readToken(preferences);
    phone = preferences.getString(_phoneKey) ?? '';
    final raw = preferences.getString(_userKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          user = RemoteUserProfile.fromStoredJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      } on Object {
        user = null;
      }
    }
  }

  Future<void> save({
    required String token,
    required String phone,
    required RemoteUserProfile user,
  }) async {
    this.token = token;
    this.phone = phone;
    this.user = user;
    final preferences = await SharedPreferences.getInstance();
    await _writeToken(preferences, token);
    await preferences.setString(_phoneKey, phone);
    await preferences.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> updateUser(RemoteUserProfile profile) async {
    user = profile;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_userKey, jsonEncode(profile.toJson()));
  }

  Future<void> clear() async {
    token = '';
    phone = '';
    user = null;
    final preferences = await SharedPreferences.getInstance();
    await _clearToken(preferences);
    await preferences.remove(_phoneKey);
    await preferences.remove(_userKey);
  }

  String get displayName {
    final value = user?.displayName.trim() ?? '';
    return value.isEmpty ? '已登录用户' : value;
  }

  String? get avatarUrl => user?.avatarUrl;

  Future<String> _readToken(SharedPreferences preferences) async {
    if (_secureStorageEnabled) {
      try {
        final secureToken = await _secureStorage.read(key: _tokenKey);
        if (secureToken != null) return secureToken;
      } on Object {
        // Fall back to SharedPreferences in unsupported environments.
      }
    }
    final legacyToken = preferences.getString(_tokenKey) ?? '';
    if (legacyToken.isEmpty) return '';
    if (_secureStorageEnabled) {
      try {
        await _secureStorage.write(key: _tokenKey, value: legacyToken);
        await preferences.remove(_tokenKey);
      } on Object {
        // Keep the legacy value if secure storage is unavailable.
      }
    }
    return legacyToken;
  }

  Future<void> _writeToken(SharedPreferences preferences, String value) async {
    if (_secureStorageEnabled) {
      try {
        await _secureStorage.write(key: _tokenKey, value: value);
        await preferences.remove(_tokenKey);
        return;
      } on Object {
        // Fall through to SharedPreferences.
      }
    }
    await preferences.setString(_tokenKey, value);
  }

  Future<void> _clearToken(SharedPreferences preferences) async {
    if (_secureStorageEnabled) {
      try {
        await _secureStorage.delete(key: _tokenKey);
      } on Object {
        // SharedPreferences cleanup below remains the fallback.
      }
    }
    await preferences.remove(_tokenKey);
  }
}
