import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shjj/services/app_session.dart';
import 'package:shjj/services/api/api_settings.dart';
import 'package:shjj/services/api/api_client.dart';
import 'package:shjj/services/api/auth_api.dart';
import 'package:shjj/services/api/config_api.dart';
import 'package:shjj/services/protocol_service.dart';

class _FakeConfigApi extends ConfigApi {
  _FakeConfigApi() : super(ApiClient());

  final requestedKeys = <String>[];

  @override
  Future<dynamic> getPublicConfig(String key) async {
    requestedKeys.add(key);
    if (key == ProtocolKind.registration.configKey) {
      return {'paramValue': '<p>本协议由你与\${email}共同订立</p><p>运营主体：\${name}</p>'};
    }
    return {'paramValue': '<p>欢迎使用 \${name}</p><p>联系：\${email}</p>'};
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('protocol keys and HTML text are resolved', () async {
    final config = _FakeConfigApi();
    final protocols = ProtocolService(config);

    expect(ProtocolKind.privacy.configKey, 'SHJJ_PRIVACY_PROTOC');
    expect(ProtocolKind.registration.configKey, 'SHJJ_REGISTER_PROTOC');

    final text = await protocols.load(ProtocolKind.privacy);
    expect(config.requestedKeys.single, 'SHJJ_PRIVACY_PROTOC');
    expect(text, contains('欢迎使用 ${ApiSettings.operatorName}'));
    expect(text, contains('联系：${ApiSettings.contactEmail}'));
    expect(text, isNot(contains('<p>')));
  });

  test(
    'remote user profile parses borrowFlag from numeric and string values',
    () {
      expect(RemoteUserProfile.fromJson({'borrowFlag': 1}).borrowFlag, 1);
      expect(RemoteUserProfile.fromJson({'borrow_flag': '1'}).borrowFlag, 1);
      expect(RemoteUserProfile.fromJson({'borrowFlag': 0}).borrowFlag, 0);
      expect(RemoteUserProfile.fromJson({'nickName': '用户'}).borrowFlag, isNull);
    },
  );

  test('legal operator and email follow the target platform', () {
    expect(ApiSettings.operatorNameFor(TargetPlatform.iOS), 'Cindy Siemers');
    expect(
      ApiSettings.contactEmailFor(TargetPlatform.iOS),
      'diohlog@hotmail.com',
    );
    expect(ApiSettings.operatorNameFor(TargetPlatform.android), '广州市唯若科技有限公司');
    expect(
      ApiSettings.contactEmailFor(TargetPlatform.android),
      'gouque9666679@163.com',
    );
  });

  test(
    'registration agreement names the operator as the contracting party',
    () async {
      final protocols = ProtocolService(_FakeConfigApi());

      final text = await protocols.load(ProtocolKind.registration);
      expect(text, contains('本协议由你与${ApiSettings.operatorName}共同订立'));
      expect(text, isNot(contains('本协议由你与${ApiSettings.contactEmail}共同订立')));
    },
  );

  test('api client unwraps successful response data', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'code': '00000',
          'data': {'ok': true},
        }),
      );
      await request.response.close();
    });

    final client = ApiClient(
      baseUrl: 'http://${server.address.host}:${server.port}',
    );
    final result = await client.get('/health');
    expect(result, {'ok': true});
  });

  test('auth api sends platform fields and reads the token', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    Map<String, dynamic>? loginBody;
    server.listen((request) async {
      loginBody = Map<String, dynamic>.from(
        jsonDecode(await utf8.decoder.bind(request).join()) as Map,
      );
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'code': '00000',
          'data': {'token': 'api-token'},
        }),
      );
      await request.response.close();
    });

    final client = ApiClient(
      baseUrl: 'http://${server.address.host}:${server.port}',
    );
    final token = await AuthApi(client)
        .loginWithPassword('13800138000', 'secret');

    expect(token, 'api-token');
    expect(loginBody?['mobile'], '13800138000');
    expect(loginBody?['appBrand'], '拾花借记');
    expect(loginBody?['loginStatus'], 2);
    expect(loginBody?['passWord'], isNot('secret'));
    expect(loginBody?['passWord'], isNotEmpty);
  });
}
