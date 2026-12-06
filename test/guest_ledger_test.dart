import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shjj/data.dart';
import 'package:shjj/data/ledger_repository.dart';
import 'package:shjj/services/guest_ledger_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('guest ledger cache expires after three days', () async {
    var now = DateTime(2026, 12, 6, 10);
    final store = GuestLedgerStore(now: () => now);
    final snapshot = LedgerSnapshot(
      records: SampleData.records.take(1).toList(),
      items: SampleData.items.take(1).toList(),
      contacts: SampleData.contacts.take(1).toList(),
    );

    await store.save(snapshot);
    now = DateTime(2026, 12, 9, 9, 59);
    expect((await store.load())?.records.length, 1);

    now = DateTime(2026, 12, 9, 10);
    expect(await store.load(), isNull);
    expect(await store.load(), isNull);
  });

  test('guest cache can be cleared when login starts', () async {
    final store = GuestLedgerStore();
    await store.save(
      const LedgerSnapshot(records: [], items: [], contacts: []),
    );
    await store.clear();
    expect(await store.load(), isNull);
  });
}
