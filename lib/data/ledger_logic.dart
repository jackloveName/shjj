import '../models.dart';

class LedgerMetrics {
  const LedgerMetrics({
    required this.receivableCents,
    required this.payableCents,
    required this.openCount,
    required this.outsideItemCount,
  });

  final int receivableCents;
  final int payableCents;
  final int openCount;
  final int outsideItemCount;

  int get netCents => receivableCents - payableCents;
}

class ContactLedgerSummary {
  const ContactLedgerSummary({
    required this.lentCents,
    required this.borrowedCents,
    required this.openItemCount,
  });

  final int lentCents;
  final int borrowedCents;
  final int openItemCount;

  int get netCents => lentCents - borrowedCents;
}

class LentItemSummary {
  const LentItemSummary({required this.times, required this.itemCount});

  final int times;
  final int itemCount;
}

abstract final class LedgerLogic {
  static int _recordSequence = 0;

  static List<String> _mergePaths(Iterable<String> paths) {
    return paths.where((path) => path.trim().isNotEmpty).toSet().toList();
  }

  static String _newRecordId(DateTime occurredAt) {
    final occurred = occurredAt.microsecondsSinceEpoch;
    final now = DateTime.now().microsecondsSinceEpoch;
    return 'tx_${occurred}_${now}_${_recordSequence++}';
  }

  static List<BorrowRecord> ensureUniqueRecordIds(
    Iterable<BorrowRecord> records,
  ) {
    final seen = <String>{};
    final result = <BorrowRecord>[];
    for (final record in records) {
      var updated = record;
      if (updated.id.isEmpty || seen.contains(updated.id)) {
        var candidate = _newRecordId(updated.occurredAt ?? DateTime.now());
        while (seen.contains(candidate)) {
          candidate = _newRecordId(updated.occurredAt ?? DateTime.now());
        }
        updated = updated.copyWith(id: candidate);
      }
      seen.add(updated.id);
      result.add(updated);
    }
    return result;
  }

  static int? parseAmountCents(String input) {
    final normalized = input.trim().replaceAll(RegExp(r'[\s¥￥,，]'), '');
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final whole = int.tryParse(parts.first);
    if (whole == null || whole > 9999999999) return null;
    final fraction = parts.length == 1
        ? 0
        : int.tryParse(parts.last.padRight(2, '0'));
    if (fraction == null) return null;
    return whole * 100 + fraction;
  }

  static int effectiveAmountCents(BorrowRecord record) {
    if (record.amountCents > 0) return record.amountCents;
    final amount = record.amount.replaceFirst(RegExp(r'^[+−-]'), '');
    return parseAmountCents(amount) ?? 0;
  }

  static int remainingCents(BorrowRecord record) {
    return record.remainingAmountCents ?? effectiveAmountCents(record);
  }

  static DateTime effectiveOccurredAt(BorrowRecord record) {
    if (record.occurredAt != null) return record.occurredAt!;
    final days = RegExp(r'(\d+)\s*天').firstMatch(record.meta)?.group(1);
    final elapsed = days == null ? 32 : int.parse(days);
    return DateTime.now().subtract(Duration(days: elapsed));
  }

  static int elapsedCalendarDaysSince(DateTime occurredAt, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final occurredDay = DateTime(
      occurredAt.year,
      occurredAt.month,
      occurredAt.day,
    );
    return today.difference(occurredDay).inDays.clamp(0, 999);
  }

  static int elapsedDaysFor(BorrowRecord record, {DateTime? now}) {
    return elapsedCalendarDaysSince(effectiveOccurredAt(record), now: now);
  }

  static int overdueDaysFor(BorrowRecord record, {DateTime? now}) {
    final dueAt = record.dueAt;
    if (dueAt == null) return 0;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
    return today.difference(dueDay).inDays.clamp(0, 999);
  }

  static int remainingDaysFor(BorrowRecord record, {DateTime? now}) {
    final dueAt = record.dueAt;
    if (dueAt == null) return 0;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
    return dueDay.difference(today).inDays.clamp(0, 999);
  }

