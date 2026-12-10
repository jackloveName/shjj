import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_update.dart';
import '../services/app_update_installer.dart';
import '../theme.dart';
import 'common.dart';

enum AppUpdateDialogResult { dismissed, opened, installStarted }

Future<AppUpdateDialogResult> showAppUpdateDialog({
  required BuildContext context,
  required AppUpdateInfo info,
  required AppUpdateInstaller installer,
}) async {
  return await showDialog<AppUpdateDialogResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AppUpdateDialog(info: info, installer: installer),
      ) ??
      AppUpdateDialogResult.dismissed;
}

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({
    super.key,
    required this.info,
    required this.installer,
  });

  final AppUpdateInfo info;
  final AppUpdateInstaller installer;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  double? _progress;
  bool _downloading = false;
  String? _error;
  String _status = '';

  bool get _canClose => !widget.info.force || widget.info.downloadUrl.isEmpty;
  bool get _usesInAppDownload =>
      !_isIos && widget.info.androidWay == AppUpdateWay.inApp;
  bool get _isIos => widget.info.platform == AppUpdatePlatform.ios;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canClose,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .84,
          ),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(23),
            border: Border.all(color: context.line),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .24),
                blurRadius: 42,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [context.jadeSoft, context.card],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/branding/app_icon_runtime.png',
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.info.force
                                        ? _isIos
                                              ? 'iOS 版本必须更新'
                                              : 'Android 版本必须更新'
                                        : '发现新版本',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.serif(
                                      fontSize: 20,
                                      color: context.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '当前 ${widget.info.currentVersion}  →  '
                                  '${widget.info.latestVersion}',
                                  style: AppTextStyles.mono(
                                    fontSize: 10.5,
                                    color: context.ink3,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.info.force
                                      ? context.cinnabarSoft
                                      : context.jadeSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  widget.info.force ? '必须更新' : '新版本',
                                  style: AppTextStyles.sans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    color: widget.info.force
                                        ? context.cinnabar
                                        : context.jade,
                                  ),
                                ),
                              ),
                            ],
                            ),
                          ],
                        ),
                      ),
                      if (_canClose)
                        IconButton(
                          tooltip: '稍后更新',
                          onPressed: _downloading ? null : _dismiss,
                          icon: const Icon(Icons.close_rounded, size: 19),
                          color: context.ink3,
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '本次更新',
                        style: AppTextStyles.sans(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: context.ink3,
                          letterSpacing: .08,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxHeight: 150),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: context.card2,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: SingleChildScrollView(
                          child: Text(
                            widget.info.notes.trim().isEmpty
                                ? '优化使用体验并修复已知问题。'
                                : widget.info.notes.trim(),
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              color: context.ink2,
                              height: 1.7,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _isIos
                            ? '更新将跳转 App Store，请完成下载后重新打开 App。'
                            : _usesInAppDownload
                            ? '下载完成后将打开系统安装程序，安装结束后 App 会自动重启。'
                            : '将在浏览器中打开下载页面，下载完成后请按系统提示安装。',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.sans(
                          fontSize: 9.8,
                          color: context.ink3,
                          height: 1.55,
                        ),
                      ),
                      if (_downloading || _progress != null) ...[
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _progress,
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _progress == null
                              ? '正在下载更新…'
                              : '正在下载 ${(_progress! * 100).round()}%',
                          style: AppTextStyles.sans(
                            fontSize: 10,
                            color: context.ink3,
                          ),
                        ),
                      ],
                      if (_status.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          _status,
                          style: AppTextStyles.sans(
                            fontSize: 10.5,
                            color: context.ink3,
                          ),
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: AppTextStyles.sans(
                            fontSize: 10.5,
                            color: context.cinnabar,
                            height: 1.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          if (!widget.info.force)
                            Expanded(
                              child: PrimaryButton(
                                label: '稍后更新',
                                secondary: true,
                                height: 46,
                                onTap: _dismiss,
                              ),
                            ),
                          if (!widget.info.force) const SizedBox(width: 9),
                          Expanded(
                            flex: widget.info.force ? 1 : 2,
                            child: PrimaryButton(
                              label: widget.info.downloadUrl.isEmpty
                                  ? '更新地址未配置'
                                  : _usesInAppDownload
                                  ? '下载并安装'
                                  : _isIos
                                  ? '前往 App Store'
                                  : '前往下载',
                              height: 46,
                              onTap:
                                  widget.info.downloadUrl.isEmpty ||
                                      _downloading
                                  ? null
                                  : _startUpdate,
                            ),
                          ),
                        ],
                      ),
                      if (widget.info.force) ...[
                        const SizedBox(height: 10),
                        Text(
                          '此版本为必须更新，完成更新后才能继续使用。',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.sans(
                            fontSize: 9.5,
                            color: context.ink4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _startUpdate() async {
    if (_usesInAppDownload) {
      await _downloadAndInstall();
      return;
    }
    final uri = Uri.tryParse(widget.info.downloadUrl);
    var opened = false;
    if (uri != null) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } on Object {
        opened = false;
      }
    }
    if (!mounted) return;
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: widget.info.downloadUrl));
      if (!mounted) return;
      setState(() => _error = '无法打开下载页面，下载地址已复制。');
      return;
    }
    Navigator.of(context).pop(AppUpdateDialogResult.opened);
  }

  Future<void> _downloadAndInstall() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
      _status = '';
    });
    try {
      final path = await widget.installer.downloadApk(
        widget.info.downloadUrl,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total == null || total <= 0
                ? null
                : (received / total).clamp(0, 1);
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _progress = 1;
        _status = '下载完成，正在打开安装程序…';
      });
      await widget.installer.installAndroid(path);
      if (mounted) {
        Navigator.of(context).pop(AppUpdateDialogResult.installStarted);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '$error';
      });
    }
  }

  void _dismiss() {
    if (!_canClose || _downloading) return;
    Navigator.of(context).pop(AppUpdateDialogResult.dismissed);
  }
}
