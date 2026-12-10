import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_settings.dart';
import 'api/config_api.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.downloadUrl,
    required this.notes,
    required this.force,
    this.androidWay = AppUpdateWay.browser,
    required this.platform,
  });

  final String currentVersion;
  final String latestVersion;
  final String downloadUrl;
  final String notes;
  final bool force;
  final AppUpdateWay androidWay;
  final AppUpdatePlatform platform;
}

enum AppUpdateWay { browser, inApp }

enum AppUpdatePlatform { ios, android }

class AppUpdateCheckException implements Exception {
  const AppUpdateCheckException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AppUpdateService {
  AppUpdateService(
    this.configApi, {
    this.platformOverride,
    this.currentVersionOverride,
  });

  static const _skipKey = 'shjj.update.skip';
  final ConfigApi configApi;
  final TargetPlatform? platformOverride;
  final String? currentVersionOverride;

  Future<AppUpdateInfo?> check({bool manual = false}) async {
    if (!ApiSettings.isConfigured) {
      if (manual) throw const AppUpdateCheckException('版本服务尚未配置');
      return null;
    }
    try {
      final currentVersion =
          currentVersionOverride ?? (await PackageInfo.fromPlatform()).version;
      final raw = await configApi.getPublicConfig(ApiSettings.backendAppBrand);
      final config = _unwrap(raw);
      if (config == null) return null;
      final platform = platformOverride ?? defaultTargetPlatform;
      final ios = !kIsWeb && platform == TargetPlatform.iOS;
      final android = !kIsWeb && platform == TargetPlatform.android;
      if (!ios && !android) return null;
      final latest =
          _string(
            config,
            ios ? ['iosAppVersion'] : ['androidVersion', 'androidAppVersion'],
          ) ??
          _string(config, [
            'version',
            'versionName',
            'latestVersion',
            'newVersion',
            'appVersion',
          ]);
      if (latest == null || _compareVersions(latest, currentVersion) <= 0) {
        return null;
      }
      final updateType =
          _string(config, ios ? ['iosUpdateType'] : ['androidUpdateType']) ??
          '1';
      if (updateType == '0') return null;
      final url =
          _string(
            config,
            ios
                ? ['iosAppDownloadUrl']
                : ['androidAppDownloadUrl', 'androidUrl'],
          ) ??
          _string(config, [
            'h5DownloadUrl',
            'url',
            'downloadUrl',
            'storeUrl',
            'apkUrl',
          ]) ??
          '';
      final notes =
          _string(config, [
            if (ios) 'iosVersionDesc',
            'iosUpdateContent',
            if (android) 'androidVersionDesc',
            'androidUpdateContent',
            'notes',
            'note',
            'content',
            'desc',
            'description',
            'updateLog',
            'versionDesc',
          ]) ??
          '';
      final force = updateType == '2';
      if (!force && !manual && await _wasSkipped(latest)) return null;
      final androidWay = _androidUpdateWay(config);
      return AppUpdateInfo(
        currentVersion: currentVersion,
        latestVersion: latest,
        downloadUrl: url,
        notes: notes,
        force: force,
        androidWay: androidWay,
        platform: ios ? AppUpdatePlatform.ios : AppUpdatePlatform.android,
      );
    } on Object {
      if (manual) {
        throw const AppUpdateCheckException('暂时无法连接版本服务，请稍后重试');
      }
      return null;
    }
  }

  AppUpdateWay _androidUpdateWay(Map<String, dynamic> config) {
    final value =
        config['androidUpdateWay'] ??
        config['androidUpdateMethod'] ??
        config['androidUpdateMode'] ??
        config['androidDownloadMode'] ??
        config['androidInstallMode'] ??
        config['updateWay'];
    final text = '${value ?? ''}'.trim().toLowerCase();
    final inApp =
        text == '2' ||
        text == 'app' ||
        text == 'apk' ||
        text.contains('inapp') ||
        text.contains('in_app') ||
        text.contains('internal') ||
        text.contains('download') ||
        text.contains('install');
    return inApp ? AppUpdateWay.inApp : AppUpdateWay.browser;
  }

  Future<void> skipForToday(String version) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _skipKey,
      jsonEncode({'version': version, 'at': DateTime.now().toIso8601String()}),
    );
  }

  Future<bool> _wasSkipped(String version) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_skipKey);
      if (raw == null) return false;
      final value = jsonDecode(raw);
      if (value is! Map || value['version'] != version) return false;
      final timestamp = DateTime.tryParse(value['at']?.toString() ?? '');
      return timestamp != null &&
          DateTime.now().difference(timestamp) < const Duration(hours: 24);
    } on Object {
      return false;
    }
  }

  Map<String, dynamic>? _unwrap(dynamic value) {
    var current = value;
    for (var depth = 0; depth < 6; depth++) {
      if (current is String) {
        try {
          current = jsonDecode(current);
          continue;
        } on Object {
          return null;
        }
      }
      if (current is Map) {
        final map = Map<String, dynamic>.from(current);
        if (map.keys.any(
          const {
            'iosAppVersion',
            'androidVersion',
            'androidAppVersion',
            'version',
            'versionName',
            'latestVersion',
            'newVersion',
            'appVersion',
          }.contains,
        )) {
          return map;
        }
        final nested =
            map['paramValue'] ??
            map['value'] ??
            map['data'] ??
            map['config'] ??
            map['content'];
        if (nested == null) return map;
        current = nested;
      } else {
        return null;
      }
    }
    return current is Map ? Map<String, dynamic>.from(current) : null;
  }

  String? _string(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is num) return value.toString();
    }
    return null;
  }

  int _compareVersions(String left, String right) {
    List<int> parts(String value) => value
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split(RegExp(r'[.+-]'))
        .map((item) => int.tryParse(item) ?? 0)
        .toList();

    final a = parts(left);
    final b = parts(right);
    final length = a.length > b.length ? a.length : b.length;
    for (var index = 0; index < length; index++) {
      final x = index < a.length ? a[index] : 0;
      final y = index < b.length ? b[index] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }
}
