import 'dart:io';

import 'api_client.dart';

class ProfileApi {
  ProfileApi(this.client);

  final ApiClient client;

  Future<dynamic> getPreSignedUrls(List<String> fileNames) => client.get(
    '/mall_biz/ua/oss/get_batch_pre_sign_url',
    authenticated: true,
    params: {'fileNames': fileNames.join(',')},
  );

  Future<void> saveAttachment({
    required String fileName,
    required String filePath,
    required String fileType,
    required int fileSize,
    int type = 1,
  }) => client.post(
    '/mall_biz/attach_file/save_to_platform',
    authenticated: true,
    body: [
      {
        'type': type,
        'fileType': fileType,
        'fileName': fileName,
        'filePath': filePath,
        'fileSize': fileSize,
      },
    ],
  );

  Future<void> deleteAttachments(List<String> filePaths) => client.post(
    '/mall_biz/attach_file/delete',
    authenticated: true,
    body: {'filePaths': filePaths},
  );

  Future<void> updateUserInfo({
    required String nickName,
    required String avatarUrl,
  }) => client.put(
    '/mall_user/user/set_user_info',
    authenticated: true,
    body: {'nickName': nickName, 'pic': avatarUrl},
  );
}

class CloudFileUploader {
  CloudFileUploader(this.client, this.profile);

  final ApiClient client;
  final ProfileApi profile;

  Future<String> uploadPath(String path) async {
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('找不到要上传的图片文件');
    }
    final fileName = path.split(Platform.pathSeparator).last;
    final extension = fileName.split('.').last.toLowerCase();
    if (!const {
      'jpg',
      'jpeg',
      'png',
      'webp',
      'heic',
      'heif',
    }.contains(extension)) {
      throw const ApiException('仅支持 JPG、PNG、WebP 或 HEIC 图片');
    }
    final raw = await profile.getPreSignedUrls([fileName]);
    final signed = _firstSigned(raw);
    final preSignUrl =
        '${signed['preSignUrl'] ?? signed['preSignedUrl'] ?? ''}';
    if (preSignUrl.isEmpty) {
      throw const ApiException('获取图片上传地址失败');
    }
    final uploadUri = Uri.parse(preSignUrl);
    final objectName = '${signed['fileName'] ?? fileName}';
    final directory = '${signed['dir'] ?? ''}';
    final remotePath =
        '/${directory.replaceAll(RegExp(r'^/+|/+$'), '')}/$objectName'
            .replaceAll(RegExp(r'/+'), '/');
    final bytes = await file.readAsBytes();
    await client.putBytes(
      uploadUri,
      bytes,
      contentType: switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        'heic' || 'heif' => 'image/heic',
        _ => 'image/jpeg',
      },
    );
    await profile.saveAttachment(
      fileName: objectName,
      filePath: remotePath,
      fileType: extension,
      fileSize: bytes.length,
    );
    final origin = Uri(
      scheme: uploadUri.scheme,
      host: uploadUri.host,
      port: uploadUri.hasPort ? uploadUri.port : null,
    );
    return origin.resolve(remotePath).toString();
  }

  Map<String, dynamic> _firstSigned(dynamic raw) {
    dynamic value = raw;
    for (var depth = 0; depth < 4; depth++) {
      if (value is List) {
        value = value.isEmpty ? null : value.first;
        continue;
      }
      if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        if (map['preSignUrl'] != null || map['preSignedUrl'] != null) {
          return map;
        }
        value = map['data'] ?? map['list'];
        continue;
      }
      break;
    }
    return <String, dynamic>{};
  }
}
