import 'dart:async';

import 'package:flutter/material.dart';

import '../data/ledger_logic.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/ledger_photo_gallery.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.records,
    required this.contacts,
    required this.onQuickAdd,
    required this.onQuickAction,
    required this.filter,
    required this.onFilterChanged,
    required this.onOpenAllRecords,
    required this.onOpenRecord,
    required this.onOpenReminder,
  });

  final List<BorrowRecord> records;
  final List<ContactRecord> contacts;
  final VoidCallback onQuickAdd;
  final ValueChanged<QuickQuadrant> onQuickAction;
  final HomeFilter filter;
  final ValueChanged<HomeFilter> onFilterChanged;
  final VoidCallback onOpenAllRecords;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final ValueChanged<BorrowRecord> onOpenReminder;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _recentSectionKey = GlobalKey();

  void _showRecords(HomeFilter filter) {
    widget.onFilterChanged(filter);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetContext = _recentSectionKey.currentContext;
      if (targetContext == null) return;
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: .08,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasRecords = widget.records.isNotEmpty;
    final filtered = widget.records.where((record) {
      return switch (widget.filter) {
        HomeFilter.all => true,
        HomeFilter.out => record.direction == RecordDirection.out,
        HomeFilter.borrowed => record.direction == RecordDirection.borrowed,
        HomeFilter.heart =>
          record.settlementMode == SettlementMode.favorOnly ||
              record.direction == RecordDirection.heart,
      };
    }).toList();
    final todos = widget.records
        .where(
          (record) =>
              record.isOpen &&
              (record.tone == StatusTone.due ||
                  record.tone == StatusTone.today),
        )
        .take(2)
        .toList();
    final now = DateTime.now();
    final monthlyLent = LedgerLogic.lentItemSummary(
      widget.records.where((record) {
        final occurredAt = LedgerLogic.effectiveOccurredAt(record);
        return occurredAt.year == now.year && occurredAt.month == now.month;
      }),
    );
    final totalLent = LedgerLogic.lentItemSummary(widget.records);
    final contactsByName = {
      for (final contact in widget.contacts) contact.name: contact,
    };
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LedgerCard(
              todos: todos,
              onQuickAdd: widget.onQuickAdd,
              onOpenRecord: widget.onOpenRecord,
              onOpenReminder: widget.onOpenReminder,
            ),
            const BrandSectionHeader(title: '快捷记一笔', showRule: false),
            _QuickActionBar(onSelected: widget.onQuickAction),
            _LentSummary(monthly: monthlyLent, total: totalLent),
            BrandSectionHeader(
              key: _recentSectionKey,
              title: '最近往来',
              trailing: hasRecords ? '全部记录' : null,
              onTrailingTap: hasRecords ? widget.onOpenAllRecords : null,
              showRule: false,
            ),
            if (!hasRecords)
              const _HomeEmptyState()
            else ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: HomeFilter.values
                      .map(
                        (item) => SelectionChip(
                          label: item.label,
                          selected: widget.filter == item,
                          onTap: () => _showRecords(item),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 8),
              if (filtered.isEmpty)
                const _HomeFilteredEmptyState()
              else
                ...filtered
                    .take(8)
                    .map(
                      (record) => RecordRow(
                        record: record,
                        contact: contactsByName[record.who],
                        showContactAvatar: true,
                        onTap: () => widget.onOpenRecord(record),
                      ),
                    ),
            ],
            const BrandSignoff(),
          ],
        ),
      ),
    );
  }
}

class _HomeEmptyState extends StatelessWidget {
  const _HomeEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('home-empty-state'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.fromLTRB(19, 18, 19, 17),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.card, context.jadeSoft.withValues(alpha: .82)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.line),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            bottom: -22,
            child: Icon(
              Icons.local_florist_outlined,
              size: 112,
              color: context.jade.withValues(alpha: .07),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.card.withValues(alpha: .76),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: context.line2),
                ),
                child: Text(
                  '未落笔',
                  style: AppTextStyles.serif(
                    fontSize: 9,
                    color: context.jade,
                    letterSpacing: .1,
                  ),
                ),
              ),
              const SizedBox(height: 13),
              Text(
                '这一页，等你写下第一段往来',
                style: AppTextStyles.serif(
                  fontSize: 20,
                  color: context.ink,
                  height: 1.4,
                  letterSpacing: .04,
                ),
              ),
              const SizedBox(height: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 270),
                child: Text(
                  '从上面的借出或借入开始。借了什么、何时该归还，都会一页页收进这里。',
                  style: AppTextStyles.sans(
                    fontSize: 11,
                    color: context.ink3,
                    height: 1.75,
                  ),
                ),
              ),
              const SizedBox(height: 15),
              Row(
                children: const [
                  _EmptyFlowStep(label: '借出'),
                  _EmptyFlowDivider(),
                  _EmptyFlowStep(label: '记下归期'),
                  _EmptyFlowDivider(),
                  _EmptyFlowStep(label: '再拾回'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyFlowStep extends StatelessWidget {
  const _EmptyFlowStep({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: .74),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: context.line2),
      ),
      child: Text(
        label,
        style: AppTextStyles.sans(
          fontSize: 9.5,
          fontWeight: FontWeight.w500,
          color: context.ink2,
        ),
      ),
    );
  }
}

