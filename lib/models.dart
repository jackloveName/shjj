enum AppScreen {
  splash,
  login,
  shell,
  quick,
  itemDetail,
  itemCreate,
  recordDetail,
  allRecords,
  legalDocument,
  contacts,
  contactCreate,
  contactDetail,
  profileEdit,
}

enum MainTab { home, items, mine }

enum HomeFilter {
  all('全部'),
  out('我借出'),
  borrowed('我借入'),
  heart('记在心里');

  const HomeFilter(this.label);
  final String label;
}

enum RecordDirection { out, borrowed, heart }

enum AssetKind { item, money, human }

enum StatusTone { due, today, ok, info, quiet }

enum BalanceTone { positive, negative, muted }

enum QuickQuadrant {
  lendItem,
  borrowItem,
  lendCash,
  borrowCash;

  String get direction => this == lendItem || this == lendCash ? '借出' : '借入';
  String get kind => this == lendItem || this == borrowItem ? '物品' : '金钱';
  bool get isItem => kind == '物品';
}

enum SettlementMode { standard, favorOnly }

enum SettlementType { returned, offsetByFavor, gifted }

enum ReminderTone {
  banter('死党调侃版'),
  plain('普通朋友版'),
  soft('委婉借口版');

  const ReminderTone(this.label);
  final String label;
}

enum RecordEventType {
  created,
  reminded,
  edited,
  extended,
  partialReturn,
  returned,
  gifted,
}

class RecordEvent {
  const RecordEvent({required this.type, required this.at, this.detail = ''});

  final RecordEventType type;
  final DateTime at;
  final String detail;