  static BorrowRecord refreshRecordStatus(
    BorrowRecord record, {
    DateTime? now,
  }) {
    if (!record.isOpen || (record.occurredAt == null && record.dueAt == null)) {
      return record;
    }
    final current = now ?? DateTime.now();
    final occurredAt = effectiveOccurredAt(record);
    final elapsed = elapsedCalendarDaysSince(occurredAt, now: current);
    final direction = switch (record.direction) {
      RecordDirection.out => '借出',
      RecordDirection.borrowed => '借入',
      RecordDirection.heart => '记在',
    };
    final meta = '$direction $elapsed 天';
    var state = record.state;
    var tone = record.tone;
    final dueAt = record.dueAt;
    if (dueAt != null) {
      final overdueDays = overdueDaysFor(record, now: current);
      final today = DateTime(current.year, current.month, current.day);
      final dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
      final dueDayDelta = today.difference(dueDay).inDays;
      if (record.state == '部分归还中') {
        if (dueDayDelta > 0) {
          tone = StatusTone.due;
        } else if (dueDayDelta == 0) {
          tone = StatusTone.today;
        }
      } else if (dueDayDelta > 0) {
        state = '逾期 $overdueDays 天';
        tone = StatusTone.due;
      } else if (dueDayDelta == 0) {
        state = '今天到期';
        tone = StatusTone.today;
      } else {
        state = '待归还';
        tone = StatusTone.info;
      }
    }
    if (meta == record.meta && state == record.state && tone == record.tone) {
      return record;
    }
    return record.copyWith(meta: meta, state: state, tone: tone);
  }

  static List<BorrowRecord> refreshRecordStatuses(
    Iterable<BorrowRecord> records, {
    DateTime? now,
  }) {
    return records
        .map((record) => refreshRecordStatus(record, now: now))
        .toList();
  }

  static LentItemSummary lentItemSummary(Iterable<BorrowRecord> records) {
    final lentItems = records
        .where(
          (record) =>
              record.direction == RecordDirection.out &&
              record.kind == AssetKind.item,
        )
        .toList();
    final itemCount = lentItems
        .map((record) {
          final itemId = record.itemId?.trim() ?? '';
          return itemId.isNotEmpty ? itemId : record.title.trim();
        })
        .where((key) => key.isNotEmpty)
        .toSet()
        .length;
    return LentItemSummary(times: lentItems.length, itemCount: itemCount);
  }

  static int itemLendCountFor({
    required String contactName,
    required Iterable<BorrowRecord> records,
  }) {
    return records
        .where(
          (record) =>
              record.who == contactName &&
              record.direction == RecordDirection.out &&
              record.kind == AssetKind.item,
        )
        .length;
  }

  static LedgerMetrics metricsFor(List<BorrowRecord> records) {
    var receivable = 0;
    var payable = 0;
    var open = 0;
    var outsideItems = 0;

    for (final record in records.where((record) => record.isOpen)) {
      open++;
      if (record.kind == AssetKind.item) outsideItems++;
      if (record.kind != AssetKind.money ||
          record.settlementMode == SettlementMode.favorOnly) {
        continue;
      }
      final amount = remainingCents(record);
      if (record.direction == RecordDirection.out) {
        receivable += amount;
      } else if (record.direction == RecordDirection.borrowed) {
        payable += amount;
      }
    }

    return LedgerMetrics(
      receivableCents: receivable,
      payableCents: payable,
      openCount: open,
      outsideItemCount: outsideItems,
    );
  }

  static ContactLedgerSummary contactSummary({
    required String contactName,
    required List<BorrowRecord> records,
  }) {
    var lent = 0;
    var borrowed = 0;
    var openItems = 0;
    for (final record in records.where(
      (record) => record.who == contactName && record.isOpen,
    )) {
      if (record.kind == AssetKind.item) openItems++;
      if (record.kind != AssetKind.money ||
          record.settlementMode == SettlementMode.favorOnly) {
        continue;
      }
      final amount = remainingCents(record);
      if (record.direction == RecordDirection.out) {
        lent += amount;
      } else if (record.direction == RecordDirection.borrowed) {
        borrowed += amount;
      }
    }
    return ContactLedgerSummary(
      lentCents: lent,
      borrowedCents: borrowed,
      openItemCount: openItems,
    );
  }

