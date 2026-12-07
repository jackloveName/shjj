import 'dart:io';

import 'package:cupertino_http/cupertino_http.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client createApiHttpClient() {
  if (Platform.isIOS) {
    final configuration = URLSessionConfiguration.defaultSessionConfiguration()
      ..timeoutIntervalForRequest = const Duration(seconds: 30);
    return CupertinoClient.fromSessionConfiguration(configuration);
  }
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..idleTimeout = const Duration(seconds: 15);
  return IOClient(client);
}
