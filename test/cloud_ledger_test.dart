import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shjj/data.dart';
import 'package:shjj/data/ledger_cloud_codec.dart';
import 'package:shjj/data/ledger_repository.dart';
import 'package:shjj/models.dart';
import 'package:shjj/services/api/api_client.dart';
import 'package:shjj/services/api/config_api.dart';
import 'package:shjj/services/ledger_cloud_store.dart';

class _FakeConfigApi extends ConfigApi {
  _FakeConfigApi() : super(ApiClient());

  dynamic value;
  String? savedKey;
  String? savedValue;

  @override
  Future<dynamic> getUserConfig(String key) async => value;

  @override
  Future<dynamic> saveUserConfig(String key, String value) async {
    savedKey = key;
    savedValue = value;
    this.value = value;
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('cloud snapshots preserve tombstones across encode and decode', () {
    final snapshot = LedgerSnapshot(
      records: SampleData.records,
      items: SampleData.items,
      contacts: SampleData.contacts,
      deleted: {
        'records': {'deleted-record': DateTime(2026, 12, 6)},
      },
    );

    final restored = LedgerCloudCodec.decode(LedgerCloudCodec.encode(snapshot));
    expect(restored.records.length, snapshot.records.length);
    expect(restored.deleted['records']?['deleted-record'], isNotNull);
  });

  test('library items preserve image and icon selection', () {
    final item = LibraryItem(
      name: '露营灯',
      category: '户外',
      state: '在库',
      meta: '储物柜',
      artIndex: 9,
      imagePath: 'https://example.com/item.jpg',
    );
    final restored = LedgerCloudCodec.decode(
      LedgerCloudCodec.encode(
        LedgerSnapshot(records: const [], items: [item], contacts: const []),
      ),
    );

    expect(restored.items.single.artIndex, 9);
    expect(restored.items.single.imagePath, 'https://example.com/item.jpg');
  });

  test('contact memos and update times survive a cloud round trip', () {
    final contact = SampleData.contacts.first.copyWith(
      memos: const [ContactMemo(time: '2026-12-07', content: '带了一盒茶叶')],
      updatedAt: DateTime(2026, 12, 7, 10),
    );
    final restored = LedgerCloudCodec.decode(
      LedgerCloudCodec.encode(
        LedgerSnapshot(records: const [], items: const [], contacts: [contact]),
      ),
    );

    expect(restored.contacts.single.memos.single.time, '2026-12-07');
    expect(restored.contacts.single.memos.single.content, '带了一盒茶叶');
    expect(restored.contacts.single.updatedAt, DateTime(2026, 12, 7, 10));
  });

  test('cloud merge keeps the newer version of each entity', () {
    final remoteRecord = SampleData.records.first.copyWith(
      id: 'shared',
      note: 'remote',
      updatedAt: DateTime(2026, 12, 7, 11),
    );
    final localRecord = remoteRecord.copyWith(
      note: 'local',
      updatedAt: DateTime(2026, 12, 7, 10),
    );
    final merged = LedgerCloudCodec.merge(
      LedgerSnapshot(
        records: [remoteRecord],
        items: const [],
        contacts: const [],
      ),
      LedgerSnapshot(
        records: [localRecord],
        items: const [],
        contacts: const [],
      ),
    );

    expect(merged.records.single.note, 'remote');
  });

  test('cloud merge keeps local edits and removes tombstoned entities', () {
    final remoteRecord = SampleData.records.first.copyWith(
      id: 'shared',
      note: 'remote',
    );
    final localRecord = remoteRecord.copyWith(note: 'local');
    final remote = LedgerSnapshot(
      records: [
        remoteRecord,
        SampleData.records[1].copyWith(id: 'remote-only'),
      ],
      items: SampleData.items,
      contacts: SampleData.contacts,
    );
    final local = LedgerSnapshot(
      records: [
        localRecord,
        SampleData.records[2].copyWith(id: 'local-only'),
      ],
      items: const [],
      contacts: const [],
      deleted: {
        'items': {
          for (final item in SampleData.items) item.name: DateTime.now(),
        },
      },
    );

    final merged = LedgerCloudCodec.merge(remote, local);
    expect(merged.records.map((item) => item.id), contains('remote-only'));
    expect(merged.records.map((item) => item.id), contains('local-only'));
    expect(
      merged.records.firstWhere((item) => item.id == 'shared').note,
      'local',
    );
    expect(merged.items, isEmpty);
  });

  test('cloud store uses an account-scoped config key', () async {
    final config = _FakeConfigApi();
    final store = LedgerCloudStore(config);
    final data = LedgerCloudCodec.encode(
      LedgerSnapshot(
        records: SampleData.records,
        items: SampleData.items,
        contacts: SampleData.contacts,
      ),
    );

    await store.save('13800138000', data);
    expect(config.savedKey, 'SHJJ_USER_DATA_V1_13800138000');
    final loaded = await store.load('13800138000');
    expect(loaded?['records'], isA<List>());
  });

  test(
    'local repository keeps guest and account data in separate scopes',
    () async {
      final repository = LedgerRepository();
      repository.useAccount('13800138000');
      await repository.save(
        LedgerSnapshot(
          records: [SampleData.records.first.copyWith(id: 'account-record')],
          items: const [],
          contacts: const [],
        ),
      );

      repository.useAccount(null);
      await repository.save(
        LedgerSnapshot(
          records: [SampleData.records[1].copyWith(id: 'guest-record')],
          items: const [],
          contacts: const [],
        ),
      );

      repository.useAccount('13800138000');
      final account = await repository.load();
      expect(account.snapshot?.records.single.id, 'account-record');

      repository.useAccount(null);
      final guest = await repository.load();
      expect(guest.snapshot?.records.single.id, 'guest-record');
    },
  );
}
