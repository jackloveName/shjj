import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shjj/services/api/api_client.dart';
import 'package:shjj/services/api/config_api.dart';
import 'package:shjj/services/app_update.dart';

class _UpdateConfigApi extends ConfigApi {
  _UpdateConfigApi(this.value) : super(ApiClient());

  final dynamic value;

  @override
  Future<dynamic> getPublicConfig(String key) async => value;
}

class _FailingConfigApi extends ConfigApi {
  _FailingConfigApi() : super(ApiClient());

  @override
  Future<dynamic> getPublicConfig(String key) async {
    throw const ApiException('网络不可用', reachable: false);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('android in-app forced update parses progress mode fields', () async {
    final service = AppUpdateService(
      _UpdateConfigApi({
        'androidVersion': '1.10.0',
        'androidUpdateType': 2,
        'androidUpdateWay': 2,
        'androidUpdateContent': 'Android 单独更新文案',
        'androidAppDownloadUrl': 'https://example.com/shjj.apk',
        'iosVersionDesc': '不应使用这段 iOS 文案',
      }),
      platformOverride: TargetPlatform.android,
      currentVersionOverride: '1.9.9',
    );

    final info = await service.check(manual: true);
    expect(info, isNotNull);
    expect(info!.latestVersion, '1.10.0');
    expect(info.force, isTrue);
    expect(info.androidWay, AppUpdateWay.inApp);
    expect(info.platform, AppUpdatePlatform.android);
    expect(info.notes, 'Android 单独更新文案');
  });

  test('iOS uses its own text and App Store link', () async {
    final service = AppUpdateService(
      _UpdateConfigApi({
        'iosAppVersion': '1.2.0',
        'iosUpdateType': 1,
        'iosVersionDesc': 'iOS 单独更新文案',
        'iosAppDownloadUrl': 'https://apps.apple.com/app/id123',
        'androidUpdateContent': '不应使用 Android 文案',
      }),
      platformOverride: TargetPlatform.iOS,
      currentVersionOverride: '1.1.0',
    );

    final info = await service.check(manual: true);
    expect(info, isNotNull);
    expect(info!.notes, 'iOS 单独更新文案');
    expect(info.downloadUrl, contains('apps.apple.com'));
    expect(info.androidWay, AppUpdateWay.browser);
    expect(info.platform, AppUpdatePlatform.ios);
  });

  test('android browser mode remains available for ordinary updates', () async {
    final service = AppUpdateService(
      _UpdateConfigApi({
        'androidVersion': '1.10.0',
        'androidUpdateType': 1,
        'androidUpdateWay': 1,
        'androidAppDownloadUrl': 'https://example.com/download',
        'androidVersionDesc': '浏览器下载更新',
      }),
      platformOverride: TargetPlatform.android,
      currentVersionOverride: '1.9.9',
    );

    final info = await service.check(manual: true);
    expect(info, isNotNull);
    expect(info!.androidWay, AppUpdateWay.browser);
    expect(info.force, isFalse);
  });

  test(
    'generic content field does not replace the version config object',
    () async {
      final service = AppUpdateService(
        _UpdateConfigApi({
          'androidVersion': '1.10.0',
          'androidUpdateType': 1,
          'androidUpdateWay': 'browser',
          'androidAppDownloadUrl': 'https://example.com/download',
          'content': '通用更新说明',
        }),
        platformOverride: TargetPlatform.android,
        currentVersionOverride: '1.9.9',
      );

      final info = await service.check(manual: true);
      expect(info, isNotNull);
      expect(info!.notes, '通用更新说明');
      expect(info.androidWay, AppUpdateWay.browser);
    },
  );

  test('manual check ignores the 24-hour later reminder', () async {
    SharedPreferences.setMockInitialValues({
      'shjj.update.skip': jsonEncode({
        'version': '1.10.0',
        'at': DateTime.now().toIso8601String(),
      }),
    });
    final service = AppUpdateService(
      _UpdateConfigApi({
        'androidVersion': '1.10.0',
        'androidUpdateType': 1,
        'androidAppDownloadUrl': 'https://example.com/shjj.apk',
      }),
      platformOverride: TargetPlatform.android,
      currentVersionOverride: '1.9.9',
    );

    expect(await service.check(), isNull);
    expect(await service.check(manual: true), isNotNull);
  });

  test(
    'automatic check stays silent while manual check reports errors',
    () async {
      final service = AppUpdateService(
        _FailingConfigApi(),
        platformOverride: TargetPlatform.android,
        currentVersionOverride: '1.0.0',
      );

      expect(await service.check(), isNull);
      await expectLater(
        service.check(manual: true),
        throwsA(isA<AppUpdateCheckException>()),
      );
    },
  );
}
