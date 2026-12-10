import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shjj/services/app_update.dart';
import 'package:shjj/services/app_update_installer.dart';
import 'package:shjj/theme.dart';
import 'package:shjj/widgets/app_update_dialog.dart';

class _PendingInstaller extends AppUpdateInstaller {
  final downloadFinished = Completer<void>();

  @override
  Future<String> downloadApk(
    String url, {
    required DownloadProgress onProgress,
  }) async {
    onProgress(48, 100);
    await downloadFinished.future;
    return '/tmp/shjj-update.apk';
  }

  @override
  Future<void> installAndroid(String filePath) async {}
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets(
    'forced iOS update keeps required label and uses App Store copy',
    (tester) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _host(
          AppUpdateDialog(
            info: const AppUpdateInfo(
              currentVersion: '1.0.0',
              latestVersion: '2.0.0',
              downloadUrl: 'https://apps.apple.com/app/id123',
              notes: 'iOS 单独更新文案',
              force: true,
              platform: AppUpdatePlatform.ios,
            ),
            installer: AppUpdateInstaller(),
          ),
        ),
      );

      expect(find.text('必须更新'), findsOneWidget);
      expect(find.text('iOS 版本必须更新'), findsOneWidget);
      expect(find.text('前往 App Store'), findsOneWidget);
      expect(find.textContaining('重新打开 App'), findsOneWidget);
      expect(find.text('稍后更新'), findsNothing);
    },
  );

  testWidgets('Android update opens the download page', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _host(
        AppUpdateDialog(
          info: const AppUpdateInfo(
            currentVersion: '1.0.0',
            latestVersion: '2.0.0',
            downloadUrl: 'https://example.com/shjj.apk',
            notes: 'Android 单独更新文案',
            force: false,
            platform: AppUpdatePlatform.android,
          ),
          installer: AppUpdateInstaller(),
        ),
      ),
    );

    expect(find.text('前往下载'), findsOneWidget);
    expect(find.textContaining('浏览器中打开下载页面'), findsOneWidget);
    expect(find.textContaining('自动重启'), findsNothing);
  });

  testWidgets('Android in-app update shows byte download progress', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final installer = _PendingInstaller();

    await tester.pumpWidget(
      _host(
        AppUpdateDialog(
          info: const AppUpdateInfo(
            currentVersion: '1.0.0',
            latestVersion: '2.0.0',
            downloadUrl: 'https://example.com/shjj.apk',
            notes: 'Android 单独更新文案',
            force: false,
            androidWay: AppUpdateWay.inApp,
            platform: AppUpdatePlatform.android,
          ),
          installer: installer,
        ),
      ),
    );

    expect(find.text('下载并安装'), findsOneWidget);
    expect(find.textContaining('安装结束后 App 会自动重启'), findsOneWidget);

    await tester.tap(find.text('下载并安装'));
    await tester.pump();
    expect(find.text('正在下载 48%'), findsOneWidget);

    installer.downloadFinished.complete();
    await tester.pump();
    await tester.pump();
  });

  testWidgets('long notes fit on a small screen without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _host(
        AppUpdateDialog(
          info: const AppUpdateInfo(
            currentVersion: '1.0.1',
            latestVersion: '9.9.9',
            downloadUrl: 'https://example.com/shjj.apk',
            notes:
                '这是一段很长的更新说明，用来验证小屏设备、长文案和必更提示同时出现时，弹窗不会溢出。'
                '这是一段很长的更新说明，用来验证小屏设备、长文案和必更提示同时出现时，弹窗不会溢出。'
                '这是一段很长的更新说明，用来验证小屏设备、长文案和必更提示同时出现时，弹窗不会溢出。',
            force: true,
            androidWay: AppUpdateWay.browser,
            platform: AppUpdatePlatform.android,
          ),
          installer: AppUpdateInstaller(),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('必须更新'), findsOneWidget);
  });
}
