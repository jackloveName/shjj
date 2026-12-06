import 'api_client.dart';

class ConfigApi {
  ConfigApi(this.client);

  final ApiClient client;

  Future<dynamic> getPublicConfig(String key) => client.get(
    '/mall_admin/ua/app/sys_config/get/value/config/${Uri.encodeComponent(key)}',
    timeout: const Duration(seconds: 20),
  );

  Future<dynamic> getUserConfig(String key) => client.get(
    '/mall_admin/ua/app/sys_config/get/other/value/config/${Uri.encodeComponent(key)}',
    authenticated: true,
    timeout: const Duration(seconds: 20),
  );

  Future<dynamic> saveUserConfig(String key, String value) => client.post(
    '/mall_admin/p/sys_config/ua/other/save',
    authenticated: true,
    timeout: const Duration(seconds: 20),
    body: {'paramKey': key, 'paramValue': value, 'remark': '拾花借记借还与人情账本'},
  );
}