  static BorrowRecord createRecord({
    required QuickEntryResult entry,
    required List<ContactRecord> contacts,
  }) {
    final quadrant = entry.quadrant;
    final isOutgoing = quadrant.direction == '借出';
    final isItem = quadrant.isItem;
    final contactIndex = contacts.indexWhere(
      (contact) => contact.name == entry.contactName,
    );
    final contact = contactIndex < 0 ? null : contacts[contactIndex];
    final title = isItem
        ? (entry.assetName.trim().isEmpty ? '物品借还' : entry.assetName.trim())
        : '借款';
    final amountText = isItem
        ? (entry.amountCents > 0 ? '¥${formatCents(entry.amountCents)}' : '实物')
        : '${isOutgoing ? '+' : '−'}¥${formatCents(entry.amountCents)}';
    final now = DateTime.now();
    return BorrowRecord(
      id: _newRecordId(entry.occurredAt),
      direction: isOutgoing ? RecordDirection.out : RecordDirection.borrowed,
      kind: isItem ? AssetKind.item : AssetKind.money,
      who: entry.contactName,
      relation: contact?.relation ?? '朋友',
      initial:
          contact?.initial ??
          (entry.contactName.isEmpty
              ? '友'
              : entry.contactName.substring(entry.contactName.length - 1)),
      avatarIndex:
          contact?.avatarIndex ?? (entry.contactName.hashCode.abs() % 6),
      title: title,
      meta: '${quadrant.direction} 0 天',
      amount: amountText,
      state: entry.settlementMode == SettlementMode.favorOnly ? '免算清' : '待归还',
      tone: entry.settlementMode == SettlementMode.favorOnly
          ? StatusTone.ok
          : StatusTone.info,
      amountCents: entry.amountCents,
      remainingAmountCents: isItem ? 0 : entry.amountCents,
      settlementMode: entry.settlementMode,
      note: entry.note,
      occurredAt: entry.occurredAt,
      dueAt: entry.dueAt,
      itemId: isItem ? entry.assetName.trim() : null,
      imagePaths: entry.imagePaths,
      lendImagePaths: isItem ? entry.imagePaths : const [],
      returnImagePaths: const [],
      events: [
        RecordEvent(
          type: RecordEventType.created,
          at: now,
          detail:
              '${isOutgoing ? '借出' : '借入'}${isItem ? entry.assetName.trim() : '金钱往来'}',
        ),
      ],
      updatedAt: now,
    );
  }

