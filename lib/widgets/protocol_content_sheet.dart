import 'package:flutter/material.dart';

import '../services/protocol_service.dart';
import '../theme.dart';
import 'common.dart';

class ProtocolContentSheet extends StatefulWidget {
  const ProtocolContentSheet({
    super.key,
    required this.kind,
    required this.loadProtocol,
  });

  final ProtocolKind kind;
  final Future<String> Function(ProtocolKind kind) loadProtocol;

  @override
  State<ProtocolContentSheet> createState() => _ProtocolContentSheetState();
}

class _ProtocolContentSheetState extends State<ProtocolContentSheet> {
  late Future<String> _future = widget.loadProtocol(widget.kind);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .72,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          decoration: const BoxDecoration(
            color: Color(0xFF16211C),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF45564D),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.kind.title,
                      style: AppTextStyles.serif(
                        fontSize: 21,
                        color: const Color(0xFFF1EEE3),
                      ),
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close_rounded,
                    framed: false,
                    onTap: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: FutureBuilder<String>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const SizedBox(
                        height: 110,
                        child: Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      );
                    }
                    final text = snapshot.data;
                    if (text == null || text.isEmpty) {
                      return Center(
                        heightFactor: 1,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.article_outlined,
                              size: 32,
                              color: Color(0xFF88918B),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '暂无数据',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.sans(
                                fontSize: 12,
                                color: const Color(0xFFB7BDB6),
                                height: 1.7,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () => setState(
                                () =>
                                    _future = widget.loadProtocol(widget.kind),
                              ),
                              child: const Text('重试'),
                            ),
                          ],
                        ),
                      );
                    }
                    return SingleChildScrollView(
                      child: SelectableText(
                        text,
                        style: AppTextStyles.sans(
                          fontSize: 13,
                          color: const Color(0xFFB8C3BC),
                          height: 1.9,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
