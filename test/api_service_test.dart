import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    expect(text, contains('欢迎使用 拾花借记运营方'));
    expect(text, contains('联系：联系邮箱待配置'));
    expect(text, isNot(contains('<p>')));
  });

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