  static BorrowRecord editRecord({
    required BorrowRecord existing,
    required QuickEntryResult entry,
    required List<ContactRecord> contacts,
  }) {
    final quadrant = entry.quadrant;
    final isOutgoing = quadrant.direction == '借出';
    final isItem = quadrant.isItem;
    final contactIndex = contacts.indexWhere(
      (item) => item.name == entry.contactName,
    );
    final contact = contactIndex < 0 ? null : contacts[contactIndex];
    final amountChanged =
        existing.kind != (isItem ? AssetKind.item : AssetKind.money) ||
        existing.amountCents != entry.amountCents;
    final remaining = isItem
        ? 0
        : amountChanged || existing.remainingAmountCents == null
        ? entry.amountCents
        : existing.remainingAmountCents;
    final keepsSettledState = !existing.isOpen;
    final title = isItem
        ? (entry.assetName.trim().isEmpty ? '物品借还' : entry.assetName.trim())
        : '借款';
    final amountText = isItem
        ? (entry.amountCents > 0 ? '¥${formatCents(entry.amountCents)}' : '实物')
        : '${isOutgoing ? '+' : '−'}¥${formatCents(entry.amountCents)}';
    final now = DateTime.now();
    final lendImages = isItem ? entry.imagePaths : existing.lendImagePaths;
    final mergedImages = _mergePaths([
      ...lendImages,
      ...existing.returnImagePaths,
    ]);
    return BorrowRecord(
      id: existing.id,
      direction: isOutgoing ? RecordDirection.out : RecordDirection.borrowed,
      kind: isItem ? AssetKind.item : AssetKind.money,
      who: entry.contactName,
      relation: contact?.relation ?? existing.relation,
      initial: contact?.initial ?? existing.initial,
      avatarIndex: contact?.avatarIndex ?? existing.avatarIndex,
      title: keepsSettledState ? existing.title : title,
      meta: keepsSettledState
          ? existing.meta
          : '${quadrant.direction} ${elapsedCalendarDaysSince(entry.occurredAt)} 天',
      amount: keepsSettledState ? existing.amount : amountText,
      state: keepsSettledState
          ? existing.state
          : entry.settlementMode == SettlementMode.favorOnly
          ? '免算清'
          : '待归还',
      tone: keepsSettledState
          ? existing.tone
          : entry.settlementMode == SettlementMode.favorOnly
          ? StatusTone.ok
          : StatusTone.info,
      amountCents: entry.amountCents,
      remainingAmountCents: keepsSettledState
          ? existing.remainingAmountCents
          : remaining,
      settlementMode: entry.settlementMode,
      note: entry.note,
      occurredAt: entry.occurredAt,
      dueAt: entry.dueAt,
      itemId: isItem ? entry.assetName.trim() : null,
      imagePaths: mergedImages,
      lendImagePaths: lendImages,
      returnImagePaths: existing.returnImagePaths,
      events: [
        ...existing.events,
        RecordEvent(type: RecordEventType.edited, at: now, detail: '更新了这笔往来'),
      ],
      updatedAt: now,
    );
  }

  static BorrowRecord settle(BorrowRecord record, SettlementType type) {
    final now = DateTime.now();
    final event = switch (type) {
      SettlementType.returned => RecordEvent(
        type: RecordEventType.returned,
        at: now,
        detail: record.kind == AssetKind.item ? '标记为已归还' : '标记为已结清',
      ),
      SettlementType.offsetByFavor => RecordEvent(
        type: RecordEventType.returned,
        at: now,
        detail: '以人情抵消',
      ),
      SettlementType.gifted => RecordEvent(
        type: RecordEventType.gifted,
        at: now,
        detail: record.kind == AssetKind.item ? '物品转赠' : '款项免除',
      ),
    };
    return switch (type) {
      SettlementType.returned => record.copyWith(
        state: record.kind == AssetKind.item ? '已归还' : '已结清',
        tone: StatusTone.ok,
        amount: record.kind == AssetKind.money ? '¥0' : record.amount,
        remainingAmountCents: 0,
        events: [...record.events, event],
        updatedAt: now,
      ),
      SettlementType.offsetByFavor => record.copyWith(
        state: '人情抵消',
        tone: StatusTone.ok,
        remainingAmountCents: 0,
        events: [...record.events, event],
        updatedAt: now,
      ),
      SettlementType.gifted => record.copyWith(
        state: record.kind == AssetKind.money ? '已免除' : '已转赠',
        tone: StatusTone.quiet,
        remainingAmountCents: 0,
        events: [...record.events, event],
        updatedAt: now,
      ),
    };
  }

  static BorrowRecord applyPartialRepayment(
    BorrowRecord record,
    int paymentCents,
  ) {
    final current = remainingCents(record);
    final remaining = (current - paymentCents).clamp(0, current);
    if (remaining == 0) {
      return settle(record, SettlementType.returned);
    }
    return record.copyWith(
      state: '部分归还中',
      tone: StatusTone.today,
      amount: '待 ¥${formatCents(remaining)}',
      remainingAmountCents: remaining,
      events: [
        ...record.events,
        RecordEvent(
          type: RecordEventType.partialReturn,
          at: DateTime.now(),
          detail:
              '归还 ¥${formatCents(paymentCents)}，剩余 ¥${formatCents(remaining)}',
        ),
      ],
      updatedAt: DateTime.now(),
    );
  }

