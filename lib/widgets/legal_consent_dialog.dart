import 'package:flutter/material.dart';

import '../services/protocol_service.dart';
import '../theme.dart';
import 'common.dart';
import 'protocol_content_sheet.dart';

Future<bool> showLegalConsentDialog(
  BuildContext context, {
  required Future<String> Function(ProtocolKind kind) loadProtocol,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) =>
            _LegalConsentDialog(loadProtocol: loadProtocol),
      ) ??
      false;
}

class _LegalConsentDialog extends StatelessWidget {
  const _LegalConsentDialog({required this.loadProtocol});

  final Future<String> Function(ProtocolKind kind) loadProtocol;

  Future<void> _openProtocol(BuildContext context, ProtocolKind kind) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF16211C),
      builder: (sheetContext) =>
          ProtocolContentSheet(kind: kind, loadProtocol: loadProtocol),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      backgroundColor: context.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    '欢迎使用拾花借记',
                    style: AppTextStyles.serif(
                      fontSize: 21,
                      color: context.ink,
                      letterSpacing: .04,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              '在使用前，请阅读并同意以下条款。我们会按照隐私政策保护你的往来记录、联系人和图片数据。',
              style: AppTextStyles.sans(
                fontSize: 12,
                color: context.ink2,
                height: 1.8,
              ),
            ),
            const SizedBox(height: 13),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _ProtocolLink(
                  label: '《隐私政策》',
                  onTap: () => _openProtocol(context, ProtocolKind.privacy),
                ),
                Text(
                  '与',
                  style: AppTextStyles.sans(fontSize: 12, color: context.ink3),
                ),
                _ProtocolLink(
                  label: '《平台注册协议》',
                  onTap: () =>
                      _openProtocol(context, ProtocolKind.registration),
                ),
              ],
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              key: const ValueKey('accept-legal-consent'),
              label: '同意并继续',
              onTap: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 9),
            Center(
              child: Text(
                '如不同意，请关闭 App',
                style: AppTextStyles.sans(fontSize: 9.5, color: context.ink4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProtocolLink extends StatelessWidget {
  const _ProtocolLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          label,
          style: AppTextStyles.sans(
            fontSize: 12,
            color: context.jade,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
