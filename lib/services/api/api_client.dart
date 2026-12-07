import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_http_client.dart';
import 'api_settings.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.reachable = true});

  final String message;
  final int? statusCode;
  final bool reachable;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? createApiHttpClient(),
      baseUrl = baseUrl ?? ApiSettings.baseUrl;

  final http.Client _http;
  final String baseUrl;
  String? token;

  Future<dynamic> get(
    String path, {
    Map<String, Object?>? params,
    bool authenticated = false,
    Duration timeout = const Duration(seconds: 10),
  }) => _request(
    'GET',
    path,
    params: params,
    authenticated: authenticated,
    timeout: timeout,
  );

  Future<dynamic> post(
    String path, {
    Object? body,
    bool authenticated = false,
    Duration timeout = const Duration(seconds: 10),
  }) => _request(
    'POST',
    path,
    body: body,
    authenticated: authenticated,
    timeout: timeout,
  );

  Future<dynamic> put(
    String path, {
    Object? body,
    bool authenticated = false,
    Duration timeout = const Duration(seconds: 10),
  }) => _request(
    'PUT',
    path,
    body: body,
    authenticated: authenticated,
    timeout: timeout,
  );

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, Object?>? params,
    Object? body,
    bool authenticated = false,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (!ApiSettings.isConfigured) {
      throw const ApiException('尚未配置 API 地址', reachable: false);
    }
    try {
      final configured = baseUrl.trim();
      final base = Uri.parse(
        configured.endsWith('/') ? configured : '$configured/',
      );
      final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
      final uri = base
          .resolve(normalizedPath)
          .replace(
            queryParameters: params == null || params.isEmpty
                ? null
                : {
                    for (final entry in params.entries)
                      if (entry.value != null) entry.key: '${entry.value}',
                  },
          );
      final request = http.Request(method, uri)
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json; charset=utf-8';
        request.bodyBytes = utf8.encode(jsonEncode(body));
      }
      if (authenticated && token != null && token!.isNotEmpty) {
        request.headers['Authorization'] = token!;
      }
      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(timeout);
      final text = utf8.decode(response.bodyBytes);
      dynamic decoded;
      try {
        decoded = text.isEmpty ? <String, Object?>{} : jsonDecode(text);
      } on FormatException {
        throw ApiException(
          '服务器返回了无法识别的数据（HTTP ${response.statusCode}）',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode == 401) {
        token = null;
        throw const ApiException('登录状态已失效，请重新登录', statusCode: 401);
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          _message(decoded) ?? '请求失败（HTTP ${response.statusCode}）',
          statusCode: response.statusCode,
        );
      }
      if (decoded is Map<String, dynamic>) {
        final code = decoded['code']?.toString();
        if (code == '00000') return decoded['data'];
        if (code == '200' || code == null || code.isEmpty) return decoded;
        if (const {'401', '000401', 'A000401'}.contains(code) ||
            _message(decoded)?.toLowerCase() == 'unauthorized') {
          token = null;
          throw const ApiException('登录状态已失效，请重新登录', statusCode: 401);
        }
        throw ApiException(_message(decoded) ?? '请求未成功（$code）');
      }
      return decoded;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('连接超时，请检查网络后重试', reachable: false);
    } on http.ClientException {
      throw const ApiException('无法连接服务器，请检查网络或 API 地址', reachable: false);
    } on FormatException {
      throw const ApiException('API 地址格式不正确', reachable: false);
    }
  }

  Future<void> putBytes(
    Uri url,
    Uint8List bytes, {
    required String contentType,
  }) async {
    try {
      final request = http.Request('PUT', url)
        ..headers['Content-Type'] = contentType
        ..bodyBytes = bytes;
      final response = await _http
          .send(request)
          .timeout(const Duration(seconds: 60));
      await response.stream.drain<void>().timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          '上传失败（HTTP ${response.statusCode}）',
          statusCode: response.statusCode,
        );
      }
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('上传超时，请稍后重试', reachable: false);
    } on http.ClientException {
      throw const ApiException('上传失败，请检查网络', reachable: false);
    }
  }

  String? _message(dynamic value) {
    if (value is Map) {
      final message = value['msg'] ?? value['message'];
      if (message is String && message.trim().isNotEmpty) return message.trim();
    }
    return null;
  }
}