  static BorrowRecord extendDueDate(
    BorrowRecord record,
    DateTime dueAt, {
    required String dateLabel,
  }) {
    final now = DateTime.now();
    return record.copyWith(
      dueAt: dueAt,
      events: [
        ...record.events,
        RecordEvent(
          type: RecordEventType.extended,
          at: now,
          detail: '续借至 $dateLabel',
        ),
      ],
      updatedAt: now,
    );
  }

  static List<LibraryItem> syncItemOnCreate({
    required List<LibraryItem> items,
    required QuickEntryResult entry,
  }) {
    if (entry.quadrant != QuickQuadrant.lendItem ||
        !entry.syncToItems ||
        entry.assetName.trim().isEmpty) {
      return items;
    }
    final name = entry.assetName.trim();
    final existingIndex = items.indexWhere((item) => item.name == name);
    if (existingIndex >= 0) {
      final updated = [...items];
      updated[existingIndex] = updated[existingIndex].copyWith(
        state: '漂流中',
        meta: '${entry.contactName} · 0 天',
        updatedAt: DateTime.now(),
      );
      return updated;
    }
    return [
      ...items,
      LibraryItem(
        name: name,
        category: '其他',
        state: '漂流中',
        meta: '${entry.contactName} · 0 天',
        artIndex: name.hashCode.abs() % 7,
        updatedAt: DateTime.now(),
      ),
    ];
  }

  static List<LibraryItem> syncItemOnSettlement({
    required List<LibraryItem> items,
    required BorrowRecord record,
    required SettlementType type,
  }) {
    if (record.kind != AssetKind.item) return items;
    final target =
        record.itemId ?? record.title.replaceAll(RegExp(r'[《》]'), '');
    final index = items.indexWhere((item) => item.name == target);
    if (index < 0) return items;
    final updated = [...items];
    updated[index] = updated[index].copyWith(
      state: type == SettlementType.gifted ? '已归档' : '在库',
      meta: type == SettlementType.gifted ? '已转赠' : '可用 · 已归还',
      updatedAt: DateTime.now(),
    );
    return updated;
  }

  static List<LibraryItem> syncItemOnDelete({
    required List<LibraryItem> items,
    required BorrowRecord record,
  }) {
    if (record.kind != AssetKind.item || !record.isOpen) return items;
    final target =
        record.itemId ?? record.title.replaceAll(RegExp(r'[《》]'), '');
    final index = items.indexWhere((item) => item.name == target);
    if (index < 0) return items;
    final updated = [...items];
    updated[index] = updated[index].copyWith(
      state: '在库',
      meta: '可用 · 已解除关联记录',
      updatedAt: DateTime.now(),
    );
    return updated;
  }

  static List<ContactRecord> recomputeContacts({
    required List<ContactRecord> contacts,
    required List<BorrowRecord> records,
  }) {
    return contacts.map((contact) {
      final related = records.where((record) => record.who == contact.name);
      final openRecords = related.where((record) => record.isOpen).toList();
      var net = 0;
      for (final record in openRecords) {
        if (record.kind != AssetKind.money ||
            record.settlementMode == SettlementMode.favorOnly) {
          continue;
        }
        final amount = remainingCents(record);
        net += record.direction == RecordDirection.out ? amount : -amount;
      }

      final subtitle = [
        if (openRecords.isNotEmpty) '${openRecords.length} 笔未结清',
        if (openRecords.isEmpty) '已结清',
      ].join(' · ');
      final (balance, tone) = net > 0
          ? ('待收 ¥${formatCents(net)}', BalanceTone.positive)
          : net < 0
          ? ('待还 ¥${formatCents(-net)}', BalanceTone.negative)
          : ('已两清', BalanceTone.muted);
      return contact.copyWith(subtitle: subtitle, balance: balance, tone: tone);
    }).toList();
  }

  static String formatCents(int cents) {
    final value = cents / 100;
    final raw = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2);
    final parts = raw.split('.');
    final digits = parts.first;
    final buffer = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
      buffer.write(digits[index]);
    }
    return parts.length == 1 ? buffer.toString() : '$buffer.${parts.last}';
  }
}