class _EmptyFlowDivider extends StatelessWidget {
  const _EmptyFlowDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        '·',
        style: AppTextStyles.serif(fontSize: 13, color: context.ink4),
      ),
    );
  }
}

class _HomeFilteredEmptyState extends StatelessWidget {
  const _HomeFilteredEmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 16),
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: .64),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line2),
      ),
      child: Column(
        children: [
          Icon(
            Icons.local_florist_outlined,
            size: 22,
            color: context.jade.withValues(alpha: .48),
          ),
          const SizedBox(height: 7),
          Text(
            '这一类还没有往来',
            style: AppTextStyles.serif(fontSize: 13, color: context.ink3),
          ),
        ],
      ),
    );
  }
}

class _LentSummary extends StatelessWidget {
  const _LentSummary({required this.monthly, required this.total});

  final LentItemSummary monthly;
  final LentItemSummary total;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('home-lent-summary'),
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: context.card2.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: context.line2),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _LentSummaryCell(
                label: '本月借出',
                summary: monthly,
                valueColor: context.jade,
              ),
            ),
            Container(width: 1, height: 34, color: context.line2),
            Expanded(
              child: _LentSummaryCell(
                label: '累计借出',
                summary: total,
                valueColor: context.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LentSummaryCell extends StatelessWidget {
  const _LentSummaryCell({
    required this.label,
    required this.summary,
    required this.valueColor,
  });

  final String label;
  final LentItemSummary summary;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.sans(
              fontSize: 9,
              color: context.ink4,
              letterSpacing: .05,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.times} 次 · ${summary.itemCount} 件',
            style: AppTextStyles.mono(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionBar extends StatelessWidget {
  const _QuickActionBar({required this.onSelected});

  final ValueChanged<QuickQuadrant> onSelected;

  @override
  Widget build(BuildContext context) {
    final actions = [
      (
        quadrant: QuickQuadrant.lendItem,
        label: '借出物品',
        icon: Icons.menu_book_outlined,
        foreground: context.jade,
        background: context.jadeSoft,
      ),
      (
        quadrant: QuickQuadrant.borrowItem,
        label: '借入物品',
        icon: Icons.inventory_2_outlined,
        foreground: context.indigo,
        background: context.indigoSoft,
      ),
      (
        quadrant: QuickQuadrant.lendCash,
        label: '借出款项',
        icon: Icons.call_made_rounded,
        foreground: context.gamboge,
        background: context.gambogeSoft,
      ),
      (
        quadrant: QuickQuadrant.borrowCash,
        label: '借入款项',
        icon: Icons.call_received_rounded,
        foreground: context.cinnabar,
        background: context.cinnabarSoft,
      ),
    ];

    return Row(
      children: [
        for (var index = 0; index < actions.length; index++) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: _QuickActionTile(
              label: actions[index].label,
              icon: actions[index].icon,
              foreground: actions[index].foreground,
              background: actions[index].background,
              onTap: () => onSelected(actions[index].quadrant),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: foreground.withValues(alpha: .12)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: context.card.withValues(alpha: .62),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: foreground),
                ),
                const SizedBox(height: 7),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.sans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: context.ink2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LedgerCard extends StatelessWidget {
  const _LedgerCard({
    required this.todos,
    required this.onQuickAdd,
    required this.onOpenRecord,
    required this.onOpenReminder,
  });

  final List<BorrowRecord> todos;
  final VoidCallback onQuickAdd;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final ValueChanged<BorrowRecord> onOpenReminder;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 11),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? .24 : .07),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: todos.isEmpty
          ? _EmptyTodayContent(onQuickAdd: onQuickAdd)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '今日拾花',
                      style: AppTextStyles.serif(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: context.jade,
                        letterSpacing: .16,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.local_florist_outlined,
                      size: 25,
                      color: context.jade.withValues(alpha: .12),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  '今天，有 ${todos.length} 段往来值得开口',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.serif(
                    fontSize: 15,
                    color: context.ink2,
                    letterSpacing: .04,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '把该开口的事轻轻拾回来。',
                  style: AppTextStyles.sans(
                    fontSize: 9.5,
                    color: context.ink4,
                    letterSpacing: .03,
                  ),
                ),
                const SizedBox(height: 9),
                ...List.generate(todos.length * 2 - 1, (index) {
                  if (index.isOdd) {
                    return Divider(height: 13, color: context.line2);
                  }
                  final record = todos[index ~/ 2];
                  return _TodoRow(
                    record: record,
                    onTap: () => onOpenRecord(record),
                    onReminder: () => onOpenReminder(record),
                  );
                }),
              ],
            ),
    );
  }
}

class _EmptyTodayContent extends StatelessWidget {
  const _EmptyTodayContent({required this.onQuickAdd});

  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '今日拾花',
              style: AppTextStyles.serif(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: context.jade,
                letterSpacing: .16,
              ),
            ),
            const Spacer(),
            Text(
              '0 笔待办',
              style: AppTextStyles.sans(
                fontSize: 9,
                color: context.ink4,
                letterSpacing: .06,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.jadeSoft,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.event_available_outlined,
                size: 21,
                color: context.jade,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '今天没有要提醒的往来',
                    style: AppTextStyles.serif(
                      fontSize: 17,
                      color: context.ink,
                      letterSpacing: .035,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '新记一笔后，到期与逾期事项\n会在这里替你留神。',
                    style: AppTextStyles.sans(
                      fontSize: 10.2,
                      color: context.ink3,
                      height: 1.7,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [context.jade, AppColors.jade2],
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: context.jade.withValues(alpha: .18),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: InkWell(
              key: const ValueKey('empty-today-add'),
              onTap: onQuickAdd,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: Color(0xFFF5FBF8),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '记一笔',
                      style: AppTextStyles.sans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5FBF8),
                        letterSpacing: .04,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: Divider(height: 1, color: context.line2)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                '借出 · 借入 · 款项',
                style: AppTextStyles.sans(
                  fontSize: 8.8,
                  color: context.ink4,
                  letterSpacing: .04,
                ),
              ),
            ),
            Expanded(child: Divider(height: 1, color: context.line2)),
          ],
        ),
      ],
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({
    required this.record,
    required this.onTap,
    required this.onReminder,
  });

  final BorrowRecord record;
  final VoidCallback onTap;
  final VoidCallback onReminder;

  @override
  Widget build(BuildContext context) {
    final accent = record.tone == StatusTone.today
        ? context.gamboge
        : context.cinnabar;
    final title = record.kind == AssetKind.item
        ? record.title
        : '${record.who}的 ${record.amount}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .1),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                record.kind == AssetKind.item
                    ? Icons.menu_book_outlined
                    : Icons.payments_outlined,
                size: 15,
                color: accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${record.who} · ${record.state} · ${record.meta}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.sans(
                      fontSize: 10.2,
                      color: context.ink3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onReminder,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                minimumSize: const Size(50, 40),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: AppTextStyles.sans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('提醒'),
            ),
          ],
        ),
      ),
    );
  }
}

