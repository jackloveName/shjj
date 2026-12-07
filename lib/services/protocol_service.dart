import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_settings.dart';
import 'api/config_api.dart';

enum ProtocolKind { privacy, registration }

extension ProtocolKindKey on ProtocolKind {
  String get configKey => switch (this) {
    ProtocolKind.privacy => 'SHJJ_PRIVACY_PROTOC',
    ProtocolKind.registration => 'SHJJ_REGISTER_PROTOC',
  };

  String get title => switch (this) {
    ProtocolKind.privacy => '隐私政策',
    ProtocolKind.registration => '平台注册协议',
  };
}

class ProtocolService {
  ProtocolService(this.configApi);

  static const _agreedVersionKey = 'shjj.privacy.agreedVersion';
  final ConfigApi configApi;
  final Map<ProtocolKind, ({DateTime time, String text})> _cache = {};

  Future<String> load(ProtocolKind kind, {bool refresh = false}) async {
    final cached = _cache[kind];
    if (!refresh &&
        cached != null &&
        DateTime.now().difference(cached.time) < const Duration(minutes: 5)) {
      return cached.text;
    }
    final value = await configApi.getPublicConfig(kind.configKey);
    final text = _toText(value).trim();
    if (text.isEmpty) {
      throw StateError('服务端尚未配置${kind.title}正文');
    }
    final resolved = text
        .replaceAll(r'本协议由你与${email}共同订立', r'本协议由你与${name}共同订立')
        .replaceAll(r'${name}', ApiSettings.operatorName)
        .replaceAll(r'${email}', ApiSettings.contactEmail);
    _cache[kind] = (time: DateTime.now(), text: resolved);
    return resolved;
  }

  Future<bool> hasAcceptedCurrentVersion() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_agreedVersionKey) ==
        ApiSettings.privacyAgreementVersion;
  }

  Future<void> acceptCurrentVersion() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _agreedVersionKey,
      ApiSettings.privacyAgreementVersion,
    );
  }

  String _toText(dynamic value, [int depth = 0]) {
    if (depth > 3 || value == null) return '';
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          return _toText(jsonDecode(trimmed), depth + 1);
        } on FormatException {
          // Non-JSON values are already protocol text.
        }
      }
      return _htmlToText(value);
    }
    if (value is List) {
      return value
          .map((item) => _toText(item, depth + 1))
          .where((item) => item.isNotEmpty)
          .join('\n');
    }
    if (value is Map) {
      for (final key in const [
        'paramValue',
        'value',
        'content',
        'data',
        'config',
      ]) {
        if (value.containsKey(key)) return _toText(value[key], depth + 1);
      }
    }
    return '';
  }

  String _htmlToText(String html) => html
      .replaceAll(
        RegExp(r'<(script|style)[^>]*>[\s\S]*?</\1>', caseSensitive: false),
        '',
      )
      .replaceAll(
        RegExp(
          r'<br\s*/?>|</p\s*>|</div\s*>|</h[1-6]\s*>',
          caseSensitive: false,
        ),
        '\n',
      )
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
}
