import 'dart:convert';
import 'dart:io';

import 'package:encrypt/encrypt.dart' as encrypt;

import 'api_client.dart';
import 'api_settings.dart';

class AuthApi {
  AuthApi(this.client);

  final ApiClient client;

  Future<void> requestLoginCode(String mobile) => client.put(
    '/mall_biz/ua/sms/verification_code/login_whocode',
    body: {'mobile': mobile},
    timeout: const Duration(seconds: 20),
  );

  Future<String> loginWithCode(String mobile, String code) async {
    final value = await client.post(
      '/mall_auth/ua/login_with_code',
      body: {..._platformFields(1), 'mobile': mobile, 'validCode': code},
      timeout: const Duration(seconds: 20),
    );
    return _readToken(value);
  }

  Future<String> loginWithPassword(String mobile, String password) async {
    final value = await client.post(
      '/mall_auth/ua/login',
      body: {
        ..._platformFields(2),
        'userName': mobile,
        'mobile': mobile,
        'passWord': _encryptPassword(password),
      },
      timeout: const Duration(seconds: 20),
    );
    return _readToken(value);
  }

  Future<dynamic> userDetail() =>
      client.get('/mall_user/user/ma/user_detail_info', authenticated: true);

  Future<void> logout() =>
      client.post('/mall_auth/ma/login_out', authenticated: true);

  Future<void> destroyUser({bool forceDestroy = false}) => client.get(
    '/mall_user/user/destroy_user',
    authenticated: true,
    params: {'forceDestroy': forceDestroy},
  );

  Map<String, Object?> _platformFields(int status) => {
    'sysType': 0,
    'socialType': Platform.isIOS ? 6 : 5,
    'tempUid': '',
    'userName': '',
    'appBrand': ApiSettings.backendAppBrand,
    'osName': Platform.operatingSystem,
    'loginStatus': status,
  };

  String _encryptPassword(String password) {
    final plain = '${DateTime.now().millisecondsSinceEpoch}$password';
    final key = encrypt.Key.fromUtf8('-mall--password-');
    final encrypted = encrypt.Encrypter(
      encrypt.AES(key, mode: encrypt.AESMode.ecb, padding: 'PKCS7'),
    ).encrypt(plain);
    return base64Encode(encrypted.bytes);
  }

  String _readToken(dynamic value) {
    dynamic current = value;
    for (var depth = 0; depth < 4; depth++) {
      if (current is String) {
        try {
          current = jsonDecode(current);
        } on FormatException {
          if (current.trim().isNotEmpty) return current.trim();
          break;
        }
      }
      if (current is Map) {
        for (final key in const ['token', 'accessToken', 'authorization']) {
          final token = current[key];
          if (token is String && token.isNotEmpty) return token;
        }
        current = current['data'] ?? current['result'];
      } else {
        break;
      }
    }
    throw const ApiException('登录成功响应中缺少 Token，请核对接口格式');
  }
}
