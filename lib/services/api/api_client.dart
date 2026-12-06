import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  ApiClient({HttpClient? httpClient, String? baseUrl})
    : _http = httpClient ?? HttpClient(),
      baseUrl = baseUrl ?? ApiSettings.baseUrl;

  final HttpClient _http;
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
      final request = await _http.openUrl(method, uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (body != null) {
        request.headers.contentType = ContentType(
          'application',
          'json',
          charset: 'utf-8',
        );
      }
      if (authenticated && token != null && token!.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, token!);
      }
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close().timeout(timeout);
      final text = await utf8.decodeStream(response).timeout(timeout);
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
    } on SocketException {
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
      final request = await _http.putUrl(url);
      request.headers.contentType = ContentType.parse(contentType);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close().timeout(
        const Duration(seconds: 60),
      );
      await response.drain<void>();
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
    } on SocketException {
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
