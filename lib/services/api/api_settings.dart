import '../../config/app_config.dart';

abstract final class ApiSettings {
  static const baseUrl = AppConfig.apiBaseUrl;
  static const backendAppBrand = String.fromEnvironment(
    'APP_BRAND',
    defaultValue: '拾花借记',
  );
  static const operatorName = String.fromEnvironment(
    'API_OPERATOR_NAME',
    defaultValue: '拾花借记运营方',
  );
  static const contactEmail = String.fromEnvironment(
    'API_CONTACT_EMAIL',
    defaultValue: '联系邮箱待配置',
  );
  static const privacyAgreementVersion = String.fromEnvironment(
    'LEGAL_VERSION',
    defaultValue: '1',
  );

  static bool get isConfigured => baseUrl.trim().isNotEmpty;
}
