import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shjj/data.dart';
import 'package:shjj/data/ledger_logic.dart';
import 'package:shjj/data/ledger_repository.dart';
import 'package:shjj/main.dart';
import 'package:shjj/models.dart';
import 'package:shjj/screens/detail_mine.dart';
import 'package:shjj/screens/home_quick.dart';
import 'package:shjj/screens/items_contacts.dart';
import 'package:shjj/services/app_services.dart';
import 'package:shjj/services/app_session.dart';
import 'package:shjj/services/api/api_settings.dart';
import 'package:shjj/services/api/api_client.dart';
import 'package:shjj/services/api/config_api.dart';
import 'package:shjj/services/guest_ledger_store.dart';
import 'package:shjj/services/protocol_service.dart';
import 'package:shjj/theme.dart';
import 'package:shjj/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppServices _testServices() => AppServices(
  requestCodeOverride: (_) async {},
  protocolOverride: (kind) async => kind == ProtocolKind.privacy
      ? '拾花借记当前采用本地优先的数据保存方式，你创建的物品、借还记录和联系人名称默认保存在本机。'
      : '使用拾花借记前，请确认你已阅读并同意平台注册协议。当前版本以游客和本地使用为主。',
  updateCheckOverride: () async => null,
);

AppServices _emptyProtocolServices() => AppServices(
  requestCodeOverride: (_) async {},
  protocolOverride: (_) async => '',
  updateCheckOverride: () async => null,
);

class _MemoryConfigApi extends ConfigApi {
  _MemoryConfigApi() : super(ApiClient());

  final values = <String, String>{};

  @override
  Future<dynamic> getUserConfig(String key) async => values[key];

