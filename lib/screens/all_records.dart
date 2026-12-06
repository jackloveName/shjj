import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';

DateTime _recordOccurredAt(BorrowRecord record) {
  if (record.occurredAt != null) return record.occurredAt!;
  final days = RegExp(r'(\d+)\s*天').firstMatch(record.meta)?.group(1);
  return DateTime.now().subtract(
    Duration(days: days == null ? 30 : int.parse(days)),
  );
}

String _monthLabel(BorrowRecord record) {
  final date = _recordOccurredAt(record);
  return '${date.year} 年 ${date.month.toString().padLeft(2, '0')} 月';
}

class AllRecordsPage extends StatelessWidget {
  const AllRecordsPage({
    super.key,
    required this.records,
    required this.filter,
    required this.onBack,
    required this.onFilterChanged,
    required this.onOpenRecord,
  });

  final List<BorrowRecord> records;
  final HomeFilter filter;
  final VoidCallback onBack;
  final ValueChanged<HomeFilter> onFilterChanged;
  final ValueChanged<BorrowRecord> onOpenRecord;

  @override
  Widget build(BuildContext context) {
    final filtered = records.where((record) {
      return switch (filter) {
        HomeFilter.all => true,
        HomeFilter.out => record.direction == RecordDirection.out,
        HomeFilter.borrowed => record.direction == RecordDirection.borrowed,
        HomeFilter.heart =>
          record.settlementMode == SettlementMode.favorOnly ||
              record.direction == RecordDirection.heart,
      };
    }).toList();
    final groups = <String, List<BorrowRecord>>{};
    for (final record in filtered) {
      groups.putIfAbsent(_monthLabel(record), () => []).add(record);
    }

    return LedgerScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: SizedBox(
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppIconButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        framed: false,
                        onTap: onBack,
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '往来簿',
                            style: AppTextStyles.serif(
                              fontSize: 8.5,
                              color: context.jade,
                              letterSpacing: .18,
                            ),
                          ),
                          Text(
                            '全部记录',
                            style: AppTextStyles.serif(
                              fontSize: 20,
                              color: context.ink,
                              letterSpacing: .06,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 0, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: HomeFilter.values
                      .map(
                        (item) => SelectionChip(
                          label: item.label,
                          selected: filter == item,
                          onTap: () => onFilterChanged(item),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        '这里还没有记录',
                        style: AppTextStyles.sans(
                          fontSize: 12,
                          color: context.ink4,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                      children: [
                        for (final entry in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 9, bottom: 3),
                            child: Row(
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: context.cinnabar.withValues(
                                      alpha: .72,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  entry.key,
                                  style: AppTextStyles.serif(
                                    fontSize: 12,
                                    color: context.ink2,
                                    letterSpacing: .08,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '一页往来',
                                  style: AppTextStyles.sans(
                                    fontSize: 9,
                                    color: context.ink4,
                                    letterSpacing: .05,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final record in entry.value)
                            RecordRow(
                              record: record,
                              onTap: () => onOpenRecord(record),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
