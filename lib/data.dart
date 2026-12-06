import 'models.dart';

abstract final class SampleData {
  static const netAmount = '2,420';
  static const receivable = '¥3,280';
  static const payable = '¥860';
  static const openCount = 6;
  static const outsideCount = 3;

  static const todos = <(String, String, bool)>[
    ('《山茶文具店》已逾期 2 天', '林小满 · 借走 32 天 · 约定 11-30 归还', false),
    ('老周的 ¥2,000 今天到期', '借出 18 天 · 还没说一声', true),
  ];

  static const records = <BorrowRecord>[
    BorrowRecord(
      id: 'sample-book',
      direction: RecordDirection.out,
      kind: AssetKind.item,
      who: '林小满',
      relation: '死党',
      initial: '满',
      avatarIndex: 0,
      title: '《山茶文具店》',
      meta: '借出 32 天',
      amount: '¥320',
      state: '逾期 2 天',
      tone: StatusTone.due,
      itemId: '山茶文具店',
    ),
    BorrowRecord(
      id: 'sample-zhou',
      direction: RecordDirection.out,
      kind: AssetKind.money,
      who: '老周',
      relation: '同事',
      initial: '周',
      avatarIndex: 1,
      title: '借款',
      meta: '借出 18 天',
      amount: '+¥2,000',
      state: '今天到期',
      tone: StatusTone.today,
    ),
    BorrowRecord(
      id: 'sample-su',
      direction: RecordDirection.borrowed,
      kind: AssetKind.money,
      who: '苏晚',
      relation: '同学',
      initial: '晚',
      avatarIndex: 2,
      title: '借款',
      meta: '借入 6 天',
      amount: '−¥500',
      state: '待归还',
      tone: StatusTone.info,
    ),
    BorrowRecord(
      id: 'sample-chen',
      direction: RecordDirection.out,
      kind: AssetKind.item,
      who: '陈屿',
      relation: '邻里',
      initial: '屿',
      avatarIndex: 5,
      title: '复古露营灯',
      meta: '借出 9 天',
      amount: '¥780',
      state: '漂流中',
      tone: StatusTone.quiet,
      itemId: '复古露营灯',
    ),
    BorrowRecord(
      id: 'sample-tang',
      direction: RecordDirection.heart,
      kind: AssetKind.human,
      who: '阿棠',
      relation: '家人',
      initial: '棠',
      avatarIndex: 3,
      title: '一杯手冲咖啡',
      meta: '记在心里',
      amount: '人情',
      state: '免算清',
      tone: StatusTone.ok,
    ),
  ];

  static const items = <LibraryItem>[
    LibraryItem(
      name: '山茶文具店',
      category: '书籍',
      state: '漂流中',
      meta: '林小满 · 32 天',
      artIndex: 0,
    ),
    LibraryItem(
      name: '复古露营灯',
      category: '户外',
      state: '漂流中',
      meta: '陈屿 · 9 天',
      artIndex: 1,
    ),
    LibraryItem(
      name: '富士卡片机',
      category: '数码',
      state: '在库',
      meta: '估值 ¥1,200',
      artIndex: 2,
    ),
    LibraryItem(
      name: '手冲咖啡壶',
      category: '家居',
      state: '在库',
      meta: '借出过 4 次',
      artIndex: 3,
    ),
    LibraryItem(
      name: '单人帐篷',
      category: '户外',
      state: '漂流中',
      meta: '苏晚 · 6 天',
      artIndex: 4,
    ),
    LibraryItem(
      name: '铸铁炖锅',
      category: '家居',
      state: '在库',
      meta: '借出过 2 次',
      artIndex: 5,
    ),
  ];

  static const contacts = <ContactRecord>[
    ContactRecord(
      name: '林小满',
      relation: '死党',
      initial: '满',
      avatarIndex: 0,
      subtitle: '1 件在外 · 人情往来 6 次',
      balance: '已两清',
      tone: BalanceTone.muted,
      memos: [
        ContactMemo(time: '2025-10-12', content: '生日 · 忌香菜 · 只喝浅烘手冲'),
        ContactMemo(time: '2025-10-01', content: '婚礼随礼 ¥800，回礼是一条手织围巾'),
      ],
    ),
    ContactRecord(
      name: '老周',
      relation: '同事',
      initial: '周',
      avatarIndex: 1,
      subtitle: '借款 1 笔 · 今天到期',
      balance: '待收 ¥2,000',
      tone: BalanceTone.positive,
    ),
    ContactRecord(
      name: '苏晚',
      relation: '同学',
      initial: '晚',
      avatarIndex: 2,
      subtitle: '1 件在外（单人帐篷）· 6 天',
      balance: '待还 ¥500',
      tone: BalanceTone.negative,
    ),
    ContactRecord(
      name: '陈屿',
      relation: '邻里',
      initial: '屿',
      avatarIndex: 5,
      subtitle: '露营灯在外 9 天 · 部分还款中',
      balance: '待收 ¥780',
      tone: BalanceTone.positive,
    ),
    ContactRecord(
      name: '阿棠',
      relation: '家人',
      initial: '棠',
      avatarIndex: 3,
      subtitle: '人情往来 3 次 · 免算清',
      balance: '记在心里',
      tone: BalanceTone.muted,
    ),
    ContactRecord(
      name: '许知遥',
      relation: '同学',
      initial: '遥',
      avatarIndex: 4,
      subtitle: '上次往来 · 3 个月前',
      balance: '已结清',
      tone: BalanceTone.muted,
    ),
  ];

  static const lentItems = <LentItem>[
    LentItem(
      name: '《山茶文具店》',
      detail: '借走 32 天 · 约定 11-30 归还',
      state: '逾期 2 天',
      tone: StatusTone.due,
      artIndex: 0,
    ),
    LentItem(
      name: '手织围巾',
      detail: '借走 96 天 · 未约定归还',
      state: '未还',
      tone: StatusTone.quiet,
      artIndex: 6,
    ),
  ];

  static const contactFlow = <FlowRecord>[
    FlowRecord(
      badge: '书',
      avatarIndex: 0,
      title: '借出《山茶文具店》',
      detail: '11-01 · 待归还',
      amount: '1 件',
    ),
    FlowRecord(
      badge: '餐',
      avatarIndex: 2,
      title: '她请了一顿火锅',
      detail: '10-28 · 人情抵消',
      amount: '−¥200',
    ),
    FlowRecord(
      badge: '借',
      avatarIndex: 1,
      title: '借入现金',
      detail: '09-15 · 已归还',
      amount: '¥200',
    ),
  ];

  static const timeline = <TimelineRecord>[
    TimelineRecord(title: '建档并借出', detail: '11-01 20:14 · 附照片 1 张', state: 1),
    TimelineRecord(title: '体面提醒 1 次（微信）', detail: '11-27 09:12 · 使用「死党调侃版」'),
    TimelineRecord(title: '已逾期，等待归还', detail: '12-02 00:00 · 系统标记', state: 2),
  ];

  static const reminderTexts = <ReminderTone, String>{
    ReminderTone.banter: '小满，那本《山茶文具店》是不是在你那儿扎根啦？我最近又想翻两页，看完记得给我捎回来，请你喝奶茶。',
    ReminderTone.plain: '小满，打扰啦～之前借你的《山茶文具店》方便这两天还我吗？不着急，看你时间安排就好，谢谢你呀。',
    ReminderTone.soft: '小满，我表妹最近在找《山茶文具店》，我说在你那儿放着呢～方便的话麻烦帮个忙捎回来，改天请你吃饭。',
  };
}
