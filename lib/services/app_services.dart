import 'api/api_client.dart';
import 'api/auth_api.dart';
import 'api/config_api.dart';
import 'api/profile_api.dart';
import 'app_session.dart';
import 'app_update.dart';
import 'app_update_installer.dart';
import 'protocol_service.dart';

typedef RequestCodeOverride = Future<void> Function(String mobile);
typedef LoginOverride = Future<LoginResult> Function({
  required String phone,
  required String code,
  required String password,
  required bool codeMode,
});
typedef ProtocolOverride = Future<String> Function(ProtocolKind kind);
typedef UpdateCheckOverride = Future<AppUpdateInfo?> Function();

class AppServices {
  AppServices({
    ApiClient? apiClient,
    ConfigApi? configApi,
    this.requestCodeOverride,
    this.loginOverride,
    this.protocolOverride,
    this.updateCheckOverride,
    AppUpdateInstaller? updateInstaller,
  }) : api = apiClient ?? ApiClient() {
    auth = AuthApi(api);
    config = configApi ?? ConfigApi(api);
    profile = ProfileApi(api);
    files = CloudFileUploader(api, profile);
    protocols = ProtocolService(config);
    updates = AppUpdateService(config);
    updateInstallerService = updateInstaller ?? AppUpdateInstaller();
  }

  static final instance = AppServices();

  final ApiClient api;
  late final AuthApi auth;
  late final ConfigApi config;
  late final ProfileApi profile;
  late final CloudFileUploader files;
  late final ProtocolService protocols;
  late final AppUpdateService updates;
  late final AppUpdateInstaller updateInstallerService;
  final RequestCodeOverride? requestCodeOverride;
  final LoginOverride? loginOverride;
  final ProtocolOverride? protocolOverride;
  final UpdateCheckOverride? updateCheckOverride;

  Future<void> requestLoginCode(String mobile) =>
      requestCodeOverride?.call(mobile) ?? auth.requestLoginCode(mobile);

  Future<LoginResult> login({
    required String phone,
    required String code,
    required String password,
    required bool codeMode,
  }) async {
    final override = loginOverride;
    if (override != null) {
      return override(
        phone: phone,
        code: code,
        password: password,
        codeMode: codeMode,
      );
    }
    final token = codeMode
        ? await auth.loginWithCode(phone, code)
        : await auth.loginWithPassword(phone, password);
    api.token = token;
    try {
      final detail = await auth.userDetail();
      return LoginResult(
        token: token,
        phone: phone,
        user: RemoteUserProfile.fromJson(detail),
      );
    } on Object {
      api.token = null;
      rethrow;
    }
  }

  Future<String> loadProtocol(ProtocolKind kind, {bool refresh = false}) =>
      protocolOverride?.call(kind) ?? protocols.load(kind, refresh: refresh);

  Future<AppUpdateInfo?> checkForUpdate({bool manual = false}) =>
      updateCheckOverride?.call() ?? updates.check(manual: manual);
}