  @override
  Future<dynamic> saveUserConfig(String key, String value) async {
    values[key] = value;
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'shjj.privacy.agreedVersion': ApiSettings.privacyAgreementVersion,
    });
  });

  testWidgets('first launch requires legal consent and opens both protocols', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('欢迎使用拾花借记'), findsOneWidget);
    expect(find.byKey(const ValueKey('accept-legal-consent')), findsOneWidget);

    await tester.tap(find.text('《隐私政策》'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('本地优先的数据保存方式'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('《平台注册协议》'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('当前版本以游客和本地使用为主'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const ValueKey('accept-legal-consent')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('手机号体验登录'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('shjj.privacy.agreedVersion'),
      ApiSettings.privacyAgreementVersion,
    );
  });

  testWidgets('guest can enter the ledger and browse main tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pump();

    expect(find.text('拾花借记'), findsOneWidget);
    expect(find.text('手机号体验登录'), findsOneWidget);

    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    expect(find.text('今天，有 2 段往来值得开口'), findsOneWidget);
    expect(find.text('拾花借记'), findsNothing);
    expect(find.text('¥320'), findsNothing);
    expect(find.text('+¥2,000'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-lent-summary')), findsOneWidget);
    expect(find.text('本月借出'), findsOneWidget);
    expect(find.text('累计借出'), findsOneWidget);

    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();
    expect(find.text('添加物品'), findsOneWidget);
    expect(find.byType(SelectionChip), findsNothing);
    expect(find.text('我的物品库'), findsOneWidget);
    expect(find.text('联系人'), findsNothing);

    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    expect(find.text('账号与安全'), findsOneWidget);
  });

  testWidgets('dark mode keeps the main pages renderable', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-switch-深色模式')),
    );
    await tester.tap(find.byKey(const ValueKey('settings-switch-深色模式')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.tap(find.text('首页').last);
    await tester.pumpAndSettle();
    expect(find.text('今日拾花'), findsOneWidget);

    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();
    expect(find.text('我的物品库'), findsOneWidget);
    await tester.tap(find.text('山茶文具店'));
    await tester.pumpAndSettle();
    expect(find.text('物品详情'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guest can create at most three item borrow records', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final items = List.generate(
      4,
      (index) => LibraryItem(
        name: '游客物品${index + 1}',
        category: '其他',
        state: '在库',
        meta: '可用',
        artIndex: index,
      ),
    );
    await GuestLedgerStore().save(
      LedgerSnapshot(
        records: const [],
        items: items,
        contacts: [SampleData.contacts.first],
      ),
    );

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    for (var index = 0; index < 3; index++) {
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contact-option-林小满')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('quick-item-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('item-option-游客物品${index + 1}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
    }
    expect(find.byType(RecordRow), findsNWidgets(3));

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contact-option-林小满')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-item-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-option-游客物品4')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.textContaining('游客最多记录 3 次物品借用'), findsOneWidget);
  });

  testWidgets('amounts are visible and quick entry is interactive', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    expect(find.text('老周的 +¥2,000'), findsOneWidget);
    expect(find.text('+¥2,000'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('智能识别'), findsNothing);
    expect(find.text('从物品库选择'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{2}:\d{2}')), findsNothing);
    expect(find.text('保存'), findsOneWidget);
    final contactLabel = tester.widget<Text>(find.text('往来对象'));
    final contactPlaceholder = tester.widget<Text>(find.text('请选择往来对象'));
    expect(
      contactPlaceholder.style!.fontSize,
      lessThanOrEqualTo(contactLabel.style!.fontSize!),
    );
    expect(
      tester.getTopLeft(find.text('请选择往来对象')).dx -
          tester.getTopRight(find.text('往来对象')).dx,
      greaterThanOrEqualTo(6),
    );
    final itemLabel = tester.widget<Text>(find.text('物品名称'));
    final itemPlaceholder = tester.widget<Text>(find.text('从物品库选择'));
    expect(
      itemPlaceholder.style!.fontSize,
      lessThanOrEqualTo(itemLabel.style!.fontSize!),
    );
    expect(
      tester.getTopLeft(find.text('从物品库选择')).dx -
          tester.getTopRight(find.text('物品名称')).dx,
      greaterThanOrEqualTo(6),
    );

    await tester.tap(find.byKey(const ValueKey('quick-kind-1')));
    await tester.pumpAndSettle();
    expect(find.text('借出金额'), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-amount')), findsOneWidget);
    final amountLabel = tester.widget<Text>(find.text('借出金额'));
    final amountField = tester.widget<TextField>(
      find.byKey(const ValueKey('quick-amount')),
    );
    expect(
      amountField.decoration!.hintStyle!.fontSize,
      lessThanOrEqualTo(amountLabel.style!.fontSize!),
    );
    expect(amountField.decoration!.border, InputBorder.none);
    expect(amountField.decoration!.enabledBorder, InputBorder.none);
    expect(amountField.decoration!.focusedBorder, InputBorder.none);
    await tester.enterText(find.byKey(const ValueKey('quick-amount')), '88');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quick-amount-clear')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quick-amount-clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quick-amount-clear')), findsNothing);
  });

  testWidgets('reminder action writes the generated copy to the clipboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? clipboardText;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboardText =
            (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('提醒').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('复制提醒话术'));
    await tester.pumpAndSettle();

    expect(clipboardText, isNotNull);
    expect(clipboardText, contains('林小满'));
    expect(clipboardText, contains('山茶文具店'));

    await tester.tap(find.byType(RecordRow).first);
    await tester.pumpAndSettle();
    expect(find.text('操作时间轴'), findsOneWidget);
    expect(find.text('发送提醒'), findsOneWidget);
    expect(find.text('已复制一次提醒话术'), findsOneWidget);
  });

  testWidgets('static section labels do not show a false action arrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SectionHeader(title: '借出记录', trailing: '全部'),
        ),
      ),
    );

    expect(find.text('全部'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('record row places the relationship before the person name', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RecordRow(record: SampleData.records.first, onTap: () {}),
        ),
      ),
    );

    expect(
      tester.getCenter(find.text('死党')).dx,
      lessThan(tester.getCenter(find.text('林小满')).dx),
    );
    expect(find.text('¥320'), findsNothing);
  });

  testWidgets('home record row uses contact avatars with a default icon', (
    tester,
  ) async {
    final contact = SampleData.contacts.first.copyWith(
      avatarPath: '/tmp/contact-avatar.jpg',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: RecordRow(
            record: SampleData.records.first,
            contact: contact,
            showContactAvatar: true,
            onTap: () {},
          ),
        ),
      ),
    );

    final avatar = tester.widget<AvatarBadge>(find.byType(AvatarBadge));
    expect(avatar.imagePath, contact.avatarPath);
    expect(avatar.fallbackIcon, Icons.person_outline_rounded);
    expect(find.text('物'), findsNothing);
  });

  testWidgets('contact row uses a fixed fallback avatar and relation first', (
    tester,
  ) async {
    final contact = SampleData.contacts.first.copyWith(
      subtitle: '已结清',
      balance: '已两清',
      tone: BalanceTone.muted,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ContactRow(contact: contact, borrowCount: 3, onTap: () {}),
        ),
      ),
    );

    expect(
      tester.getCenter(find.text('死党')).dx,
      lessThan(tester.getCenter(find.text('林小满')).dx),
    );
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
    expect(find.text('已结清'), findsNothing);
    expect(find.text('已两清'), findsNothing);
    expect(find.text('借过 3 次'), findsOneWidget);
  });

  testWidgets('relationship stamps use a distinct color for every relation', (
    tester,
  ) async {
    const relations = RelationStamp.relations;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Wrap(
            children: [
              for (final relation in relations)
                RelationStamp(
                  key: ValueKey('relation-$relation'),
                  relation: relation,
                ),
            ],
          ),
        ),
      ),
    );

    final colors = <Color>{};
    for (final relation in relations) {
      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(ValueKey('relation-$relation')),
              matching: find.byType(Container),
            )
            .first,
      );
      colors.add((container.decoration! as BoxDecoration).color!);
    }
    expect(colors.length, relations.length);
  });

  testWidgets('new contact relation choices use distinct colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ContactCreatePage(
          existingNames: const {},
          onBack: () {},
          onSave: (_) {},
        ),
      ),
    );

    final colors = <Color>{};
    for (final relation in RelationStamp.relations) {
      final material = tester.widget<Material>(
        find.byKey(ValueKey('contact-relation-$relation')),
      );
      colors.add(material.color!);
    }
    expect(colors.length, RelationStamp.relations.length);
  });

  testWidgets('human relationship card renders compact metrics and sections', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ContactMemo? addedMemo;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ContactDetailPage(
          contact: SampleData.contacts.first,
          records: SampleData.records,
          onBack: () {},
          onOpenRecord: (_) {},
          onAddMemo: (memo) => addedMemo = memo,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('人情名片'), findsOneWidget);
    expect(find.text('净资金差额'), findsNothing);
    final detailRelation = find.byKey(
      const ValueKey('contact-detail-relation'),
    );
    expect(
      tester.getCenter(detailRelation).dx,
      lessThan(tester.getCenter(find.text('林小满')).dx),
    );
    expect(find.text('借出物品'), findsOneWidget);
    expect(find.text('借出金钱'), findsOneWidget);
    expect(find.text('借入物品'), findsOneWidget);
    expect(find.text('借入金钱'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-lent-item-count')),
        matching: find.text('1 次'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-lent-money-count')),
        matching: find.text('0 次'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-borrowed-item-count')),
        matching: find.text('0 次'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-borrowed-money-count')),
        matching: find.text('0 次'),
      ),
      findsOneWidget,
    );
    expect(find.text('物品往来'), findsOneWidget);
    final openItemsHeader = find.byKey(
      const ValueKey('contact-item-records-header'),
    );
    expect(
      find.descendant(of: openItemsHeader, matching: find.textContaining('件')),
      findsNothing,
    );
    expect(
      find.descendant(
        of: openItemsHeader,
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNothing,
    );
    expect(find.text('人情备忘录'), findsOneWidget);
    expect(find.text('2025-10-12'), findsOneWidget);
    expect(find.text('2025-10-01'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-memo-header')),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNothing,
    );
    expect(find.text('往来流水'), findsNothing);
    expect(find.text('合并轧差 · 一键平账'), findsNothing);
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    expect(find.text('添加人情备忘'), findsOneWidget);
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    expect(find.text(today), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('memo-date-field')));
    await tester.pumpAndSettle();
    expect(find.text('选择备忘日期'), findsOneWidget);
    expect(find.byType(CalendarDatePicker), findsOneWidget);
    Navigator.of(tester.element(find.byType(CalendarDatePicker))).pop();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('memo-content-field')),
      '带了一盒茶叶',
    );
    await tester.tap(find.text('保存备忘'));
    await tester.pumpAndSettle();
    expect(addedMemo?.time, today);
    expect(addedMemo?.content, '带了一盒茶叶');
    expect(tester.takeException(), isNull);
  });

  testWidgets('contact card lists money records in both directions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    BorrowRecord? opened;
    final contact = SampleData.contacts[2];
    const lent = BorrowRecord(
      id: 'money-out',
      direction: RecordDirection.out,
      kind: AssetKind.money,
      who: '苏晚',
      relation: '同学',
      initial: '晚',
      avatarIndex: 2,
      title: '借款',
      meta: '借出 18 天',
      amount: '+¥2,000',
      state: '待归还',
      tone: StatusTone.info,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ContactDetailPage(
          contact: contact,
          records: [lent, SampleData.records[2]],
          onBack: () {},
          onOpenRecord: (record) => opened = record,
          onAddMemo: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('金钱往来'), findsOneWidget);
    expect(find.text('我借出'), findsOneWidget);
    expect(find.text('我借入'), findsOneWidget);
    expect(find.text('+¥2,000'), findsOneWidget);
    expect(find.text('−¥500'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('contact-money-record-money-out')),
    );
    await tester.pumpAndSettle();
    expect(opened?.id, 'money-out');
  });

  testWidgets('contact card lists settled item history with direction', (
    tester,
  ) async {
    final settled = SampleData.records.first.copyWith(
      id: 'returned-item',
      state: '已归还',
      tone: StatusTone.ok,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ContactDetailPage(
          contact: SampleData.contacts.first,
          records: [SampleData.records.first, settled],
          onBack: () {},
          onOpenRecord: (_) {},
          onAddMemo: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('物品往来'), findsOneWidget);
    expect(find.text('我借出'), findsNWidgets(2));
    final settledRow = find.byKey(
      const ValueKey('contact-item-record-returned-item'),
    );
    expect(settledRow, findsOneWidget);
    final settledState = find.descendant(
      of: settledRow,
      matching: find.text('已归还'),
    );
    final settledName = find.descendant(
      of: settledRow,
      matching: find.text('《山茶文具店》'),
    );
    expect(settledState, findsOneWidget);
    expect(settledName, findsOneWidget);
    expect(
      tester.getCenter(settledState).dx,
      lessThan(tester.getCenter(settledName).dx),
    );
  });

  testWidgets('secondary page title is horizontally centered', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DetailHeader(title: '物品详情', onBack: () {}),
        ),
      ),
    );

    expect((tester.getCenter(find.text('物品详情')).dx - 195).abs(), lessThan(.5));
  });

  testWidgets('home recent records are capped at eight', (tester) async {
    final records = List.generate(10, (index) {
      return SampleData.records[index % SampleData.records.length].copyWith(
        id: 'recent-$index',
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HomePage(
            records: records,
            contacts: SampleData.contacts,
            onQuickAdd: () {},
            onQuickAction: (_) {},
            filter: HomeFilter.all,
            onFilterChanged: (_) {},
            onOpenAllRecords: () {},
            onOpenRecord: (_) {},
            onOpenReminder: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RecordRow), findsNWidgets(8));
  });

  testWidgets('heart filter shows favor-only records created by quick entry', (
    tester,
  ) async {
    final record = LedgerLogic.createRecord(
      entry: QuickEntryResult(
        quadrant: QuickQuadrant.lendItem,
        contactName: SampleData.contacts.first.name,
        assetName: SampleData.items.first.name,
        amountCents: 0,
        settlementMode: SettlementMode.favorOnly,
        occurredAt: DateTime.now(),
        note: '',
        syncToItems: false,
      ),
      contacts: SampleData.contacts,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HomePage(
            records: [record],
            contacts: SampleData.contacts,
            onQuickAdd: () {},
            onQuickAction: (_) {},
            filter: HomeFilter.heart,
            onFilterChanged: (_) {},
            onOpenAllRecords: () {},
            onOpenRecord: (_) {},
            onOpenReminder: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(RecordRow), findsOneWidget);
    expect(find.textContaining(record.title), findsWidgets);
  });

  testWidgets('empty home shows the first-entry state', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var addRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: HomePage(
            records: const [],
            contacts: SampleData.contacts,
            onQuickAdd: () => addRequested = true,
            onQuickAction: (_) {},
            filter: HomeFilter.all,
            onFilterChanged: (_) {},
            onOpenAllRecords: () {},
            onOpenRecord: (_) {},
            onOpenReminder: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home-empty-state')), findsOneWidget);
    expect(find.text('今天没有要提醒的往来'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('empty-today-add')));
    expect(addRequested, isTrue);
    expect(find.text('这一页，等你写下第一段往来'), findsOneWidget);
    expect(find.byType(SelectionChip), findsNothing);
    expect(find.text('全部记录'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty item library guides the first item addition', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var addRequested = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ItemsPage(
            items: const [],
            records: const [],
            onOpenItem: (_) {},
            onAddItem: () => addRequested = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('items-empty-state')), findsOneWidget);
    expect(find.text('先收进第一件常用物品'), findsOneWidget);
    expect(find.byType(SearchField), findsNothing);
    expect(find.text('归档 0'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('add-first-item-button')));
    expect(addRequested, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all records action opens the full record page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('全部记录'));
    await tester.pumpAndSettle();

    expect(find.text('全部记录'), findsOneWidget);
    expect(find.byType(RecordRow), findsWidgets);
    expect((tester.getCenter(find.text('全部记录')).dx - 195).abs(), lessThan(.5));

    await tester.tap(find.byType(RecordRow).first);
    await tester.pumpAndSettle();
    expect(find.text('记录详情'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('全部记录'), findsOneWidget);
  });

  testWidgets('quick-entry selectors open as bottom sheets', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('请选择往来对象'), findsOneWidget);
    expect(find.text('林小满'), findsNothing);
    final now = DateTime.now();
    final dueAt = now.add(const Duration(days: 7));
    String fullDate(DateTime value) {
      final month = value.month.toString().padLeft(2, '0');
      final day = value.day.toString().padLeft(2, '0');
      return '${value.year}-$month-$day';
    }

    expect(find.text(fullDate(now)), findsOneWidget);
    expect(find.text(fullDate(dueAt)), findsOneWidget);
    final contactPickerRow = find.byKey(const ValueKey('quick-contact-picker'));
    expect(
      find.descendant(of: contactPickerRow, matching: find.byType(AvatarBadge)),
      findsNothing,
    );
    expect(
      find.descendant(
        of: contactPickerRow,
        matching: find.byIcon(Icons.person_outline_rounded),
      ),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
    await tester.pumpAndSettle();
    expect(find.text('选择往来对象'), findsOneWidget);
    expect(
      tester.getSize(find.byType(BottomSheet)).height,
      lessThan(844 * .72),
    );
    expect(find.text('选择已保存的联系人，也可以跳转新增'), findsNothing);
    expect(find.text('只能选择已保存的联系人'), findsNothing);
    await tester.tap(find.text('苏晚').last);
    await tester.pumpAndSettle();
    expect(find.text('苏晚'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('occurred-date-field')));
    await tester.pumpAndSettle();
    expect(find.text('选择往来日期'), findsOneWidget);
    expect(find.textContaining('年'), findsWidgets);
    expect(find.text('December'), findsNothing);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('due-date-field')));
    await tester.pumpAndSettle();
    expect(find.text('选择约定归还日期'), findsOneWidget);
    expect(
      tester.getSize(find.byType(BottomSheet)).height,
      lessThan(844 * .72),
    );
  });

  testWidgets(
    'quick entry supports item selection, saved contacts and due presets',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ShihuaLedgerApp());
      await tester.pump();
      await tester.tap(find.text('先随便逛逛 · 游客模式'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('quick-item-picker')));
      await tester.pumpAndSettle();
      expect(find.text('选择物品'), findsOneWidget);
      expect(find.text('我的物品库'), findsNothing);
      expect(find.text('数码'), findsNothing);
      expect(find.text('归还后可再次选择'), findsNothing);
      final unavailableItem = find.byKey(
        const ValueKey('item-unavailable-山茶文具店'),
      );
      final unavailableStatus = find.descendant(
        of: unavailableItem,
        matching: find.text('漂流中'),
      );
      final unavailableName = find.descendant(
        of: unavailableItem,
        matching: find.text('山茶文具店'),
      );
      final unavailableCount = find.descendant(
        of: unavailableItem,
        matching: find.text('借出 1 次'),
      );
      expect(unavailableStatus, findsOneWidget);
      expect(unavailableCount, findsOneWidget);
      expect(
        tester.getCenter(unavailableStatus).dx,
        lessThan(tester.getCenter(unavailableName).dx),
      );
      expect(
        tester.getCenter(unavailableCount).dx,
        greaterThan(tester.getCenter(unavailableName).dx),
      );
      expect(unavailableItem, findsOneWidget);
      expect(
        find.descendant(of: unavailableItem, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        tester.getTopLeft(unavailableItem).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(const ValueKey('item-option-富士卡片机'))).dy,
        ),
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('item-option-手冲咖啡壶')),
          matching: find.text('借出 4 次'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('item-option-富士卡片机')));
      await tester.pumpAndSettle();
      expect(find.text('富士卡片机'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
      await tester.pumpAndSettle();
      final contactRow = find.byKey(const ValueKey('contact-option-林小满'));
      final contactRelation = find.descendant(
        of: contactRow,
        matching: find.text('死党'),
      );
      final contactName = find.descendant(
        of: contactRow,
        matching: find.text('林小满'),
      );
      expect(
        find.descendant(
          of: contactRow,
          matching: find.byIcon(Icons.check_circle_rounded),
        ),
        findsNothing,
      );
      final firstSurface = tester.widget<Material>(contactRow);
      final otherSurface = tester.widget<Material>(
        find.byKey(const ValueKey('contact-option-苏晚')),
      );
      expect(firstSurface.color, Colors.transparent);
      expect(otherSurface.color, Colors.transparent);
      expect(
        tester.getCenter(contactRelation).dx,
        lessThan(tester.getCenter(contactName).dx),
      );
      expect(
        find.descendant(of: contactRow, matching: find.text('借过 1 次')),
        findsOneWidget,
      );
      expect(find.text('已结清'), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('contact-search-field')),
        '许知',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('contact-create-new')), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('contact-search-field')),
        '苏晚',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('contact-option-苏晚')));
      await tester.pumpAndSettle();
      expect(find.text('苏晚'), findsWidgets);

      await tester.tap(find.text('不设归还'));
      await tester.pumpAndSettle();
      expect(find.text('不设'), findsOneWidget);
      await tester.tap(find.text('7天'));
      await tester.pumpAndSettle();
      expect(find.text('不设'), findsNothing);

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('最近往来'), findsOneWidget);
    },
  );

  testWidgets('quick entry keeps save fixed and note always visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('备注'), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-note-field')), findsOneWidget);
    expect(find.text('补充信息'), findsNothing);

    final saveButton = find.text('保存');
    expect(saveButton, findsOneWidget);
    expect(tester.getRect(saveButton).bottom, lessThanOrEqualTo(844));

    await tester.ensureVisible(find.byKey(const ValueKey('quick-note-field')));
    expect(find.text('同步更新物品状态'), findsNothing);

    final dueLabels = ['7天', '30天', '本月底', '不设归还'];
    final dueCenters = [
      for (final label in dueLabels) tester.getCenter(find.text(label)),
    ];
    expect(dueCenters.map((center) => center.dy).toSet().length, 1);
    for (var index = 1; index < dueCenters.length; index++) {
      expect(dueCenters[index].dx, greaterThan(dueCenters[index - 1].dx));
    }

    await tester.tap(find.byKey(const ValueKey('quick-kind-1')));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const ValueKey('quick-amount'))).height,
      46,
    );
  });

  testWidgets('new contact from quick entry returns and is selected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contact-create-from-picker')));
    await tester.pumpAndSettle();

    expect(find.text('新增联系人'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(ContactCreatePage),
        matching: find.byType(LedgerSurface),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-contact-name')),
      '陈新',
    );
    await tester.tap(find.text('邻里'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('新增往来'), findsOneWidget);
    expect(find.text('陈新'), findsOneWidget);
  });

  testWidgets('item card opens detail and back returns to item library', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('山茶文具店'));
    await tester.pumpAndSettle();

    expect(find.text('物品详情'), findsOneWidget);
    expect(find.text('一笺借出'), findsOneWidget);
    expect(find.text('查看记录'), findsOneWidget);
    expect(find.text('提醒一下'), findsOneWidget);
    expect(
      tester.getCenter(find.text('查看记录')).dy,
      tester.getCenter(find.text('提醒一下')).dy,
    );
    expect(find.text('流转轨迹'), findsOneWidget);
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('书籍'), findsNothing);
    expect(find.text('漂流中'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    expect(find.text('物品详情'), findsNothing);
  });

  testWidgets('item detail edit opens a full page and updates the item', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('山茶文具店'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    expect(find.text('编辑物品'), findsOneWidget);
    expect(find.text('保存修改'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('new-item-name')), '测试相机');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();

    expect(find.text('物品详情'), findsOneWidget);
    expect(find.text('测试相机'), findsOneWidget);
    expect(find.text('一笺借出'), findsOneWidget);
    await tester.tap(find.text('查看记录'));
    await tester.pumpAndSettle();
    expect(find.text('记录详情'), findsOneWidget);
    expect(find.text('《测试相机》'), findsOneWidget);
  });

  testWidgets('item detail current loan uses contact avatar or fallback icon', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget buildPage(List<ContactRecord> contacts) {
      return MaterialApp(
        theme: AppTheme.light,
        home: ItemDetailPage(
          item: SampleData.items.first,
          records: [SampleData.records.first],
          contacts: contacts,
          onBack: () {},
          onOpenRecord: (_) {},
          onOpenReminder: (_) {},
          onEdit: () {},
          onDelete: () {},
        ),
      );
    }

    final contact = SampleData.contacts.first.copyWith(
      avatarPath: '/tmp/contact-avatar.jpg',
    );
    await tester.pumpWidget(buildPage([contact]));
    await tester.pumpAndSettle();
    final avatar = tester.widget<AvatarBadge>(
      find.byKey(const ValueKey('current-loan-avatar')),
    );
    expect(avatar.imagePath, '/tmp/contact-avatar.jpg');
    expect(avatar.fallbackIcon, Icons.person_outline_rounded);

    await tester.pumpWidget(buildPage(const []));
    await tester.pumpAndSettle();
    final fallback = tester.widget<AvatarBadge>(
      find.byKey(const ValueKey('current-loan-avatar')),
    );
    expect(fallback.imagePath, isNull);
    expect(fallback.fallbackIcon, Icons.person_outline_rounded);
  });

  testWidgets('item deletion asks for confirmation in a centered dialog', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('山茶文具店'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('删除「山茶文具店」？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('物品详情'), findsOneWidget);
  });

  testWidgets(
    'item detail shows the latest borrow date with year month and day',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ItemDetailPage(
            item: SampleData.items.first,
            records: [
              BorrowRecord(
                id: 'dated-item-record',
                direction: RecordDirection.out,
                kind: AssetKind.item,
                who: '林小满',
                relation: '死党',
                initial: '满',
                avatarIndex: 0,
                title: '山茶文具店',
                meta: '借出 10 天',
                amount: '',
                state: '待归还',
                tone: StatusTone.info,
                itemId: '山茶文具店',
                occurredAt: DateTime(2025, 12, 31),
              ),
            ],
            onBack: () {},
            onOpenRecord: (_) {},
            onOpenReminder: (_) {},
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      );

      expect(find.text('2025-12-31'), findsWidgets);
      expect(find.text('平均借出'), findsOneWidget);
      expect(find.text('10 天'), findsOneWidget);
    },
  );

  testWidgets(
    'item library shows status before the item name without category',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const ShihuaLedgerApp());
      await tester.pump();
      await tester.tap(find.text('先随便逛逛 · 游客模式'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('物品库').last);
      await tester.pumpAndSettle();

      final row = find.byKey(const ValueKey('item-row-山茶文具店'));
      final status = find.descendant(of: row, matching: find.text('漂流中'));
      final name = find.descendant(of: row, matching: find.text('山茶文具店'));

      expect(find.text('6 件'), findsNothing);
      expect(find.descendant(of: row, matching: find.text('书籍')), findsNothing);
      expect(find.text('估值 ¥1,200'), findsNothing);
      expect(find.text('借出过 0 次'), findsOneWidget);
      expect(find.text('借出过 4 次'), findsOneWidget);
      expect(tester.getCenter(status).dx, lessThan(tester.getCenter(name).dx));
    },
  );

  testWidgets('record can be deleted and restored with undo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RecordRow).first);
    await tester.pumpAndSettle();
    expect(find.text('记录详情'), findsOneWidget);
    expect(find.text('拾花 · 借出物品'), findsOneWidget);
    expect(find.text('以往往来'), findsOneWidget);
    expect(find.text('本页明细'), findsOneWidget);

    expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
    await tester.tap(find.byKey(const ValueKey('record-more-actions')));
    await tester.pumpAndSettle();
    expect(find.text('选择符合现实情况的处理方式'), findsNothing);
    expect(find.text('已归还/已结清'), findsOneWidget);
    expect(find.text('转赠/免除'), findsOneWidget);
    expect(find.text('编辑'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('删除这条记录？'), findsOneWidget);
    await tester.tap(find.text('删除').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('已删除「《山茶文具店》」'), findsOneWidget);
    expect(find.text('撤销'), findsOneWidget);
    await tester.tap(find.text('撤销'));
    await tester.pumpAndSettle();
    expect(find.text('《山茶文具店》'), findsWidgets);
  });

  testWidgets('record can be edited from its detail page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RecordRow).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('record-more-actions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();

    expect(find.text('编辑记录'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quick-item-picker')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('item-search-field')),
      '测试相机',
    );
    await tester.pumpAndSettle();
    expect(find.text('物品库里没有找到匹配物品'), findsOneWidget);
    expect(find.byKey(const ValueKey('item-create-new')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('item-search-field')),
      '手冲咖啡壶',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-option-手冲咖啡壶')));
    await tester.pumpAndSettle();
    expect(find.text('手冲咖啡壶'), findsWidgets);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('记录已更新'), findsOneWidget);
    expect(find.text('记录详情'), findsOneWidget);
  });

  testWidgets('record detail renders a large circular contact avatar', (
    tester,
  ) async {
    Widget buildPage(String? avatarPath) {
      return MaterialApp(
        theme: AppTheme.light,
        home: RecordDetailPage(
          record: SampleData.records.first,
          allRecords: SampleData.records,
          counterpartAvatarPath: avatarPath,
          onOpenRecord: (_) {},
          onBack: () {},
          onReminder: () {},
          onSettle: (_) {},
          onUpdateReturnDetails: (_, _) {},
          onEdit: () {},
          onDelete: () {},
        ),
      );
    }

    await tester.pumpWidget(buildPage('/tmp/contact-avatar.jpg'));
    await tester.pumpAndSettle();
    final contextAvatar = tester.widget<AvatarBadge>(
      find.descendant(
        of: find.byKey(const ValueKey('record-hero-avatar')),
        matching: find.byType(AvatarBadge),
      ),
    );
    expect(contextAvatar.size, 50);
    expect(contextAvatar.radius, 25);
    expect(contextAvatar.imagePath, '/tmp/contact-avatar.jpg');

    await tester.pumpWidget(buildPage(null));
    await tester.pumpAndSettle();
    final fallbackAvatar = tester.widget<AvatarBadge>(
      find.descendant(
        of: find.byKey(const ValueKey('record-hero-avatar')),
        matching: find.byType(AvatarBadge),
      ),
    );
    expect(fallbackAvatar.imagePath, isNull);
    expect(fallbackAvatar.fallbackIcon, Icons.person_outline_rounded);
    expect(tester.takeException(), isNull);
  });

  testWidgets('record detail falls back to the previous return photos', (
    tester,
  ) async {
    Widget buildPage(BorrowRecord record, List<BorrowRecord> records) {
      return MaterialApp(
        theme: AppTheme.light,
        home: RecordDetailPage(
          record: record,
          allRecords: records,
          counterpartAvatarPath: null,
          onOpenRecord: (_) {},
          onBack: () {},
          onReminder: () {},
          onSettle: (_) {},
          onUpdateReturnDetails: (_, _) {},
          onEdit: () {},
          onDelete: () {},
        ),
      );
    }

    final current = SampleData.records.first;
    final returned = current.copyWith(
      id: 'previous-return',
      state: '已归还',
      tone: StatusTone.ok,
      imagePaths: const ['/tmp/previous-return-photo.jpg'],
    );
    await tester.pumpWidget(buildPage(current, [current, returned]));
    await tester.pumpAndSettle();

    expect(find.text('借还照片'), findsOneWidget);
    expect(find.text('归还时'), findsOneWidget);
    expect(find.byKey(const ValueKey('return-photo-group')), findsOneWidget);

    final withOwnPhoto = current.copyWith(
      imagePaths: const ['/tmp/lend-photo.jpg'],
    );
    await tester.pumpWidget(buildPage(withOwnPhoto, [withOwnPhoto, returned]));
    await tester.pumpAndSettle();
    expect(find.text('借出时'), findsOneWidget);
    expect(find.text('归还时'), findsOneWidget);
  });

  testWidgets('record detail shows past records without duplicate identity', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    BorrowRecord? opened;
    const past = BorrowRecord(
      id: 'past-record',
      direction: RecordDirection.out,
      kind: AssetKind.money,
      who: '林小满',
      relation: '死党',
      initial: '满',
      avatarIndex: 0,
      title: '借款',
      meta: '借出 18 天',
      amount: '+¥2,000',
      state: '已结清',
      tone: StatusTone.ok,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RecordDetailPage(
          record: SampleData.records.first,
          allRecords: [SampleData.records.first, past],
          counterpartAvatarPath: null,
          onOpenRecord: (record) => opened = record,
          onBack: () {},
          onReminder: () {},
          onSettle: (_) {},
          onUpdateReturnDetails: (_, _) {},
          onEdit: () {},
          onDelete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('以往往来'), findsOneWidget);
    expect(find.text('1 笔'), findsOneWidget);
    final pastRow = find.byKey(const ValueKey('record-past-past-record'));
    expect(pastRow, findsOneWidget);
    expect(find.byType(RelationStamp), findsOneWidget);
    expect(find.text('林小满'), findsOneWidget);
    await tester.ensureVisible(pastRow);
    await tester.pumpAndSettle();
    await tester.tap(pastRow);
    await tester.pumpAndSettle();
    expect(opened?.id, 'past-record');
  });

  testWidgets('contact record navigation unwinds through each parent page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('mine-contacts-entry')),
    );
    await tester.tap(find.byKey(const ValueKey('mine-contacts-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contact-row-林小满')));
    await tester.pumpAndSettle();
    expect(find.text('人情名片'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('contact-item-record-sample-book')),
    );
    await tester.pumpAndSettle();
    expect(find.text('记录详情'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('人情名片'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('往来对象'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('本月小结'), findsOneWidget);
  });

  testWidgets('marking a record returned requires confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(RecordRow).first);
    await tester.pumpAndSettle();

    expect(find.text('体面提醒'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('record-mark-returned')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('确认已经归还？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('记录详情'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('record-mark-returned')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认归还'));
    await tester.pumpAndSettle();
    expect(find.text('归还照片与备注'), findsOneWidget);
    expect(find.byKey(const ValueKey('return-note-field')), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('return-note-field')),
      '完好归还，约在楼下咖啡店见面',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('复制摘要'), findsOneWidget);
    expect(find.text('体面提醒'), findsNothing);
    expect(find.text('完好归还，约在楼下咖啡店见面'), findsOneWidget);
  });

  testWidgets('new item action opens a page and saves to the library', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-item-button')));
    await tester.pumpAndSettle();
    expect(find.text('新增物品'), findsOneWidget);
    expect(find.text('保存物品'), findsOneWidget);
    expect(find.byKey(const ValueKey('item-visual-image-tab')), findsOneWidget);
    expect(find.byKey(const ValueKey('item-visual-icon-tab')), findsOneWidget);
    expect(find.byKey(const ValueKey('item-image-picker')), findsOneWidget);
    expect(find.text('点击上传物品图片'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('item-visual-icon-tab')));
    await tester.pumpAndSettle();
    expect(find.text('通用'), findsOneWidget);
    expect(
      find.byKey(ValueKey('item-art-option-${ItemArt.genericIndex}')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('item-art-option-3')));
    await tester.pumpAndSettle();
    final nameField = tester.widget<TextField>(
      find.byKey(const ValueKey('new-item-name')),
    );
    expect(nameField.autofocus, isFalse);
    final noteField = tester.widget<TextField>(
      find.byKey(const ValueKey('item-note-field')),
    );
    expect(noteField.decoration?.labelText, isNull);
    expect(noteField.decoration?.hintText, '例如：书架第二层，精装版');
    expect(find.text('位置或备注'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('item-note-field')));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.enterText(
      find.byKey(const ValueKey('new-item-name')),
      '测试投影仪',
    );
    await tester.tap(find.text('保存物品'));
    await tester.pumpAndSettle();

    expect(find.text('测试投影仪'), findsOneWidget);
    expect(find.text('新增物品'), findsNothing);
  });

  testWidgets('new item without an image uses the generic icon', (
    tester,
  ) async {
    LibraryItem? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ItemCreatePage(onBack: () {}, onSave: (item) => saved = item),
      ),
    );

    await tester.enterText(
      find.byKey(const ValueKey('new-item-name')),
      '通用图标物品',
    );
    await tester.tap(find.text('保存物品'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.imagePath, isNull);
    expect(saved!.artIndex, ItemArt.genericIndex);
  });

  testWidgets('contacts are created from the relationship book', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('mine-contacts-entry')),
    );
    await tester.tap(find.byKey(const ValueKey('mine-contacts-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('add-contact-button')), findsOneWidget);
    expect(find.text('搜索联系人、备注'), findsNothing);
    expect(find.text('待我还'), findsNothing);
    expect(find.text('物品在外'), findsNothing);
    expect(find.textContaining('物品在外'), findsNothing);
    expect(find.text('已结清'), findsNothing);
    expect(find.text('已两清'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('contact-row-林小满')),
        matching: find.text('借过 1 次'),
      ),
      findsOneWidget,
    );
    expect(
      (tester.getCenter(find.text('往来对象')).dy -
              tester.getCenter(find.text('新增联系人')).dy)
          .abs(),
      lessThan(1),
    );

    await tester.tap(find.byKey(const ValueKey('add-contact-button')));
    await tester.pumpAndSettle();
    expect(find.text('新增联系人'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(ContactCreatePage),
        matching: find.byType(LedgerSurface),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('contact-avatar-upload')), findsOneWidget);
    expect(find.text('联系人信息'), findsNothing);
    expect(find.text('关系簿 · 新联系人'), findsNothing);
    expect(find.text('保存后可直接选择'), findsNothing);
    expect(find.text('亲戚'), findsOneWidget);
    expect(find.text('伴侣'), findsOneWidget);
    expect(find.text('合作伙伴'), findsOneWidget);
    expect(find.text('发小'), findsOneWidget);
    expect(find.text('老师'), findsOneWidget);
    expect(find.text('书友'), findsOneWidget);
    expect(find.text('保存'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('new-contact-name')),
      '许知',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('往来对象'), findsOneWidget);
    expect(find.text('许知'), findsWidgets);
  });

  testWidgets('my page exposes account documents and logout', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    expect(find.text('导出对账单'), findsNothing);
    expect(find.text('资金流水'), findsNothing);
    expect(find.text('隐私锁'), findsNothing);
    expect(find.text('数据同步'), findsNothing);
    expect(find.text('本地备份'), findsNothing);
    expect(find.text('隐私政策'), findsOneWidget);
    expect(find.text('平台注册协议'), findsOneWidget);
    expect(find.text('注销账号'), findsOneWidget);
    expect(find.text('本机自动保存'), findsNothing);
    expect(find.textContaining('本地优先 · 离线可用'), findsNothing);
    expect(
      find.byKey(const ValueKey('profile-lent-item-times')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('profile-lent-item-count')),
      findsOneWidget,
    );
    expect(find.text('借出次数'), findsOneWidget);
    expect(find.text('借出件数'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('profile-outside-item-count')),
        matching: find.text('2 件'),
      ),
      findsOneWidget,
    );
    expect(find.text('人情'), findsNothing);
    expect(find.text('游客账本'), findsOneWidget);
    expect(find.byKey(const ValueKey('mine-avatar')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('mine-avatar')),
        matching: find.byIcon(Icons.person_outline_rounded),
      ),
      findsOneWidget,
    );
    expect(find.text('游客模式 · 72 小时临时保存'), findsNothing);
    expect(find.text('本月小结'), findsOneWidget);
    expect(find.byKey(const ValueKey('month-summary')), findsOneWidget);
    expect(find.text('新增、查看已保存的联系人'), findsNothing);
    expect(find.text('了解数据保存与使用方式'), findsNothing);
    expect(find.text('查看账号注册与使用规则'), findsNothing);
    expect(find.text('返回登录页，账本仍会保留'), findsNothing);
    expect(find.text('清除账号账本并退出账号'), findsNothing);
    expect(find.text('深墨与提亮青瓷的另一套账本'), findsNothing);
    await tester.ensureVisible(find.text('提醒偏好'));
    await tester.tap(find.text('提醒偏好'));
    await tester.pumpAndSettle();
    expect(find.text('当天提醒'), findsOneWidget);
    expect(find.text('提前 7 天'), findsOneWidget);
    await tester.tap(find.text('提前 3 天'));
    await tester.pumpAndSettle();
    expect(find.text('提前 3 天'), findsOneWidget);

    await tester.ensureVisible(find.text('隐私政策'));
    await tester.tap(find.text('隐私政策'));
    await tester.pumpAndSettle();
    expect(find.textContaining('本地优先的数据保存方式'), findsOneWidget);
    expect(find.text('数据与边界'), findsNothing);
    expect(find.text('登录后的账本数据会保存到你的账号。'), findsNothing);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('账号与安全'), findsOneWidget);

    await tester.ensureVisible(find.text('平台注册协议'));
    await tester.tap(find.text('平台注册协议'));
    await tester.pumpAndSettle();
    expect(find.text('使用约定'), findsNothing);
    expect(find.text('在使用拾花借记前，请了解当前版本的服务边界。'), findsNothing);
    expect(find.textContaining('当前版本以游客和本地使用为主'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('退出登录'));
    await tester.tap(find.text('退出登录'));
    await tester.pumpAndSettle();
    expect(find.text('退出登录？'), findsOneWidget);
    await tester.tap(find.text('退出登录').last);
    await tester.pumpAndSettle();
    expect(find.text('密码登录'), findsOneWidget);
  });

  testWidgets('logged-in profile data can be edited', (tester) async {
    String? savedName;
    String? savedAvatar;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileEditPage(
          displayName: '旧昵称',
          avatarUrl: null,
          phone: '13800138000',
          onBack: () {},
          onSave: (nickName, avatarPath) async {
            savedName = nickName;
            savedAvatar = avatarPath;
          },
        ),
      ),
    );

    expect(find.text('编辑个人资料'), findsOneWidget);
    expect(find.text('13800138000'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname-field')),
      '新昵称',
    );
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(savedName, '新昵称');
    expect(savedAvatar, isNull);
  });

  testWidgets('deleting the account clears local ledger data', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('注销账号'));
    await tester.tap(find.text('注销账号'));
    await tester.pumpAndSettle();
    expect(find.text('注销账号？'), findsOneWidget);
    await tester.tap(find.text('确认注销'));
    await tester.pumpAndSettle();

    expect(find.text('密码登录'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('shjj.ledger.v1'), isNull);
  });

  testWidgets('login page only offers password and verification code', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pump();

    expect(find.text('微信'), findsNothing);
    expect(find.text('Apple'), findsNothing);

    await tester.tap(find.text('手机号体验登录'));
    await tester.pumpAndSettle();

    expect(find.text('密码登录'), findsOneWidget);
    expect(find.text('验证码登录'), findsOneWidget);
    expect(find.text('登录'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsNothing);
    expect(find.text('+86'), findsNothing);
    expect(find.byTooltip('返回'), findsNothing);
    expect(find.text('PRIVATE LEDGER'), findsNothing);
    expect(find.text('我已阅读并同意'), findsOneWidget);
    expect(find.text('《隐私政策》'), findsOneWidget);
    expect(find.text('《平台注册协议》'), findsOneWidget);
    expect(find.text('用户协议'), findsNothing);
    expect(find.text('微信快捷登录'), findsNothing);
    expect(find.text('Apple 快捷登录'), findsNothing);
    expect(
      tester.getRect(find.text('先以游客身份进入')).bottom,
      lessThanOrEqualTo(800),
    );

    await tester.tap(find.text('《隐私政策》'));
    await tester.pumpAndSettle();
    expect(find.textContaining('本地优先的数据保存方式'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    final inputs = tester.widgetList<TextField>(find.byType(TextField));
    expect(
      inputs.every((input) => input.controller?.text.isEmpty ?? true),
      isTrue,
    );

    await tester.tap(find.byKey(const ValueKey('terms-checkbox')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('验证码登录'));
    await tester.pumpAndSettle();

    expect(find.text('获取验证码'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('password login applies the remote user profile', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final config = _MemoryConfigApi();
    final services = AppServices(
      configApi: config,
      loginOverride:
          ({
            required phone,
            required code,
            required password,
            required codeMode,
          }) async => LoginResult(
            token: 'test-token',
            phone: phone,
            user: const RemoteUserProfile(
              displayName: '花主',
              avatarUrl: null,
              raw: {},
            ),
          ),
      protocolOverride: (_) async => '测试协议正文',
      updateCheckOverride: () async => null,
    );

    await tester.pumpWidget(ShihuaLedgerApp(services: services));
    await tester.pump();
    await tester.tap(find.text('手机号体验登录'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('password-field')),
      'secret',
    );
    final phoneInputs = tester.widgetList<TextField>(find.byType(TextField));
    await tester.enterText(find.byType(TextField).first, '13800138000');
    expect(phoneInputs, isNotEmpty);
    await tester.tap(find.byKey(const ValueKey('terms-checkbox')));
    await tester.pump();
    await tester.ensureVisible(find.text('登录'));
    await tester.tap(find.text('登录'));
    await tester.pumpAndSettle();

    expect(find.text('今日拾花'), findsOneWidget);
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    expect(find.text('花主'), findsOneWidget);
    expect(find.text('已登录'), findsNothing);
    expect(find.text('游客账本'), findsNothing);
    expect(find.text('数据保存'), findsNothing);
    expect(find.text('检查更新'), findsNothing);
    expect(find.textContaining('已保存 ·'), findsNothing);
    expect(find.textContaining('云端'), findsNothing);
    expect(config.values['SHJJ_USER_DATA_V1_13800138000'], isNotNull);
  });

  testWidgets('logged-in user restores the local ledger while offline', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final phone = '13800138000';
    final localRecord = SampleData.records.first.copyWith(id: 'offline-record');
    SharedPreferences.setMockInitialValues({
      'shjj.privacy.agreedVersion': ApiSettings.privacyAgreementVersion,
      'shjj.auth.token': 'stored-token',
      'shjj.auth.phone': phone,
      'shjj.auth.user': jsonEncode(
        const RemoteUserProfile(
          displayName: '本地用户',
          avatarUrl: null,
          raw: {},
        ).toJson(),
      ),
      'shjj.ledger.v1.account.$phone': jsonEncode({
        'records': [localRecord.toJson()],
        'items': <Object>[],
        'contacts': <Object>[],
      }),
    });

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pumpAndSettle();

    expect(find.text(localRecord.title), findsOneWidget);
    expect(find.text('今日拾花'), findsOneWidget);
  });

  testWidgets('quick entry is blocked when the item library is empty', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final phone = '13800138000';
    SharedPreferences.setMockInitialValues({
      'shjj.privacy.agreedVersion': ApiSettings.privacyAgreementVersion,
      'shjj.auth.token': 'stored-token',
      'shjj.auth.phone': phone,
      'shjj.auth.user': jsonEncode(
        const RemoteUserProfile(
          displayName: '本地用户',
          avatarUrl: null,
          raw: {},
        ).toJson(),
      ),
      'shjj.ledger.v1.account.$phone': jsonEncode({
        'records': <Object>[],
        'items': <Object>[],
        'contacts': <Object>[],
      }),
    });

    await tester.pumpWidget(ShihuaLedgerApp(services: _testServices()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('记一笔'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('请先添加物品'), findsOneWidget);
    expect(find.text('新增往来前，请先到物品库添加至少一件物品。'), findsOneWidget);
    expect(find.text('新增往来'), findsNothing);

    await tester.tap(find.text('去新增物品'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('新增物品'), findsOneWidget);
  });

  testWidgets('legal pages only show an empty state without protocol data', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ShihuaLedgerApp(services: _emptyProtocolServices()),
    );
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('隐私政策'));
    await tester.tap(find.text('隐私政策'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('legal-empty-state')), findsOneWidget);
    expect(find.text('暂无数据'), findsOneWidget);
    expect(find.text('重试'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('平台注册协议'));
    await tester.tap(find.text('平台注册协议'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('legal-empty-state')), findsOneWidget);
    expect(find.text('暂无数据'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('quick entry supports larger accessibility text', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('保存'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick entry derives item images from cover or previous return', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final coverItem = SampleData.items.first.copyWith(
      imagePath: 'https://example.com/item-cover.jpg',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: QuickEntryPage(
          quadrant: QuickQuadrant.lendItem,
          contacts: SampleData.contacts,
          items: [coverItem],
          records: const [],
          onQuadrantChanged: (_) {},
          onClose: () {},
          onSave: (_) {},
          initialItemName: coverItem.name,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('物品影像'), findsOneWidget);
    expect(find.text('物品封面'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('quick-item-image-strip')),
      findsOneWidget,
    );
    expect(find.text('添加图片'), findsNothing);

    final fallbackItem = SampleData.items.first.copyWith(clearImage: true);
    final previousRecord = SampleData.records.first.copyWith(
      state: '已归还',
      imagePaths: const ['/tmp/previous-return.jpg'],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: QuickEntryPage(
          quadrant: QuickQuadrant.lendItem,
          contacts: SampleData.contacts,
          items: [fallbackItem],
          records: [previousRecord],
          onQuadrantChanged: (_) {},
          onClose: () {},
          onSave: (_) {},
          initialItemName: fallbackItem.name,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('上次归还'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('quick-item-image-strip')),
      findsOneWidget,
    );
    expect(find.text('添加图片'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'repeat entry prefills contact and amount without editing old record',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final template = SampleData.records[1];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: QuickEntryPage(
            quadrant: QuickQuadrant.lendCash,
            contacts: SampleData.contacts,
            items: SampleData.items,
            records: SampleData.records,
            onQuadrantChanged: (_) {},
            onClose: () {},
            onSave: (_) {},
            templateRecord: template,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('新增往来'), findsOneWidget);
      expect(find.text('老周'), findsOneWidget);
      final amountField = tester.widget<TextField>(
        find.byKey(const ValueKey('quick-amount')),
      );
      expect(amountField.controller?.text, '2,000');
    },
  );

  testWidgets('compact 360px layout stays free of render overflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();

    await tester.tap(find.text('物品库').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('guest ledger entry is cached during the three-day window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump();
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-kind-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('quick-contact-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('contact-option-林小满')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('quick-amount')), '77');

    final saveButton = find.text('保存');
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('+¥77'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(const ShihuaLedgerApp());
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('先随便逛逛 · 游客模式'));
    await tester.pumpAndSettle();

    expect(find.text('+¥77'), findsOneWidget);
  });
}
