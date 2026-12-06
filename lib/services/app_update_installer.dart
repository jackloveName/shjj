import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef DownloadProgress = void Function(int received, int? total);

class AppUpdateInstaller {
  AppUpdateInstaller({HttpClient? httpClient, MethodChannel? channel})
    : _httpClient = httpClient ?? HttpClient(),
      _channel =
          channel ??
          const MethodChannel('com.example.shjj/app_update_installer');

  final HttpClient _httpClient;
  final MethodChannel _channel;

  Future<String> downloadApk(
    String url, {
    required DownloadProgress onProgress,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      throw StateError('更新下载地址无效');
    }
    final cache = await getTemporaryDirectory();
    final directory = Directory(p.join(cache.path, 'update'));
    await directory.create(recursive: true);
    final target = File(p.join(directory.path, 'shjj-update.apk'));
    if (await target.exists()) await target.delete();

    final request = await _httpClient.getUrl(uri);
    request.headers.set(HttpHeaders.acceptHeader, '*/*');
    final response = await request.close();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('下载更新失败（HTTP ${response.statusCode}）');
    }
    final total = response.contentLength > 0 ? response.contentLength : null;
    var received = 0;
    final sink = target.openWrite();
    try {
      await for (final chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (received == 0) throw const HttpException('更新安装包为空');
    return target.path;
  }

  Future<void> installAndroid(String filePath) async {
    final installed = await _channel.invokeMethod<bool>('installApk', {
      'path': filePath,
    });
    if (installed != true) throw StateError('无法打开 Android 安装程序');
  }

  Future<void> clearDownload() async {
    final cache = await getTemporaryDirectory();
    final file = File(p.join(cache.path, 'update', 'shjj-update.apk'));
    if (await file.exists()) await file.delete();
  }
}
