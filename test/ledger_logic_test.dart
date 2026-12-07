import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shjj/data.dart';
import 'package:shjj/data/ledger_logic.dart';
import 'package:shjj/data/ledger_repository.dart';
import 'package:shjj/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('new money records update totals and contact balances', () {
    final entry = QuickEntryResult(
      quadrant: QuickQuadrant.lendCash,
      contactName: '老周',
      assetName: '',
      amountCents: 50000,
      settlementMode: SettlementMode.standard,
      occurredAt: DateTime(2026, 12, 4, 9),
      dueAt: DateTime(2026, 12, 20),
      note: '临时周转',
      syncToItems: false,
    );
    final record = LedgerLogic.createRecord(
      entry: entry,
      contacts: SampleData.contacts,
    );
    final records = [record, ...SampleData.records];
    final metrics = LedgerLogic.metricsFor(records);
    final contacts = LedgerLogic.recomputeContacts(
      contacts: SampleData.contacts,
      records: records,
    );

    expect(record.amount, '+¥500');
    expect(record.state, '待归还');
    expect(metrics.receivableCents, greaterThanOrEqualTo(50000));
    expect(
      contacts.firstWhere((contact) => contact.name == '老周').balance,
      contains('待收'),
    );
  });

  test('partial repayment keeps the record open with remaining balance', () {
    final entry = QuickEntryResult(
      quadrant: QuickQuadrant.lendCash,
      contactName: '老周',
      assetName: '',
      amountCents: 100000,
      settlementMode: SettlementMode.standard,
      occurredAt: DateTime(2026, 12, 4),
      dueAt: DateTime(2027, 1, 4),
      note: '',
      syncToItems: false,
    );
    final record = LedgerLogic.createRecord(
      entry: entry,
      contacts: SampleData.contacts,
    );
    final partial = LedgerLogic.applyPartialRepayment(record, 40000);

    expect(partial.isOpen, isTrue);
    expect(partial.state, '部分归还中');
    expect(LedgerLogic.remainingCents(partial), 60000);

    final settled = LedgerLogic.applyPartialRepayment(partial, 60000);
    expect(settled.isOpen, isFalse);
    expect(settled.state, '已结清');
  });

  test('same-day records receive unique ids and refresh overdue status', () {
    final occurredAt = DateTime(2026, 12, 7);
    final entry = QuickEntryResult(
      quadrant: QuickQuadrant.lendCash,
      contactName: '老周',
      assetName: '',
      amountCents: 50000,
      settlementMode: SettlementMode.standard,
      occurredAt: occurredAt,
      dueAt: DateTime(2026, 12, 8),
      note: '',
      syncToItems: false,
    );
    final first = LedgerLogic.createRecord(
      entry: entry,
      contacts: SampleData.contacts,
    );
    final second = LedgerLogic.createRecord(
      entry: entry,
      contacts: SampleData.contacts,
    );
    expect(first.id, isNot(second.id));

    final refreshed = LedgerLogic.refreshRecordStatus(
      first,
      now: DateTime(2026, 12, 10, 12),
    );
    expect(refreshed.meta, '借出 3 天');
    expect(refreshed.state, '逾期 2 天');
    expect(refreshed.tone, StatusTone.due);
  });

  test(
    'borrow duration uses calendar days and due date stays current all day',
    () {
      final record = BorrowRecord(
        id: 'same-day-due',
        direction: RecordDirection.out,
        kind: AssetKind.item,
        who: '林小满',
        relation: '死党',
        initial: '满',
        avatarIndex: 0,
        title: '相机',
        meta: '借出 0 天',
        amount: '¥100',
        state: '待归还',
        tone: StatusTone.info,
        occurredAt: DateTime(2026, 12, 7, 18),
        dueAt: DateTime(2026, 12, 7, 9),
      );

      final dueToday = LedgerLogic.refreshRecordStatus(
        record,
        now: DateTime(2026, 12, 7, 23, 59),
      );
      expect(dueToday.meta, '借出 0 天');
      expect(dueToday.state, '今天到期');
      expect(dueToday.tone, StatusTone.today);
      expect(LedgerLogic.overdueDaysFor(record, now: DateTime(2026, 12, 7)), 0);
      expect(
        LedgerLogic.remainingDaysFor(record, now: DateTime(2026, 12, 7)),
        0,
      );

      final nextDay = LedgerLogic.refreshRecordStatus(
        record,
        now: DateTime(2026, 12, 8, 0, 1),
      );
      expect(nextDay.meta, '借出 1 天');
      expect(nextDay.state, '逾期 1 天');
      expect(nextDay.tone, StatusTone.due);
    },
  );

  test('a record due tomorrow still has one remaining day', () {
    final record = BorrowRecord(
      id: 'due-tomorrow',
      direction: RecordDirection.out,
      kind: AssetKind.money,
      who: '老周',
      relation: '同事',
      initial: '周',
      avatarIndex: 1,
      title: '借款',
      meta: '借出 0 天',
      amount: '+¥500',
      state: '待归还',
      tone: StatusTone.info,
      occurredAt: DateTime(2026, 12, 7, 9),
      dueAt: DateTime(2026, 12, 8, 9),
    );

    final refreshed = LedgerLogic.refreshRecordStatus(
      record,
      now: DateTime(2026, 12, 7, 20),
    );
    expect(refreshed.state, '待归还');
    expect(refreshed.tone, StatusTone.info);
    expect(LedgerLogic.overdueDaysFor(record, now: DateTime(2026, 12, 7)), 0);
    expect(LedgerLogic.remainingDaysFor(record, now: DateTime(2026, 12, 7)), 1);
  });

  test('editing a record keeps its identity and recalculates money fields', () {
    final existing = SampleData.records[1];
    final edited = LedgerLogic.editRecord(
      existing: existing,
      entry: QuickEntryResult(
        quadrant: QuickQuadrant.lendCash,
        contactName: '老周',
        assetName: '',
        amountCents: 250000,
        settlementMode: SettlementMode.standard,
        occurredAt: DateTime(2026, 12, 5),
        dueAt: DateTime(2027, 1, 5),
        note: '改为两千五',
        syncToItems: false,
      ),
      contacts: SampleData.contacts,
    );

    expect(edited.id, existing.id);
    expect(edited.amountCents, 250000);
    expect(edited.remainingAmountCents, 250000);
    expect(edited.note, '改为两千五');
  });

  test('image paths survive record serialization', () {
    final record = SampleData.records.first.copyWith(
      imagePaths: const ['/tmp/item-a.jpg', '/tmp/item-b.jpg'],
      lendImagePaths: const ['/tmp/item-a.jpg'],
      returnImagePaths: const ['/tmp/item-b.jpg'],
      events: [
        RecordEvent(
          type: RecordEventType.reminded,
          at: DateTime(2026, 12, 7, 9, 30),
          detail: '已复制提醒话术',
        ),
      ],
    );
    final restored = BorrowRecord.fromJson(record.toJson());

    expect(restored.imagePaths, const ['/tmp/item-a.jpg', '/tmp/item-b.jpg']);
    expect(restored.lendImagePaths, const ['/tmp/item-a.jpg']);
    expect(restored.returnImagePaths, const ['/tmp/item-b.jpg']);
    expect(restored.events.single.type, RecordEventType.reminded);
    expect(restored.events.single.detail, '已复制提醒话术');
  });

  test('extending a due date appends a timeline event', () {
    final extended = LedgerLogic.extendDueDate(
      SampleData.records.first,
      DateTime(2027, 1, 31, 9),
      dateLabel: '2027-01-31',
    );

    expect(extended.dueAt, DateTime(2027, 1, 31, 9));
    expect(extended.events.last.type, RecordEventType.extended);
    expect(extended.events.last.detail, '续借至 2027-01-31');
  });

  test('settlement syncs an item back to the library', () {
    final item = LibraryItem(
      name: '测试相机',
      category: '数码',
      state: '漂流中',
      meta: '林小满 · 2 天',
      artIndex: 2,
    );
    final record = BorrowRecord(
      id: 'test-item',
      direction: RecordDirection.out,
      kind: AssetKind.item,
      who: '林小满',
      relation: '死党',
      initial: '满',
      avatarIndex: 0,
      title: '测试相机',
      meta: '借出 2 天',
      amount: '¥100',
      state: '待归还',
      tone: StatusTone.info,
      itemId: '测试相机',
    );

    final updated = LedgerLogic.syncItemOnSettlement(
      items: [item],
      record: record,
      type: SettlementType.returned,
    );
    expect(updated.single.state, '在库');
  });

  test('ledger snapshot survives a repository round trip', () async {
    final repository = LedgerRepository();
    final contacts = [
      SampleData.contacts.first.copyWith(avatarPath: '/tmp/contact-avatar.jpg'),
    ];
    final snapshot = LedgerSnapshot(
      records: SampleData.records,
      items: SampleData.items,
      contacts: contacts,
    );

    await repository.save(snapshot);
    final result = await repository.load();
    final restored = result.snapshot;

    expect(result.status, LedgerLoadStatus.loaded);
    expect(restored, isNotNull);
    expect(restored!.records.length, SampleData.records.length);
    expect(restored.records.first.title, SampleData.records.first.title);
    expect(restored.items.length, SampleData.items.length);
    expect(restored.contacts.single.avatarPath, '/tmp/contact-avatar.jpg');
  });

  test('amount parsing is exact and rejects invalid decimals', () {
    expect(LedgerLogic.parseAmountCents('0.1'), 10);
    expect(LedgerLogic.parseAmountCents('12.34'), 1234);
    expect(LedgerLogic.parseAmountCents('1,234.5'), 123450);
    expect(LedgerLogic.parseAmountCents('¥88'), 8800);
    expect(LedgerLogic.parseAmountCents('12.345'), isNull);
    expect(LedgerLogic.parseAmountCents('NaN'), isNull);
    expect(LedgerLogic.parseAmountCents(''), isNull);
  });

  test('corrupt primary ledger recovers the last valid backup', () async {
    final repository = LedgerRepository();
    final first = LedgerSnapshot(
      records: SampleData.records.take(1).toList(),
      items: SampleData.items,
      contacts: SampleData.contacts,
    );
    final second = LedgerSnapshot(
      records: SampleData.records.skip(1).take(1).toList(),
      items: SampleData.items,
      contacts: SampleData.contacts,
    );

    await repository.save(first);
    await repository.save(second);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('shjj.ledger.v1', '{broken');

    final result = await repository.load();
    expect(result.status, LedgerLoadStatus.recovered);
    expect(result.snapshot!.records.single.id, SampleData.records.first.id);
    expect(
      preferences.getString('shjj.ledger.v1.recovery'),
      contains('broken'),
    );
  });

  test('corrupt primary and backup preserve a recovery copy', () async {
    final repository = LedgerRepository();
    await repository.save(
      LedgerSnapshot(
        records: SampleData.records,
        items: SampleData.items,
        contacts: SampleData.contacts,
      ),
    );
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('shjj.ledger.v1', '{broken-primary');
    await preferences.setString('shjj.ledger.v1.backup', '{broken-backup');

    final result = await repository.load();
    expect(result.status, LedgerLoadStatus.corrupted);
    expect(result.recoverySaved, isTrue);
    expect(
      preferences.getString('shjj.ledger.v1.recovery'),
      contains('broken-backup'),
    );
  });
}
