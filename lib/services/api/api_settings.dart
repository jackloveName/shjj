import 'package:flutter/foundation.dart';

import '../../config/app_config.dart';

abstract final class ApiSettings {
  static const baseUrl = AppConfig.apiBaseUrl;
  static const backendAppBrand = String.fromEnvironment(
    'APP_BRAND',
    defaultValue: '拾花借记',
  );
  static const _operatorNameOverride = String.fromEnvironment(
    'API_OPERATOR_NAME',
  );
  static const _contactEmailOverride = String.fromEnvironment(
    'API_CONTACT_EMAIL',
  );
  static const privacyAgreementVersion = String.fromEnvironment(
    'LEGAL_VERSION',
    defaultValue: '1',
  );

  static String get operatorName => operatorNameFor(defaultTargetPlatform);

  static String get contactEmail => contactEmailFor(defaultTargetPlatform);

  static String operatorNameFor(TargetPlatform platform) {
    if (_operatorNameOverride.trim().isNotEmpty) {
      return _operatorNameOverride.trim();
    }
    return platform == TargetPlatform.iOS ? 'Cindy Siemers' : '广州市唯若科技有限公司';
  }

  static String contactEmailFor(TargetPlatform platform) {
    if (_contactEmailOverride.trim().isNotEmpty) {
      return _contactEmailOverride.trim();
    }
    return platform == TargetPlatform.iOS
        ? 'diohlog@hotmail.com'
        : 'gouque9666679@163.com';
  }

  static bool get isConfigured => baseUrl.trim().isNotEmpty;
}