  factory RecordEvent.fromJson(Map<String, dynamic> json) {
    return RecordEvent(
      type: RecordEventType.values.byName(
        json['type'] as String? ?? RecordEventType.created.name,
      ),
      at:
          DateTime.tryParse(json['at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      detail: json['detail'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'at': at.toIso8601String(),
    'detail': detail,
  };
}

class BorrowRecord {
  const BorrowRecord({
    required this.direction,
    required this.kind,
    required this.who,
    required this.relation,
    required this.initial,
    required this.avatarIndex,
    required this.title,
    required this.meta,
    required this.amount,
    required this.state,
    required this.tone,
    this.id = '',
    this.amountCents = 0,
    this.remainingAmountCents,
    this.settlementMode = SettlementMode.standard,
    this.note = '',
    this.occurredAt,
    this.dueAt,
    this.itemId,
    this.imagePaths = const [],
    this.lendImagePaths = const [],
    this.returnImagePaths = const [],
    this.events = const [],
    this.updatedAt,
  });

  final RecordDirection direction;
  final AssetKind kind;
  final String who;
  final String relation;
  final String initial;
  final int avatarIndex;
  final String title;
  final String meta;
  final String amount;
  final String state;
  final StatusTone tone;
  final String id;
  final int amountCents;
  final int? remainingAmountCents;
  final SettlementMode settlementMode;
  final String note;
  final DateTime? occurredAt;
  final DateTime? dueAt;
  final String? itemId;
  final List<String> imagePaths;
  final List<String> lendImagePaths;
  final List<String> returnImagePaths;
  final List<RecordEvent> events;
  final DateTime? updatedAt;

  bool get isOpen =>
      !const {'已归还', '已结清', '两清', '人情抵消', '已转赠', '已免除', '免算清'}.contains(state);

  BorrowRecord copyWith({
    String? id,
    String? title,
    String? meta,
    String? state,
    StatusTone? tone,
    String? amount,
    int? amountCents,
    int? remainingAmountCents,
    String? note,
    DateTime? dueAt,
    String? itemId,
    List<String>? imagePaths,
    List<String>? lendImagePaths,
    List<String>? returnImagePaths,
    List<RecordEvent>? events,
    DateTime? updatedAt,
  }) {
    return BorrowRecord(
      direction: direction,
      kind: kind,
      who: who,
      relation: relation,
      initial: initial,
      avatarIndex: avatarIndex,
      title: title ?? this.title,
      meta: meta ?? this.meta,
      amount: amount ?? this.amount,
      state: state ?? this.state,
      tone: tone ?? this.tone,
      id: id ?? this.id,
      amountCents: amountCents ?? this.amountCents,
      remainingAmountCents: remainingAmountCents ?? this.remainingAmountCents,
      settlementMode: settlementMode,
      note: note ?? this.note,
      occurredAt: occurredAt,
      dueAt: dueAt ?? this.dueAt,
      itemId: itemId ?? this.itemId,
      imagePaths: imagePaths ?? this.imagePaths,
      lendImagePaths: lendImagePaths ?? this.lendImagePaths,
      returnImagePaths: returnImagePaths ?? this.returnImagePaths,
      events: events ?? this.events,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory BorrowRecord.fromJson(Map<String, dynamic> json) {
    final imagePaths = (json['imagePaths'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final lendImagePaths =
        (json['lendImagePaths'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList();
    final returnImagePaths =
        (json['returnImagePaths'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList();
    final rawEvents = json['events'] as List<dynamic>? ?? const [];
    return BorrowRecord(
      id: json['id'] as String? ?? '',
      direction: RecordDirection.values.byName(
        json['direction'] as String? ?? RecordDirection.out.name,
      ),
      kind: AssetKind.values.byName(
        json['kind'] as String? ?? AssetKind.item.name,
      ),
      who: json['who'] as String? ?? '',
      relation: json['relation'] as String? ?? '朋友',
      initial: json['initial'] as String? ?? '',
      avatarIndex: json['avatarIndex'] as int? ?? 0,
      title: json['title'] as String? ?? '',
      meta: json['meta'] as String? ?? '',
      amount: json['amount'] as String? ?? '',
      state: json['state'] as String? ?? '待归还',
      tone: StatusTone.values.byName(
        json['tone'] as String? ?? StatusTone.info.name,
      ),
      amountCents: json['amountCents'] as int? ?? 0,
      remainingAmountCents: json['remainingAmountCents'] as int?,
      settlementMode: SettlementMode.values.byName(
        json['settlementMode'] as String? ?? SettlementMode.standard.name,
      ),
      note: json['note'] as String? ?? '',
      occurredAt: DateTime.tryParse(json['occurredAt'] as String? ?? ''),
      dueAt: DateTime.tryParse(json['dueAt'] as String? ?? ''),
      itemId: json['itemId'] as String?,
      imagePaths: imagePaths,
      lendImagePaths: lendImagePaths.isNotEmpty
          ? lendImagePaths
          : returnImagePaths.isEmpty
          ? imagePaths
          : const [],
      returnImagePaths: returnImagePaths,
      events: rawEvents
          .whereType<Map>()
          .map((item) => RecordEvent.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'direction': direction.name,
      'kind': kind.name,
      'who': who,
      'relation': relation,
      'initial': initial,
      'avatarIndex': avatarIndex,
      'title': title,
      'meta': meta,
      'amount': amount,
      'state': state,
      'tone': tone.name,
      'amountCents': amountCents,
      'remainingAmountCents': remainingAmountCents,
      'settlementMode': settlementMode.name,
      'note': note,
      'occurredAt': occurredAt?.toIso8601String(),
      'dueAt': dueAt?.toIso8601String(),
      'itemId': itemId,
      'imagePaths': imagePaths,
      'lendImagePaths': lendImagePaths,
      'returnImagePaths': returnImagePaths,
      'events': events.map((event) => event.toJson()).toList(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }
}

class LibraryItem {
  const LibraryItem({
    required this.name,
    required this.category,
    required this.state,
    required this.meta,
    required this.artIndex,
    this.imagePath,
    this.updatedAt,
  });

  final String name;
  final String category;
  final String state;
  final String meta;
  final int artIndex;
  final String? imagePath;
  final DateTime? updatedAt;

  bool get isLent => state == '漂流中';

  factory LibraryItem.fromJson(Map<String, dynamic> json) {
    return LibraryItem(
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '其他',
      state: json['state'] as String? ?? '在库',
      meta: json['meta'] as String? ?? '',
      artIndex: json['artIndex'] as int? ?? 0,
      imagePath: json['imagePath'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'category': category,
      'state': state,
      'meta': meta,
      'artIndex': artIndex,
      'imagePath': imagePath,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  LibraryItem copyWith({
    String? name,
    String? category,
    String? state,
    String? meta,
    int? artIndex,
    String? imagePath,
    bool clearImage = false,
    DateTime? updatedAt,
  }) {
    return LibraryItem(
      name: name ?? this.name,
      category: category ?? this.category,
      state: state ?? this.state,
      meta: meta ?? this.meta,
      artIndex: artIndex ?? this.artIndex,
      imagePath: clearImage ? null : imagePath ?? this.imagePath,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ContactMemo {
  const ContactMemo({required this.time, required this.content});

  final String time;
  final String content;

  factory ContactMemo.fromJson(Map<String, dynamic> json) {
    return ContactMemo(
      time: json['time'] as String? ?? '',
      content: json['content'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {'time': time, 'content': content};
}

class ContactRecord {
  const ContactRecord({
    required this.name,
    required this.relation,
    required this.initial,
    required this.avatarIndex,
    required this.subtitle,
    required this.balance,
    required this.tone,
    this.avatarPath,
    this.memos = const [],
    this.updatedAt,
  });

  final String name;
  final String relation;
  final String initial;
  final int avatarIndex;
  final String subtitle;
  final String balance;
  final BalanceTone tone;
  final String? avatarPath;
  final List<ContactMemo> memos;
  final DateTime? updatedAt;

  factory ContactRecord.fromJson(Map<String, dynamic> json) {
    return ContactRecord(
      name: json['name'] as String? ?? '',
      relation: json['relation'] as String? ?? '朋友',
      initial: json['initial'] as String? ?? '',
      avatarIndex: json['avatarIndex'] as int? ?? 0,
      subtitle: json['subtitle'] as String? ?? '',
      balance: json['balance'] as String? ?? '已两清',
      tone: BalanceTone.values.byName(
        json['tone'] as String? ?? BalanceTone.muted.name,
      ),
      avatarPath: json['avatarPath'] as String?,
      memos: (json['memos'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => ContactMemo.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'relation': relation,
      'initial': initial,
      'avatarIndex': avatarIndex,
      'subtitle': subtitle,
      'balance': balance,
      'tone': tone.name,
      'avatarPath': avatarPath,
      'memos': memos.map((memo) => memo.toJson()).toList(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  ContactRecord copyWith({
    String? subtitle,
    String? balance,
    BalanceTone? tone,
    String? avatarPath,
    List<ContactMemo>? memos,
    DateTime? updatedAt,
  }) {
    return ContactRecord(
      name: name,
      relation: relation,
      initial: initial,
      avatarIndex: avatarIndex,
      subtitle: subtitle ?? this.subtitle,
      balance: balance ?? this.balance,
      tone: tone ?? this.tone,
      avatarPath: avatarPath ?? this.avatarPath,
      memos: memos ?? this.memos,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class LentItem {
  const LentItem({
    required this.name,
    required this.detail,
    required this.state,
    required this.tone,
    required this.artIndex,
  });

  final String name;
  final String detail;
  final String state;
  final StatusTone tone;
  final int artIndex;
}

class FlowRecord {
  const FlowRecord({
    required this.badge,
    required this.avatarIndex,
    required this.title,
    required this.detail,
    required this.amount,
  });

  final String badge;
  final int avatarIndex;
  final String title;
  final String detail;
  final String amount;
}

class TimelineRecord {
  const TimelineRecord({
    required this.title,
    required this.detail,
    this.state = 0,
  });

  final String title;
  final String detail;
  final int state;
}

class QuickEntryResult {
  const QuickEntryResult({
    required this.quadrant,
    required this.contactName,
    required this.assetName,
    required this.amountCents,
    required this.settlementMode,
    required this.occurredAt,
    this.dueAt,
    required this.note,
    required this.syncToItems,
    this.imagePaths = const [],
  });

  final QuickQuadrant quadrant;
  final String contactName;
  final String assetName;
  final int amountCents;
  final SettlementMode settlementMode;
  final DateTime occurredAt;
  final DateTime? dueAt;
  final String note;
  final bool syncToItems;
  final List<String> imagePaths;
}