class QuickEntryPage extends StatefulWidget {
  const QuickEntryPage({
    super.key,
    required this.quadrant,
    required this.contacts,
    required this.items,
    required this.records,
    required this.onQuadrantChanged,
    required this.onClose,
    required this.onSave,
    this.onCreateContact,
    this.initialItemName,
    this.initialRecord,
    this.templateRecord,
  });

  final QuickQuadrant quadrant;
  final List<ContactRecord> contacts;
  final List<LibraryItem> items;
  final List<BorrowRecord> records;
  final ValueChanged<QuickQuadrant> onQuadrantChanged;
  final VoidCallback onClose;
  final ValueChanged<QuickEntryResult> onSave;
  final Future<ContactRecord?> Function()? onCreateContact;
  final String? initialItemName;
  final BorrowRecord? initialRecord;
  final BorrowRecord? templateRecord;

  @override
  State<QuickEntryPage> createState() => _QuickEntryPageState();
}

class _QuickEntryPageState extends State<QuickEntryPage> {
  SettlementMode _settlement = SettlementMode.standard;
  int _contactIndex = -1;
  ContactRecord? _selectedContactOverride;
  late final TextEditingController _assetController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  late List<String> _imagePaths;
  DateTime _occurredAt = DateTime.now();
  DateTime? _dueAt;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialRecord;
    final template = widget.templateRecord;
    if (initial != null) {
      final contactIndex = widget.contacts.indexWhere(
        (contact) => contact.name == initial.who,
      );
      if (contactIndex >= 0) {
        _contactIndex = contactIndex;
      } else {
        _selectedContactOverride = ContactRecord(
          name: initial.who,
          relation: initial.relation,
          initial: initial.initial,
          avatarIndex: initial.avatarIndex,
          subtitle: '',
          balance: '',
          tone: BalanceTone.muted,
        );
      }
      _settlement = initial.settlementMode;
      final now = DateTime.now();
      _occurredAt =
          initial.occurredAt ?? DateTime(now.year, now.month, now.day);
      _dueAt = initial.dueAt;
    } else if (template != null) {
      final contactIndex = widget.contacts.indexWhere(
        (contact) => contact.name == template.who,
      );
      if (contactIndex >= 0) {
        _contactIndex = contactIndex;
      } else {
        _selectedContactOverride = ContactRecord(
          name: template.who,
          relation: template.relation,
          initial: template.initial,
          avatarIndex: template.avatarIndex,
          subtitle: '',
          balance: '',
          tone: BalanceTone.muted,
        );
      }
      _settlement = template.settlementMode;
      final now = DateTime.now();
      _occurredAt = DateTime(now.year, now.month, now.day);
      _dueAt = DateTime(now.year, now.month, now.day + 7, 9);
    } else {
      final now = DateTime.now();
      _occurredAt = DateTime(now.year, now.month, now.day);
      _dueAt = DateTime(now.year, now.month, now.day + 7, 9);
    }
    _assetController = TextEditingController(
      text: initial?.kind == AssetKind.item
          ? (initial?.itemId ?? initial?.title ?? '')
          : template?.kind == AssetKind.item
          ? (template?.itemId ?? template?.title ?? '')
          : widget.initialItemName ?? '',
    );
    _amountController = TextEditingController(
      text: initial?.kind == AssetKind.money
          ? LedgerLogic.formatCents(LedgerLogic.effectiveAmountCents(initial!))
          : template?.kind == AssetKind.money
          ? LedgerLogic.formatCents(LedgerLogic.effectiveAmountCents(template!))
          : '',
    );
    _noteController = TextEditingController(text: initial?.note ?? '');
    _imagePaths = initial != null
        ? List.of(initial.imagePaths)
        : _imagesForItemName(_assetController.text);
  }

  @override
  void didUpdateWidget(covariant QuickEntryPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialItemName != null &&
        widget.initialItemName != oldWidget.initialItemName) {
      _assetController.text = widget.initialItemName!;
      if (widget.initialRecord == null) {
        _imagePaths = _imagesForItemName(_assetController.text);
      }
    }
    if (widget.quadrant != oldWidget.quadrant) {
      _amountController.clear();
      if (!widget.quadrant.isItem) {
        _imagePaths = [];
      } else if (widget.initialRecord == null) {
        _imagePaths = _imagesForItemName(_assetController.text);
      }
    }
  }

  @override
  void dispose() {
    _assetController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initialRecord != null;
    final quadrant = widget.quadrant;
    final hasContacts = widget.contacts.isNotEmpty;
    final selectedContact =
        _selectedContactOverride ??
        (hasContacts &&
                _contactIndex >= 0 &&
                _contactIndex < widget.contacts.length
            ? widget.contacts[_contactIndex]
            : null);
    final selectedItem = _itemByName(_assetController.text);

    return LedgerScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: DetailHeader(
                title: editing ? '编辑记录' : '新增往来',
                onBack: widget.onClose,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _QuadrantPicker(
                      value: quadrant,
                      onChanged: widget.onQuadrantChanged,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.line),
                      ),
                      child: Column(
                        children: [
                          InkWell(
                            key: const ValueKey('quick-contact-picker'),
                            onTap: _pickContact,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                            child: SizedBox(
                              height: 52,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 52,
                                      child: Text(
                                        '往来对象',
                                        style: AppTextStyles.sans(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: context.ink3,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        selectedContact?.name ??
                                            (hasContacts ? '请选择往来对象' : '暂无联系人'),
                                        style: AppTextStyles.sans(
                                          fontSize: selectedContact == null
                                              ? 11.5
                                              : 14.5,
                                          fontWeight: selectedContact == null
                                              ? FontWeight.w400
                                              : FontWeight.w500,
                                          color: selectedContact == null
                                              ? context.ink4
                                              : context.ink,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      selectedContact == null ? '选择' : '更换',
                                      style: AppTextStyles.sans(
                                        fontSize: 10.5,
                                        color: context.ink4,
                                      ),
                                    ),
                                    Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 15,
                                      color: context.ink4,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Divider(
                            height: 1,
                            indent: 13,
                            endIndent: 13,
                            color: context.line2,
                          ),
                          if (quadrant.isItem)
                            InkWell(
                              key: const ValueKey('quick-item-picker'),
                              onTap: _pickItem,
                              child: SizedBox(
                                height: 52,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 52,
                                        child: Text(
                                          '物品名称',
                                          style: AppTextStyles.sans(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: context.ink3,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          _assetController.text.trim().isEmpty
                                              ? '从物品库选择'
                                              : _assetController.text.trim(),
                                          style: AppTextStyles.sans(
                                            fontSize:
                                                _assetController.text
                                                    .trim()
                                                    .isEmpty
                                                ? 11.5
                                                : 14.5,
                                            fontWeight:
                                                _assetController.text
                                                    .trim()
                                                    .isEmpty
                                                ? FontWeight.w400
                                                : FontWeight.w500,
                                            color:
                                                _assetController.text
                                                    .trim()
                                                    .isEmpty
                                                ? context.ink4
                                                : context.ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '选择',
                                        style: AppTextStyles.sans(
                                          fontSize: 10.5,
                                          color: context.ink4,
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 17,
                                        color: context.ink4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            _buildMoneyAmountField(context),
                          Divider(
                            height: 1,
                            indent: 13,
                            endIndent: 13,
                            color: context.line2,
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _DateSelectionField(
                                  key: const ValueKey('occurred-date-field'),
                                  label: '往来日期',
                                  value: _formatDate(_occurredAt),
                                  onTap: () => _pickDate(
                                    title: '选择往来日期',
                                    initialDate: _occurredAt,
                                    firstDate: DateTime.now().subtract(
                                      const Duration(days: 3650),
                                    ),
                                    lastDate: DateTime.now(),
                                    onSelected: (date) {
                                      setState(() {
                                        _occurredAt = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 34,
                                color: context.line2,
                              ),
                              Expanded(
                                child: _DateSelectionField(
                                  key: const ValueKey('due-date-field'),
                                  label: '约定归还',
                                  value: _dueAt == null
                                      ? '不设'
                                      : _formatDate(_dueAt!),
                                  onTap: () => _pickDate(
                                    title: '选择约定归还日期',
                                    initialDate:
                                        _dueAt ??
                                        DateTime.now().add(
                                          const Duration(days: 30),
                                        ),
                                    firstDate: DateTime.now(),
                                    lastDate: DateTime.now().add(
                                      const Duration(days: 3650),
                                    ),
                                    onSelected: (date) {
                                      setState(() {
                                        _dueAt = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          9,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Divider(
                            height: 1,
                            indent: 13,
                            endIndent: 13,
                            color: context.line2,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _DueQuickChip(
                                    label: '7天',
                                    selected: _dueInDays(7),
                                    onTap: () => _setDueInDays(7),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _DueQuickChip(
                                    label: '30天',
                                    selected: _dueInDays(30),
                                    onTap: () => _setDueInDays(30),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _DueQuickChip(
                                    label: '本月底',
                                    selected: _dueAtEndOfMonth,
                                    onTap: () =>
                                        setState(() => _dueAt = _endOfMonth()),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: _DueQuickChip(
                                    label: '不设归还',
                                    selected: _dueAt == null,
                                    onTap: () => setState(() => _dueAt = null),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (quadrant.isItem) ...[
                      const SizedBox(height: 14),
                      _ItemImageSection(item: selectedItem, paths: _imagePaths),
                    ],
                    const SectionHeader(title: '记账方式', top: 18),
                    Row(
                      children: [
                        Expanded(
                          child: _SettlementCard(
                            title: '正常记账',
                            subtitle: '进待收待还，到期会提醒',
                            selected: _settlement == SettlementMode.standard,
                            onTap: () => setState(
                              () => _settlement = SettlementMode.standard,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: _SettlementCard(
                            title: '只记人情',
                            subtitle: '不催不计账，只记一次人情',
                            selected: _settlement == SettlementMode.favorOnly,
                            onTap: () => setState(
                              () => _settlement = SettlementMode.favorOnly,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _EntryDetailsSection(noteController: _noteController),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              borderColor: context.line2,
              elevated: true,
              child: PrimaryButton(
                label: '保存',
                onTap: () => _saveEntry(quadrant, selectedContact),
              ),
            ),
          ],
        ),
      ),
    );
  }

  LibraryItem? _itemByName(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty) return null;
    for (final item in widget.items) {
      if (item.name == normalized) return item;
    }
    return null;
  }

  List<String> _imagesForItemName(String name) {
    final item = _itemByName(name);
    if (item == null) return const [];
    final cover = item.imagePath?.trim() ?? '';
    if (cover.isNotEmpty) return [cover];

    final related = widget.records.where((record) {
      final matchesItem =
          record.itemId == item.name ||
          record.title.replaceAll(RegExp(r'[《》]'), '') == item.name;
      return matchesItem && record.imagePaths.isNotEmpty;
    }).toList();
    related.sort(
      (left, right) =>
          LedgerLogic.effectiveOccurredAt(right)
              .compareTo(LedgerLogic.effectiveOccurredAt(left)),
    );
    final settled = related.where((record) => !record.isOpen).toList();
    final source = settled.isNotEmpty ? settled : related;
    if (source.isEmpty) return const [];
    return source.first.imagePaths.take(9).toList();
  }

  void _saveEntry(QuickQuadrant quadrant, ContactRecord? selectedContact) {
    if (selectedContact == null) {
      showNotice(
        context,
        widget.contacts.isEmpty ? '请先到「我的 · 往来对象」添加联系人' : '请选择往来对象',
      );
      return;
    }
    final amountCents = LedgerLogic.parseAmountCents(_amountController.text);
    if (quadrant.isItem && _assetController.text.trim().isEmpty) {
      showNotice(context, '请先从物品库选择物品');
      return;
    }
    if (!quadrant.isItem && (amountCents == null || amountCents <= 0)) {
      showNotice(context, '请输入有效金额，最多保留两位小数');
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onSave(
      QuickEntryResult(
        quadrant: quadrant,
        contactName: selectedContact.name,
        assetName: _assetController.text,
        amountCents: amountCents ?? 0,
        settlementMode: _settlement,
        occurredAt: _occurredAt,
        dueAt: _dueAt,
        note: _noteController.text.trim(),
        syncToItems: quadrant == QuickQuadrant.lendItem,
        imagePaths: List.unmodifiable(_imagePaths),
      ),
    );
  }

  bool _dueInDays(int days) {
    final dueAt = _dueAt;
    return dueAt != null && _sameDay(dueAt, _quickDue(days));
  }

  bool get _dueAtEndOfMonth {
    final dueAt = _dueAt;
    return dueAt != null && _sameDay(dueAt, _endOfMonth());
  }

  void _setDueInDays(int days) {
    setState(() => _dueAt = _quickDue(days));
  }

  DateTime _quickDue(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days, 9);
  }

  DateTime _endOfMonth() {
    final now = DateTime.now();
    return DateTime(now.year, now.month + 1, 0, 9);
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Widget _buildMoneyAmountField(BuildContext context) {
    final borrowed = widget.quadrant == QuickQuadrant.borrowCash;
    final accent = borrowed ? context.indigo : context.jade;
    final soft = borrowed ? context.indigoSoft : context.jadeSoft;
    final hasAmount = _amountController.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
      child: Container(
        height: 96,
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [soft.withValues(alpha: .58), context.card],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent.withValues(alpha: .2)),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: .2),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Text(
                '¥',
                style: AppTextStyles.mono(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: context.paper2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    borrowed ? '借入金额' : '借出金额',
                    style: AppTextStyles.sans(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.ink3,
                      letterSpacing: .05,
                    ),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    height: 46,
                    child: TextField(
                      key: const ValueKey('quick-amount'),
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlignVertical: TextAlignVertical.center,
                      cursorHeight: 28,
                      onChanged: (_) => setState(() {}),
                      style: AppTextStyles.mono(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                        color: context.ink,
                        letterSpacing: -.3,
                        height: 1,
                      ),
                      strutStyle: const StrutStyle(
                        fontSize: 28,
                        height: 1,
                        forceStrutHeight: true,
                      ),
                      decoration: InputDecoration(
                        hintText: '0.00',
                        hintStyle: AppTextStyles.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: context.ink4,
                        ),
                        filled: false,
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (hasAmount)
              IconButton(
                key: const ValueKey('quick-amount-clear'),
                tooltip: '清空金额',
                onPressed: () {
                  _amountController.clear();
                  setState(() {});
                },
                style: IconButton.styleFrom(
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                  backgroundColor: context.card2,
                  foregroundColor: context.ink4,
                ),
                icon: const Icon(Icons.close_rounded, size: 16),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickContact() async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => _ContactPickerSheet(
        contacts: widget.contacts,
        records: widget.records,
        selectedName:
            _selectedContactOverride?.name ??
            (_contactIndex < 0 ||
                    widget.contacts.isEmpty ||
                    _contactIndex >= widget.contacts.length
                ? ''
                : widget.contacts[_contactIndex].name),
        canAddContact: widget.onCreateContact != null,
      ),
    );
    if (!mounted || selected == null) return;
    if (selected.isEmpty) {
      final created = await widget.onCreateContact?.call();
      if (created != null && mounted) {
        setState(() => _selectedContactOverride = created);
      }
      return;
    }
    final index = widget.contacts.indexWhere(
      (contact) => contact.name == selected,
    );
    setState(() {
      _selectedContactOverride = null;
      _contactIndex = index;
    });
  }

  Future<void> _pickItem() async {
    FocusScope.of(context).unfocus();
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => _ItemSelectionPage(
          items: widget.items,
          records: widget.records,
          selectedName: _assetController.text.trim(),
        ),
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _assetController.text = selected;
        _imagePaths = _imagesForItemName(selected);
      });
    }
  }

  Future<void> _pickDate({
    required String title,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required ValueChanged<DateTime> onSelected,
  }) async {
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => LedgerDatePickerSheet(
        title: title,
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,
      ),
    );
    if (selected != null && mounted) onSelected(selected);
  }
}

class _QuadrantPicker extends StatelessWidget {
  const _QuadrantPicker({required this.value, required this.onChanged});

  final QuickQuadrant value;
  final ValueChanged<QuickQuadrant> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: [
          _CompactChoiceRow(
            label: '往来方向',
            keyPrefix: 'direction',
            options: const ['借出', '借入'],
            selected: value.direction,
            onSelected: (direction) => onChanged(
              QuickQuadrant.values.firstWhere(
                (item) =>
                    item.direction == direction && item.kind == value.kind,
              ),
            ),
          ),
          Divider(height: 12, color: context.line2),
          _CompactChoiceRow(
            label: '往来类型',
            keyPrefix: 'kind',
            options: const ['物品', '金钱'],
            selected: value.kind,
            onSelected: (kind) => onChanged(
              QuickQuadrant.values.firstWhere(
                (item) =>
                    item.direction == value.direction && item.kind == kind,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactChoiceRow extends StatelessWidget {
  const _CompactChoiceRow({
    required this.label,
    required this.keyPrefix,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final String keyPrefix;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    String displayLabel(String option) {
      return switch (option) {
        '借出' => '我借出',
        '借入' => '我借入',
        '物品' => '借物',
        '金钱' => '借钱',
        _ => option,
      };
    }

    return Row(
      children: [
        SizedBox(
          width: 56,
          child: Text(
            label,
            style: AppTextStyles.sans(
              fontSize: 11,
              color: context.ink3,
              letterSpacing: .08,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Row(
            children: List.generate(options.length, (index) {
              final option = options[index];
              final active = option == selected;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  label: '$label，${displayLabel(option)}',
                  child: GestureDetector(
                    key: ValueKey('quick-$keyPrefix-$index'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(option),
                    child: ExcludeSemantics(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 39,
                        margin: EdgeInsets.only(
                          right: index == options.length - 1 ? 0 : 7,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active ? context.jadeSoft : context.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active ? context.jade : context.line,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (active) ...[
                              Container(
                                width: 4,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: context.cinnabar,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                displayLabel(option),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.sans(
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: active ? context.jade : context.ink3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _SettlementCard extends StatelessWidget {
  const _SettlementCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? context.jadeSoft : context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? context.jade : context.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: AppTextStyles.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? context.jade : context.ink,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 16,
                    color: selected ? context.jade : context.ink4,
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: AppTextStyles.sans(
                  fontSize: 10.5,
                  color: context.ink3,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemImageSection extends StatelessWidget {
  const _ItemImageSection({required this.item, required this.paths});

  final LibraryItem? item;
  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    final hasCover =
        item?.imagePath != null && item!.imagePath!.trim().isNotEmpty;
    final source = hasCover
        ? '物品封面'
        : paths.isNotEmpty
        ? '上次归还'
        : '默认图标';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BrandSectionHeader(title: '物品影像', trailing: source, top: 18),
        if (item == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.card2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.line2),
            ),
            child: Text(
              '选择物品后自动带出图片',
              style: AppTextStyles.sans(fontSize: 10.5, color: context.ink4),
            ),
          )
        else if (paths.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: context.card2,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.line2),
            ),
            child: Row(
              children: [
                ItemVisual(item: item!, size: 48, radius: 12),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    '暂无图片，使用物品默认图标',
                    style: AppTextStyles.sans(
                      fontSize: 10.5,
                      color: context.ink3,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          LedgerPhotoStrip(
            key: const ValueKey('quick-item-image-strip'),
            paths: paths,
            height: 112,
            tileWidth: 112,
          ),
      ],
    );
  }
}

class _EntryDetailsSection extends StatelessWidget {
  const _EntryDetailsSection({required this.noteController});

  final TextEditingController noteController;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '备注',
                style: AppTextStyles.serif(
                  fontSize: 13,
                  color: context.ink2,
                  letterSpacing: .08,
                ),
              ),
              const Spacer(),
              Text(
                '选填',
                style: AppTextStyles.sans(fontSize: 9.5, color: context.ink4),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('quick-note-field'),
            controller: noteController,
            minLines: 3,
            maxLines: 4,
            style: AppTextStyles.sans(
              fontSize: 13,
              color: context.ink2,
              height: 1.7,
            ),
            decoration: InputDecoration(
              hintText: '写下一点只有你们懂的分寸',
              isDense: true,
              fillColor: context.card2,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DueQuickChip extends StatelessWidget {
  const _DueQuickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? context.jadeSoft : context.card2,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: selected ? context.jade : context.line),
        ),
        child: Text(
          label,
          style: AppTextStyles.sans(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? context.jade : context.ink3,
          ),
        ),
      ),
    );
  }
}

class _DateSelectionField extends StatelessWidget {
  const _DateSelectionField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.sans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: context.ink4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    style: AppTextStyles.sans(
                      fontSize: 12.5,
                      color: context.ink2,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.calendar_today_outlined, size: 14, color: context.ink4),
          ],
        ),
      ),
    );
  }
}

class _ItemSelectionPage extends StatefulWidget {
  const _ItemSelectionPage({
    required this.items,
    required this.records,
    required this.selectedName,
  });

  final List<LibraryItem> items;
  final List<BorrowRecord> records;
  final String selectedName;

  @override
  State<_ItemSelectionPage> createState() => _ItemSelectionPageState();
}

class _ItemSelectionPageState extends State<_ItemSelectionPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = _query.trim().toLowerCase();
    final filtered = widget.items.where((item) {
      if (normalized.isEmpty) return true;
      return item.name.toLowerCase().contains(normalized) ||
          item.category.toLowerCase().contains(normalized);
    }).toList();
    final availableItems = filtered.where((item) => !item.isLent).toList();
    final lentItems = filtered.where((item) => item.isLent).toList();

    return LedgerScaffold(
      backgroundColor: context.paper2,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: DetailHeader(
                title: '选择物品',
                onBack: () => Navigator.pop(context),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: TextField(
                key: const ValueKey('item-search-field'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: '搜索物品库',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                children: [
                  for (final item in availableItems)
                    _buildAvailableItemRow(context, item),
                  for (final item in lentItems)
                    _buildUnavailableItemRow(context, item),
                  if (availableItems.isEmpty && lentItems.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36),
                      child: Column(
                        children: [
                          Text(
                            '物品库里没有找到匹配物品',
                            style: AppTextStyles.sans(
                              fontSize: 12,
                              color: context.ink3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '请先到物品库页面添加',
                            style: AppTextStyles.sans(
                              fontSize: 10.5,
                              color: context.ink4,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableItemRow(BuildContext context, LibraryItem item) {
    final selected = item.name == widget.selectedName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: ValueKey('item-option-${item.name}'),
        color: selected
            ? context.jadeSoft.withValues(alpha: .56)
            : context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? context.jade.withValues(alpha: .52)
                : context.line,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, item.name),
          child: _buildItemContent(context, item, enabled: true),
        ),
      ),
    );
  }

  Widget _buildUnavailableItemRow(BuildContext context, LibraryItem item) {
    return Semantics(
      enabled: false,
      label: '${item.name}，正在漂流中，暂不可选',
      child: Container(
        key: ValueKey('item-unavailable-${item.name}'),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: context.card2.withValues(alpha: .52),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.line2),
        ),
        child: Opacity(
          opacity: .6,
          child: _buildItemContent(context, item, enabled: false),
        ),
      ),
    );
  }

  Widget _buildItemContent(
    BuildContext context,
    LibraryItem item, {
    required bool enabled,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 10, 13, 10),
      child: Row(
        children: [
          ItemVisual(item: item, size: enabled ? 50 : 46, radius: 14),
          const SizedBox(width: 11),
          StatusStamp(
            label: item.state,
            tone: enabled ? StatusTone.ok : StatusTone.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.sans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: enabled ? context.ink : context.ink3,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '借出 ${_lendCountFor(item)} 次',
            style: AppTextStyles.mono(
              fontSize: 10.5,
              color: enabled ? context.ink3 : context.ink4,
            ),
          ),
        ],
      ),
    );
  }

  int _lendCountFor(LibraryItem item) {
    final recordCount = widget.records.where((record) {
      return record.itemId == item.name ||
          record.title.replaceAll(RegExp(r'[《》]'), '') == item.name;
    }).length;
    final storedMatch = RegExp(r'借出过\s*(\d+)\s*次').firstMatch(item.meta);
    final storedCount = storedMatch == null
        ? 0
        : int.parse(storedMatch.group(1)!);
    return recordCount > storedCount ? recordCount : storedCount;
  }
}

class _ContactPickerSheet extends StatefulWidget {
  const _ContactPickerSheet({
    required this.contacts,
    required this.records,
    required this.selectedName,
    this.canAddContact = false,
  });

  final List<ContactRecord> contacts;
  final List<BorrowRecord> records;
  final String selectedName;
  final bool canAddContact;

  @override
  State<_ContactPickerSheet> createState() => _ContactPickerSheetState();
}

class _ContactPickerSheetState extends State<_ContactPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = _query.trim().toLowerCase();
    final filtered = widget.contacts.where((contact) {
      if (normalized.isEmpty) return true;
      return contact.name.toLowerCase().contains(normalized) ||
          contact.relation.toLowerCase().contains(normalized);
    }).toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .72,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '选择往来对象',
                      style: AppTextStyles.serif(
                        fontSize: 20,
                        color: context.ink,
                      ),
                    ),
                  ),
                  if (widget.canAddContact)
                    TextButton(
                      key: const ValueKey('contact-create-from-picker'),
                      onPressed: () => Navigator.pop(context, ''),
                      style: TextButton.styleFrom(
                        foregroundColor: context.jade,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: AppTextStyles.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('新增联系人'),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('contact-search-field'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: '搜索已保存的联系人',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: filtered.isEmpty
                    ? Center(
                        heightFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 26,
                          ),
                          child: Text(
                            widget.contacts.isEmpty
                                ? '还没有保存联系人\n请先到「我的 · 往来对象」添加'
                                : '没有找到这位联系人',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.sans(
                              fontSize: 12,
                              color: context.ink4,
                              height: 1.8,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const ClampingScrollPhysics(),
                        itemCount: filtered.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final contact = filtered[index];
                          final selected = contact.name == widget.selectedName;
                          final subtitle = contact.subtitle
                              .replaceAll('已结清', '')
                              .replaceAll('已两清', '')
                              .replaceAll(RegExp(r'^\s*·\s*|\s*·\s*$'), '')
                              .trim();
                          return Semantics(
                            selected: selected,
                            button: true,
                            child: Material(
                              key: ValueKey('contact-option-${contact.name}'),
                              color: selected
                                  ? context.jadeSoft.withValues(alpha: .62)
                                  : Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: selected
                                      ? context.jade.withValues(alpha: .34)
                                      : Colors.transparent,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () =>
                                    Navigator.pop(context, contact.name),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 9,
                                  ),
                                  child: Row(
                                    children: [
                                      AvatarBadge(
                                        label: contact.initial,
                                        paletteIndex: contact.avatarIndex,
                                        size: 38,
                                        radius: 12,
                                        imagePath: contact.avatarPath,
                                        fallbackIcon:
                                            Icons.person_outline_rounded,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                RelationStamp(
                                                  relation: contact.relation,
                                                ),
                                                const SizedBox(width: 7),
                                                Expanded(
                                                  child: Text(
                                                    contact.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTextStyles.sans(
                                                      fontSize: 14,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: context.ink,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (subtitle.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                subtitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.sans(
                                                  fontSize: 10.5,
                                                  color: context.ink3,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '借过 ${LedgerLogic.itemLendCountFor(contactName: contact.name, records: widget.records)} 次',
                                        style: AppTextStyles.mono(
                                          fontSize: 10.5,
                                          color: context.ink3,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
