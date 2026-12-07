import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/ledger_logic.dart';
import '../models.dart';
import '../services/image_attachment_service.dart';
import '../services/reminder_preferences.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/ledger_photo_gallery.dart';

class RecordDetailPage extends StatefulWidget {
  const RecordDetailPage({
    super.key,
    required this.record,
    required this.allRecords,
    required this.counterpartAvatarPath,
    this.onRepeat,
    this.onExtend,
    required this.onOpenRecord,
    required this.onBack,
    required this.onReminder,
    required this.onSettle,
    required this.onUpdateReturnDetails,
    required this.onEdit,
    required this.onDelete,
  });

  final BorrowRecord record;
  final List<BorrowRecord> allRecords;
  final String? counterpartAvatarPath;
  final VoidCallback? onRepeat;
  final ValueChanged<DateTime>? onExtend;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final VoidCallback onBack;
  final VoidCallback onReminder;
  final ValueChanged<SettlementType> onSettle;
  final void Function(List<String> imagePaths, String note)
  onUpdateReturnDetails;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  State<RecordDetailPage> createState() => _RecordDetailPageState();
}

class _RecordDetailPageState extends State<RecordDetailPage> {
  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final settled = !record.isOpen;
    final direction = switch (record.direction) {
      RecordDirection.out => '借出',
      RecordDirection.borrowed => '借入',
      RecordDirection.heart => '人情',
    };
    final kind = switch (record.kind) {
      AssetKind.item => '物品',
      AssetKind.money => '金钱',
      AssetKind.human => '人情',
    };
    final occurredAt = LedgerLogic.effectiveOccurredAt(record);
    final pastRecords =
        widget.allRecords
            .where((item) => item.id != record.id && item.who == record.who)
            .toList()
          ..sort(
            (left, right) =>
                LedgerLogic.effectiveOccurredAt(right)
                    .compareTo(LedgerLogic.effectiveOccurredAt(left)),
          );
    final primaryLabel = settled
        ? '复制摘要'
        : record.direction == RecordDirection.borrowed
        ? '标记已归还'
        : record.tone == StatusTone.due || record.tone == StatusTone.today
        ? '体面提醒'
        : '提醒一下';
    final primaryAction = settled
        ? _copySummary
        : record.direction == RecordDirection.borrowed
        ? _confirmReturn
        : widget.onReminder;
    final primaryIcon = settled
        ? Icons.content_copy_rounded
        : record.direction == RecordDirection.borrowed
        ? Icons.task_alt_rounded
        : Icons.notifications_active_outlined;
    final photos = _photosFor(record);
    final timelineEvents = _timelineEventsFor(record);
    return LedgerScaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DetailHeader(title: '记录详情', onBack: widget.onBack),
                    _RecordHero(
                      record: record,
                      counterpartAvatarPath: widget.counterpartAvatarPath,
                      settled: settled,
                      direction: direction,
                      kind: kind,
                      dateLabel: _fullDate(occurredAt),
                    ),
                    const SizedBox(height: 16),
                    if (settled)
                      _SettledRecordSummary(
                        record: record,
                        occurredAt: occurredAt,
                      )
                    else
                      _BorrowingRuler(record: record, onReturn: _confirmReturn),
                    BrandSectionHeader(
                      title: '操作时间轴',
                      trailing: '${timelineEvents.length} 个节点',
                    ),
                    _RecordTimeline(events: timelineEvents),
                    const BrandSectionHeader(title: '本页明细'),
                    _RecordBreakdown(record: record),
                    BrandSectionHeader(
                      title: '以往往来',
                      trailing: pastRecords.isEmpty
                          ? null
                          : '${pastRecords.length} 笔',
                    ),
                    if (pastRecords.isEmpty)
                      const _EmptyPastRecords()
                    else
                      ...pastRecords.map(
                        (past) => _PastRecordRow(
                          record: past,
                          onTap: () => widget.onOpenRecord(past),
                        ),
                      ),
                    if (photos.lend.isNotEmpty ||
                        photos.returned.isNotEmpty) ...[
                      BrandSectionHeader(
                        title: '借还照片',
                        trailing:
                            photos.lend.isNotEmpty && photos.returned.isNotEmpty
                            ? '前后对比'
                            : null,
                      ),
                      _PhotoComparison(
                        lendPaths: photos.lend,
                        returnPaths: photos.returned,
                      ),
                    ],
                    const BrandSignoff(),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [context.paper2.withValues(alpha: 0), context.paper2],
                ),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: PrimaryButton(
                        label: primaryLabel,
                        icon: primaryIcon,
                        height: 50,
                        onTap: primaryAction,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RecordMoreButton(onTap: _showSettlementOptions),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _shortDate(DateTime value) {
    return '${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }

  String _fullDate(DateTime value) {
    return '${value.year}-${_shortDate(value)}';
  }

  ({List<String> lend, List<String> returned}) _photosFor(BorrowRecord record) {
    if (record.kind != AssetKind.item) {
      return (lend: const [], returned: const []);
    }
    var lend = record.lendImagePaths.take(9).toList();
    var returned = record.returnImagePaths.take(9).toList();
    if (lend.isEmpty &&
        record.returnImagePaths.isEmpty &&
        record.imagePaths.isNotEmpty &&
        record.isOpen) {
      lend = record.imagePaths.take(9).toList();
    }
    if (lend.isEmpty &&
        returned.isEmpty &&
        record.imagePaths.isNotEmpty &&
        !record.isOpen) {
      returned = record.imagePaths.take(9).toList();
    }
    final itemKey = _itemKey(record);
    if (itemKey.isEmpty) return (lend: lend, returned: returned);
    final related =
        widget.allRecords.where((item) {
          return item.id != record.id &&
              item.kind == AssetKind.item &&
              _itemKey(item) == itemKey;
        }).toList()..sort(
          (left, right) =>
              LedgerLogic.effectiveOccurredAt(right)
                  .compareTo(LedgerLogic.effectiveOccurredAt(left)),
        );
    if (lend.isEmpty) {
      for (final item in related) {
        final candidate = item.lendImagePaths.isNotEmpty
            ? item.lendImagePaths
            : item.isOpen
            ? item.imagePaths
            : const <String>[];
        if (candidate.isNotEmpty) {
          lend = candidate.take(9).toList();
          break;
        }
      }
    }
    if (returned.isEmpty) {
      for (final item in related.where((item) => !item.isOpen)) {
        final candidate = item.returnImagePaths.isNotEmpty
            ? item.returnImagePaths
            : item.imagePaths;
        if (candidate.isNotEmpty) {
          returned = candidate.take(9).toList();
          break;
        }
      }
    }
    return (lend: lend, returned: returned);
  }

  String _itemKey(BorrowRecord record) {
    final itemId = record.itemId?.trim() ?? '';
    if (itemId.isNotEmpty) return itemId;
    return record.title.replaceAll(RegExp(r'[《》]'), '').trim();
  }

  List<RecordEvent> _timelineEventsFor(BorrowRecord record) {
    final events = [...record.events];
    if (!events.any((event) => event.type == RecordEventType.created)) {
      final occurredAt = LedgerLogic.effectiveOccurredAt(record);
      events.add(
        RecordEvent(
          type: RecordEventType.created,
          at: record.occurredAt ?? occurredAt,
          detail:
              '${record.direction == RecordDirection.out
                  ? '借出'
                  : record.direction == RecordDirection.borrowed
                  ? '借入'
                  : '记录'}${record.kind == AssetKind.item ? record.title : '这笔往来'}',
        ),
      );
    }
    if (!record.isOpen &&
        !events.any(
          (event) =>
              event.type == RecordEventType.returned ||
              event.type == RecordEventType.gifted,
        )) {
      events.add(
        RecordEvent(
          type: record.state == '已转赠' || record.state == '已免除'
              ? RecordEventType.gifted
              : RecordEventType.returned,
          at: record.updatedAt ?? LedgerLogic.effectiveOccurredAt(record),
          detail: record.state,
        ),
      );
    }
    events.sort((left, right) => left.at.compareTo(right.at));
    return events;
  }

  Future<void> _copySummary() async {
    final record = widget.record;
    final text = '${record.title} · ${record.who} · ${record.state}';
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showNotice(context, '记录摘要已复制');
  }

  Future<bool> _confirmReturn() async {
    final record = widget.record;
    final confirmed = await showLedgerConfirmationDialog(
      context,
      title: '确认已经归还？',
      message: record.kind == AssetKind.item
          ? '确认后，「${record.title}」会标记为已归还，并同步更新物品状态。'
          : '确认后，这笔往来会标记为已结清。',
      confirmLabel: '确认归还',
    );
    if (!confirmed || !mounted) return false;
    widget.onSettle(SettlementType.returned);
    await _editReturnDetails();
    return true;
  }

  Future<void> _editReturnDetails() async {
    final result = await showModalBottomSheet<_ReturnDetailsResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => _ReturnDetailsSheet(record: widget.record),
    );
    if (result == null || !mounted) return;
    widget.onUpdateReturnDetails(result.imagePaths, result.note);
  }

  Future<void> _showSettlementOptions() async {
    final record = widget.record;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * .78,
          ),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: SingleChildScrollView(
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
                Text(
                  record.isOpen ? '如何处理这笔往来' : '管理这条记录',
                  style: AppTextStyles.serif(fontSize: 20, color: context.ink),
                ),
                const SizedBox(height: 12),
                _SettlementOption(
                  icon: Icons.check_circle_outline_rounded,
                  title: '已归还/已结清',
                  onTap: () => Navigator.pop(sheetContext, 'returned'),
                ),
                _SettlementOption(
                  icon: Icons.card_giftcard_rounded,
                  title: '转赠/免除',
                  onTap: () => Navigator.pop(sheetContext, 'gifted'),
                ),
                if (record.isOpen)
                  _SettlementOption(
                    icon: Icons.event_repeat_rounded,
                    title: '续借日期',
                    onTap: () => Navigator.pop(sheetContext, 'extend'),
                  ),
                _SettlementOption(
                  icon: Icons.repeat_rounded,
                  title: '再记一次',
                  onTap: () => Navigator.pop(sheetContext, 'repeat'),
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: context.line2),
                _SettlementOption(
                  icon: Icons.edit_note_rounded,
                  title: '编辑',
                  onTap: () => Navigator.pop(sheetContext, 'edit'),
                ),
                _SettlementOption(
                  icon: Icons.delete_outline_rounded,
                  title: '删除',
                  danger: true,
                  onTap: () => Navigator.pop(sheetContext, 'delete'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'repeat') {
      widget.onRepeat?.call();
      return;
    }
    if (action == 'extend') {
      await _extendDueDate();
      return;
    }
    if (action == 'edit') {
      widget.onEdit();
      return;
    }
    if (action == 'delete') {
      final confirmed = await showLedgerConfirmationDialog(
        context,
        title: '删除这条记录？',
        message: '删除后会同步更新往来余额与物品状态，你仍可在提示条中撤销。',
        confirmLabel: '删除',
        danger: true,
      );
      if (confirmed && mounted) widget.onDelete();
      return;
    }
    switch (action) {
      case 'returned':
        if (record.isOpen) {
          await _confirmReturn();
        } else {
          await _editReturnDetails();
        }
      case 'gifted':
        widget.onSettle(SettlementType.gifted);
    }
  }

  Future<void> _extendDueDate() async {
    final now = DateTime.now();
    final nextDue = widget.record.dueAt ?? now.add(const Duration(days: 7));
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => LedgerDatePickerSheet(
        title: '选择续借日期',
        initialDate: nextDue.isBefore(now) ? now : nextDue,
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: now.add(const Duration(days: 3650)),
      ),
    );
    if (selected == null || !mounted) return;
    widget.onExtend?.call(
      DateTime(selected.year, selected.month, selected.day, 9),
    );
  }
}

class _ReturnDetailsResult {
  const _ReturnDetailsResult({required this.imagePaths, required this.note});

  final List<String> imagePaths;
  final String note;
}

class _ReturnDetailsSheet extends StatefulWidget {
  const _ReturnDetailsSheet({required this.record});

  final BorrowRecord record;

  @override
  State<_ReturnDetailsSheet> createState() => _ReturnDetailsSheetState();
}

class _ReturnDetailsSheetState extends State<_ReturnDetailsSheet> {
  static const _maxImages = 9;

  late final TextEditingController _noteController;
  late final ImageAttachmentService _imageService;
  late final List<String> _imagePaths;
  final Set<String> _addedPaths = {};
  bool _picking = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.record.note);
    _imageService = ImageAttachmentService();
    final initialImages = widget.record.returnImagePaths.isNotEmpty
        ? widget.record.returnImagePaths
        : const <String>[];
    _imagePaths = List.of(initialImages.take(_maxImages));
  }

  @override
  void dispose() {
    _noteController.dispose();
    if (!_saved) {
      for (final path in _addedPaths) {
        File(path).delete().then<void>((_) {}, onError: (_, _) {});
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _maxImages - _imagePaths.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .88,
          ),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                child: Column(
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
                    const SizedBox(height: 17),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '归还照片与备注',
                            style: AppTextStyles.serif(
                              fontSize: 20,
                              color: context.ink,
                            ),
                          ),
                        ),
                        Text(
                          '${_imagePaths.length}/$_maxImages',
                          style: AppTextStyles.mono(
                            fontSize: 11,
                            color: context.ink4,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '归还时的照片',
                        style: AppTextStyles.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: context.ink3,
                          letterSpacing: .08,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemCount: _imagePaths.length + (remaining > 0 ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _imagePaths.length) {
                            return _ReturnPhotoAddTile(
                              picking: _picking,
                              onTap: _pickImages,
                            );
                          }
                          return _ReturnPhotoTile(
                            path: _imagePaths[index],
                            onRemove: () => _removeImage(index),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '归还备注',
                        style: AppTextStyles.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: context.ink3,
                          letterSpacing: .08,
                        ),
                      ),
                      const SizedBox(height: 9),
                      TextField(
                        key: const ValueKey('return-note-field'),
                        controller: _noteController,
                        minLines: 3,
                        maxLines: 5,
                        maxLength: 200,
                        textInputAction: TextInputAction.newline,
                        style: AppTextStyles.sans(
                          fontSize: 13.5,
                          color: context.ink,
                          height: 1.55,
                        ),
                        decoration: const InputDecoration(
                          hintText: '例如：完好归还，约在楼下咖啡店见面',
                          counterText: '',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                decoration: BoxDecoration(
                  color: context.card,
                  border: Border(top: BorderSide(color: context.line2)),
                ),
                child: SafeArea(
                  top: false,
                  child: PrimaryButton(label: '保存', height: 48, onTap: _save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickImages() async {
    if (_picking) return;
    final remaining = _maxImages - _imagePaths.length;
    if (remaining <= 0) {
      showNotice(context, '最多上传 9 张照片');
      return;
    }
    setState(() => _picking = true);
    try {
      final picked = await _imageService.pickImages(limit: remaining);
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _addedPaths.addAll(picked);
        _imagePaths.addAll(picked);
      });
    } catch (_) {
      if (mounted) showNotice(context, '无法读取图片，请检查相册权限');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removeImage(int index) {
    final path = _imagePaths.removeAt(index);
    if (_addedPaths.remove(path)) {
      File(path).delete().then<void>((_) {}, onError: (_, _) {});
    }
    setState(() {});
  }

  void _save() {
    _saved = true;
    Navigator.pop(
      context,
      _ReturnDetailsResult(
        imagePaths: List.unmodifiable(_imagePaths),
        note: _noteController.text.trim(),
      ),
    );
  }
}

class _ReturnPhotoAddTile extends StatelessWidget {
  const _ReturnPhotoAddTile({required this.picking, required this.onTap});

  final bool picking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('return-photo-add'),
      onTap: picking ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: context.paper2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.line2),
        ),
        child: Center(
          child: picking
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.jade,
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 24,
                      color: context.jade.withValues(alpha: .62),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '添加照片',
                      style: AppTextStyles.sans(
                        fontSize: 9.5,
                        color: context.ink3,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _ReturnPhotoTile extends StatelessWidget {
  const _ReturnPhotoTile({required this.path, required this.onRemove});

  final String path;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: ledgerImageProvider(path),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              color: context.card2,
              alignment: Alignment.center,
              child: Icon(
                Icons.broken_image_outlined,
                size: 22,
                color: context.ink4,
              ),
            ),
          ),
          Positioned(
            top: 5,
            right: 5,
            child: IconButton.filled(
              key: ValueKey('remove-return-photo-$path'),
              onPressed: onRemove,
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withValues(alpha: .58),
                minimumSize: const Size(28, 28),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(
                Icons.close_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettledRecordSummary extends StatelessWidget {
  const _SettledRecordSummary({required this.record, required this.occurredAt});

  final BorrowRecord record;
  final DateTime occurredAt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 12),
      decoration: BoxDecoration(
        color: context.jadeSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.jade.withValues(alpha: .18)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Transform.rotate(
                angle: -.055,
                child: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.cinnabar.withValues(alpha: .045),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: context.cinnabar.withValues(alpha: .62),
                    ),
                  ),
                  child: Text(
                    '拾',
                    style: AppTextStyles.serif(
                      fontSize: 18,
                      color: context.cinnabar,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '这一页已合上',
                      style: AppTextStyles.serif(
                        fontSize: 14,
                        color: context.ink2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '这段往来已结清，物件与心意各自归位',
                      style: AppTextStyles.sans(
                        fontSize: 9.5,
                        color: context.ink4,
                      ),
                    ),
                  ],
                ),
              ),
              StatusStamp(label: record.state, tone: StatusTone.ok),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 9),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.jade.withValues(alpha: .12)),
              ),
            ),
            child: Row(
              children: [
                _SettledDate(label: '借出日期', value: _dateLabel(occurredAt)),
                _SettledDate(
                  label: record.dueAt == null ? '结算状态' : '约定归还',
                  value: record.dueAt == null
                      ? '已结清'
                      : _dateLabel(record.dueAt!),
                  alignRight: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}

class _SettledDate extends StatelessWidget {
  const _SettledDate({
    required this.label,
    required this.value,
    this.alignRight = false,
  });

  final String label;
  final String value;
  final bool alignRight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: alignRight
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.sans(fontSize: 8.5, color: context.ink4),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: AppTextStyles.mono(fontSize: 10, color: context.ink2),
          ),
        ],
      ),
    );
  }
}

class _CircularContactAvatar extends StatelessWidget {
  const _CircularContactAvatar({
    super.key,
    required this.record,
    required this.avatarPath,
    required this.size,
  });

  final BorrowRecord record;
  final String? avatarPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final remote =
        avatarPath != null &&
        (avatarPath!.startsWith('http://') ||
            avatarPath!.startsWith('https://'));
    return AvatarBadge(
      label: record.initial,
      paletteIndex: record.avatarIndex,
      size: size,
      radius: size / 2,
      fontSize: size * .38,
      imagePath: remote ? null : avatarPath,
      imageUrl: remote ? avatarPath : null,
      fallbackIcon: Icons.person_outline_rounded,
    );
  }
}

class _RecordHero extends StatelessWidget {
  const _RecordHero({
    required this.record,
    required this.counterpartAvatarPath,
    required this.settled,
    required this.direction,
    required this.kind,
    required this.dateLabel,
  });

  final BorrowRecord record;
  final String? counterpartAvatarPath;
  final bool settled;
  final String direction;
  final String kind;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF30433A), Color(0xFF17221D), Color(0xFF24342C)],
        ),
        borderRadius: BorderRadius.circular(23),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .16),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: 18,
            child: Icon(
              Icons.local_florist_outlined,
              size: 126,
              color: Colors.white.withValues(alpha: .055),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .13),
                      ),
                    ),
                    child: Text(
                      '拾花 · $direction$kind',
                      style: AppTextStyles.serif(
                        fontSize: 9.5,
                        color: const Color(0xD9F1EEE2),
                      ),
                    ),
                  ),
                  const Spacer(),
                  StatusStamp(
                    label: settled ? '已结清' : record.state,
                    tone: settled ? StatusTone.ok : record.tone,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                record.title,
                style: AppTextStyles.serif(
                  fontSize: 26,
                  color: const Color(0xFFF1EEE2),
                  height: 1.25,
                  letterSpacing: .03,
                ),
              ),
              if (record.kind == AssetKind.money) ...[
                const SizedBox(height: 4),
                Text(
                  record.amount,
                  style: AppTextStyles.mono(
                    fontSize: 30,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF78CEB4),
                    letterSpacing: -.5,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.only(top: 11),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.white.withValues(alpha: .12)),
                  ),
                ),
                child: Row(
                  children: [
                    _CircularContactAvatar(
                      key: const ValueKey('record-hero-avatar'),
                      record: record,
                      avatarPath: counterpartAvatarPath,
                      size: 50,
                    ),
                    const SizedBox(width: 10),
                    RelationStamp(relation: record.relation),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        record.who,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFF1EEE2),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          switch (direction) {
                            '借出' => '借给',
                            '借入' => '借自',
                            _ => '记于',
                          },
                          style: AppTextStyles.sans(
                            fontSize: 8,
                            color: const Color(0x75F1EEE2),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateLabel,
                          style: AppTextStyles.mono(
                            fontSize: 9.5,
                            color: const Color(0xAAF1EEE2),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecordTimeline extends StatelessWidget {
  const _RecordTimeline({required this.events});

  final List<RecordEvent> events;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: [
          for (var index = 0; index < events.length; index++)
            _TimelineEventTile(
              event: events[index],
              last: index == events.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TimelineEventTile extends StatelessWidget {
  const _TimelineEventTile({required this.event, required this.last});

  final RecordEvent event;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (event.type) {
      RecordEventType.created => (
        Icons.add_circle_outline_rounded,
        context.jade,
        '建立往来',
      ),
      RecordEventType.reminded => (
        Icons.notifications_active_outlined,
        context.gamboge,
        '发送提醒',
      ),
      RecordEventType.edited => (
        Icons.edit_note_rounded,
        context.indigo,
        '更新记录',
      ),
      RecordEventType.extended => (
        Icons.event_repeat_rounded,
        context.indigo,
        '续借',
      ),
      RecordEventType.partialReturn => (
        Icons.payments_outlined,
        context.jade,
        '部分归还',
      ),
      RecordEventType.returned => (
        Icons.task_alt_rounded,
        context.jade,
        '完成归还',
      ),
      RecordEventType.gifted => (
        Icons.card_giftcard_rounded,
        context.cinnabar,
        '转赠或免除',
      ),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 25,
                  height: 25,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 13, color: color),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: context.line2,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: context.ink2,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _eventTime(event.at),
                        style: AppTextStyles.mono(
                          fontSize: 9,
                          color: context.ink4,
                        ),
                      ),
                    ],
                  ),
                  if (event.detail.trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      event.detail,
                      style: AppTextStyles.sans(
                        fontSize: 10.5,
                        color: context.ink3,
                        height: 1.55,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _eventTime(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$month-$day $hour:$minute';
  }
}

class _PhotoComparison extends StatelessWidget {
  const _PhotoComparison({required this.lendPaths, required this.returnPaths});

  final List<String> lendPaths;
  final List<String> returnPaths;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: [
          if (lendPaths.isNotEmpty)
            _PhotoGroup(
              key: const ValueKey('lend-photo-group'),
              label: '借出时',
              icon: Icons.north_east_rounded,
              paths: lendPaths,
              accent: context.jade,
            ),
          if (lendPaths.isNotEmpty && returnPaths.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: context.line2),
            ),
          if (returnPaths.isNotEmpty)
            _PhotoGroup(
              key: const ValueKey('return-photo-group'),
              label: '归还时',
              icon: Icons.south_west_rounded,
              paths: returnPaths,
              accent: context.gamboge,
            ),
        ],
      ),
    );
  }
}

class _PhotoGroup extends StatelessWidget {
  const _PhotoGroup({
    super.key,
    required this.label,
    required this.icon,
    required this.paths,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final List<String> paths;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: .1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 13, color: accent),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.ink2,
              ),
            ),
            const Spacer(),
            Text(
              '${paths.length} 张',
              style: AppTextStyles.mono(fontSize: 9.5, color: context.ink4),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LedgerPhotoStrip(paths: paths, height: 104, tileWidth: 104),
      ],
    );
  }
}

class _EmptyPastRecords extends StatelessWidget {
  const _EmptyPastRecords();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 16),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line2),
      ),
      child: Row(
        children: [
          Icon(
            Icons.history_rounded,
            size: 18,
            color: context.jade.withValues(alpha: .55),
          ),
          const SizedBox(width: 9),
          Text(
            '这是你们的第一笔往来',
            style: AppTextStyles.sans(fontSize: 11.5, color: context.ink3),
          ),
        ],
      ),
    );
  }
}

class _PastRecordRow extends StatelessWidget {
  const _PastRecordRow({required this.record, required this.onTap});

  final BorrowRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outgoing = record.direction == RecordDirection.out;
    final accent = outgoing ? context.jade : context.gamboge;
    final occurredAt = LedgerLogic.effectiveOccurredAt(record);
    final date =
        '${occurredAt.month.toString().padLeft(2, '0')}-${occurredAt.day.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: ValueKey('record-past-${record.id}'),
        color: context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    outgoing
                        ? Icons.north_east_rounded
                        : Icons.south_west_rounded,
                    size: 18,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            outgoing ? '我借出' : '我借入',
                            style: AppTextStyles.sans(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            date,
                            style: AppTextStyles.mono(
                              fontSize: 9.5,
                              color: context.ink4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        record.title.isEmpty ? '借款' : record.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      StatusStamp(label: record.state, tone: record.tone),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (record.amount.trim().isNotEmpty)
                      Text(
                        record.amount,
                        style: AppTextStyles.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: context.ink4,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordBreakdown extends StatelessWidget {
  const _RecordBreakdown({required this.record});

  final BorrowRecord record;

  @override
  Widget build(BuildContext context) {
    final settlementLabel = record.settlementMode == SettlementMode.standard
        ? '正常计入 · 到期提醒'
        : '记在心里 · 不催不计账';
    final rows = <(String, String)>[];
    if (record.kind == AssetKind.money) {
      final total = LedgerLogic.effectiveAmountCents(record);
      final remaining = LedgerLogic.remainingCents(record);
      final returned = total > remaining ? total - remaining : 0;
      rows.addAll([
        ('原始金额', '¥${LedgerLogic.formatCents(total)}'),
        ('已归还', '¥${LedgerLogic.formatCents(returned)}'),
        ('待归还', '¥${LedgerLogic.formatCents(remaining)}'),
      ]);
    } else {
      rows.add(('关联事项', record.itemId ?? record.title));
      if (record.imagePaths.isNotEmpty) {
        rows.add(('物品照片', '${record.imagePaths.length} 张'));
      }
    }
    rows.addAll([
      ('人情分寸', settlementLabel),
      ('备注', record.note.isEmpty ? '暂无备注' : record.note),
    ]);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: List.generate(rows.length, (index) {
          final row = rows[index];
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: index == rows.length - 1
                ? null
                : BoxDecoration(
                    border: Border(bottom: BorderSide(color: context.line2)),
                  ),
            child: Row(
              children: [
                Text(
                  row.$1,
                  style: AppTextStyles.sans(
                    fontSize: 11.5,
                    color: context.ink3,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    row.$2,
                    textAlign: TextAlign.right,
                    style: AppTextStyles.sans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: context.ink,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _SettlementOption extends StatelessWidget {
  const _SettlementOption({
    required this.icon,
    required this.title,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: danger ? context.cinnabarSoft : context.jadeSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 19,
                color: danger ? context.cinnabar : context.jade,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: AppTextStyles.sans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: danger ? context.cinnabar : context.ink,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: context.ink4),
          ],
        ),
      ),
    );
  }
}

class _BorrowingRuler extends StatelessWidget {
  const _BorrowingRuler({required this.record, required this.onReturn});

  final BorrowRecord record;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final occurredAt = LedgerLogic.effectiveOccurredAt(record);
    final dueAt = record.dueAt;
    final elapsedDays = LedgerLogic.elapsedDaysFor(record);
    final overdueDays = LedgerLogic.overdueDaysFor(record);
    final remainingDays = LedgerLogic.remainingDaysFor(record);
    final progressLabel = switch ((record.direction, record.kind)) {
      (RecordDirection.out, AssetKind.item) => '拾回进度',
      (RecordDirection.borrowed, AssetKind.item) => '归还进度',
      (RecordDirection.out, AssetKind.money) => '收账进度',
      (RecordDirection.borrowed, AssetKind.money) => '还款进度',
      _ => '心意留痕',
    };
    final actionLabel = switch (record.direction) {
      RecordDirection.out => '借出',
      RecordDirection.borrowed => '借入',
      RecordDirection.heart => '记下',
    };
    final elapsedLabel = switch (record.direction) {
      RecordDirection.out => '已借出',
      RecordDirection.borrowed => '已借入',
      RecordDirection.heart => '已记录',
    };
    final accent = overdueDays > 0
        ? context.cinnabar
        : remainingDays == 0
        ? context.gamboge
        : context.jade;
    final status = dueAt == null
        ? '$elapsedLabel $elapsedDays 天'
        : overdueDays > 0
        ? '已逾期 $overdueDays 天'
        : remainingDays == 0
        ? '今天到期'
        : '还剩 $remainingDays 天';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                progressLabel,
                style: AppTextStyles.sans(
                  fontSize: 11,
                  color: context.ink3,
                  letterSpacing: .1,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accent.withValues(alpha: .2)),
                ),
                child: Text(
                  status,
                  style: AppTextStyles.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _MilestoneRow(
            label: actionLabel,
            value: _fullDate(occurredAt),
            dotColor: context.jade,
          ),
          _MilestoneConnector(color: context.jade.withValues(alpha: .5)),
          _MilestoneRow(
            label: '今天',
            value: _fullDate(now),
            dotColor: accent,
            active: true,
          ),
          _MilestoneConnector(
            color: dueAt == null
                ? context.line
                : overdueDays > 0
                ? context.cinnabar.withValues(alpha: .4)
                : context.line,
          ),
          _MilestoneRow(
            label: dueAt == null ? '归还日期' : '约定归还',
            value: dueAt == null ? '未设置' : _fullDate(dueAt),
            dotColor: dueAt == null ? context.card : accent,
            outlineColor: dueAt == null ? context.ink4 : null,
            trailing: dueAt == null
                ? '持续记录中'
                : overdueDays > 0
                ? '已逾期 $overdueDays 天'
                : remainingDays == 0
                ? '今天到期'
                : '还剩 $remainingDays 天',
            trailingColor: dueAt == null ? context.ink4 : accent,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '归还后再合上这一页',
                  style: AppTextStyles.sans(fontSize: 9.5, color: context.ink4),
                ),
              ),
              TextButton(
                key: const ValueKey('record-mark-returned'),
                onPressed: onReturn,
                style: TextButton.styleFrom(
                  foregroundColor: context.jade,
                  backgroundColor: context.jadeSoft,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: context.jade.withValues(alpha: .18),
                    ),
                  ),
                  textStyle: AppTextStyles.sans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.task_alt_rounded, size: 15),
                    SizedBox(width: 5),
                    Text('标记已归还'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _fullDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.label,
    required this.value,
    required this.dotColor,
    this.active = false,
    this.outlineColor,
    this.trailing,
    this.trailingColor,
  });

  final String label;
  final String value;
  final Color dotColor;
  final bool active;
  final Color? outlineColor;
  final String? trailing;
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 22,
          child: Center(
            child: Container(
              width: active ? 12 : 9,
              height: active ? 12 : 9,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: outlineColor ?? context.card,
                  width: active ? 2.5 : 2,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: dotColor.withValues(alpha: .2),
                          blurRadius: 0,
                          spreadRadius: 4,
                        ),
                      ]
                    : null,
              ),
              child: active
                  ? Icon(Icons.local_florist, size: 7, color: context.card)
                  : null,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTextStyles.sans(
                  fontSize: 9,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? context.ink : context.ink3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTextStyles.mono(fontSize: 10, color: context.ink2),
              ),
            ],
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: AppTextStyles.sans(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: trailingColor ?? context.ink3,
            ),
          ),
      ],
    );
  }
}

class _MilestoneConnector extends StatelessWidget {
  const _MilestoneConnector({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10.5),
      child: Container(width: 1, height: 20, color: color),
    );
  }
}

class _RecordMoreButton extends StatelessWidget {
  const _RecordMoreButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '更多操作',
      child: Semantics(
        button: true,
        label: '更多操作',
        child: Material(
          key: const ValueKey('record-more-actions'),
          color: context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: context.line),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: const SizedBox(
              width: 50,
              height: 48,
              child: Center(
                child: Text(
                  '···',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ReminderSheet extends StatefulWidget {
  const ReminderSheet({
    super.key,
    required this.initialTone,
    required this.contactName,
    required this.assetLabel,
    required this.daysLate,
    required this.onCopy,
  });

  final ReminderTone initialTone;
  final String contactName;
  final String assetLabel;
  final int daysLate;
  final ValueChanged<String> onCopy;

  @override
  State<ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<ReminderSheet> {
  late ReminderTone _tone;

  @override
  void initState() {
    super.initState();
    _tone = widget.initialTone;
  }

  @override
  Widget build(BuildContext context) {
    final text = switch (_tone) {
      ReminderTone.banter =>
        '${widget.contactName}，${widget.assetLabel}是不是在你那儿扎根啦？已经借出 ${widget.daysLate} 天啦，我最近正好要用，方便的时候给我带回来吧。',
      ReminderTone.plain =>
        '${widget.contactName}，打扰啦～之前借你的${widget.assetLabel}方便这两天归还吗？如果时间不方便，也告诉我一下，谢谢你呀。',
      ReminderTone.soft =>
        '${widget.contactName}，我这边最近正好需要用到${widget.assetLabel}，方便的话麻烦帮我送回来一下，改天请你吃饭。',
    };
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '体面提醒',
                        style: AppTextStyles.serif(
                          fontSize: 19,
                          color: context.ink,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '给${widget.contactName}的话，挑一句不尴尬的',
                        style: AppTextStyles.sans(
                          fontSize: 11.5,
                          color: context.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
                AppIconButton(
                  icon: Icons.close_rounded,
                  framed: false,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 46,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.card2,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: ReminderTone.values.map((tone) {
                  final selected = tone == _tone;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tone = tone),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? context.card : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .05),
                                    blurRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          tone.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.sans(
                            fontSize: 11.5,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selected ? context.ink : context.ink3,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Container(
                key: ValueKey(_tone),
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 108),
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: context.card2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.line2),
                ),
                child: Text(
                  text,
                  style: AppTextStyles.sans(
                    fontSize: 13,
                    color: context.ink2,
                    height: 2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: PrimaryButton(
                    label: '稍后再说',
                    secondary: true,
                    height: 48,
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 6,
                  child: PrimaryButton(
                    label: '复制提醒话术',
                    icon: Icons.chat_bubble_outline_rounded,
                    height: 48,
                    onTap: () => widget.onCopy(text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                '话术由本地模板生成，不会自动发送给对方',
                style: AppTextStyles.sans(fontSize: 10, color: context.ink4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MinePage extends StatelessWidget {
  const MinePage({
    super.key,
    required this.records,
    required this.displayName,
    required this.avatarUrl,
    required this.loggedIn,
    required this.contactCount,
    required this.darkMode,
    required this.notificationsEnabled,
    required this.onNotificationsChanged,
    required this.reminderLeadDays,
    required this.onReminderLeadDaysChanged,
    required this.onOpenContacts,
    required this.onEditProfile,
    required this.onOpenPrivacyPolicy,
    required this.onOpenAgreement,
    required this.onLogout,
    required this.onDeleteAccount,
    required this.onDarkModeChanged,
  });

  final List<BorrowRecord> records;
  final String displayName;
  final String? avatarUrl;
  final bool loggedIn;
  final int contactCount;
  final bool darkMode;
  final bool notificationsEnabled;
  final ValueChanged<bool> onNotificationsChanged;
  final int reminderLeadDays;
  final ValueChanged<int> onReminderLeadDaysChanged;
  final VoidCallback onOpenContacts;
  final VoidCallback onEditProfile;
  final VoidCallback onOpenPrivacyPolicy;
  final VoidCallback onOpenAgreement;
  final VoidCallback onLogout;
  final VoidCallback onDeleteAccount;
  final ValueChanged<bool> onDarkModeChanged;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProfileCard(
              records: records,
              displayName: displayName,
              avatarUrl: avatarUrl,
              loggedIn: loggedIn,
              onEditProfile: onEditProfile,
            ),
            SectionHeader(title: '本月小结', trailing: '${DateTime.now().month} 月'),
            _MonthSummaryCard(records: records),
            const SectionHeader(title: '关系簿'),
            _SettingsCard(
              children: [
                SettingsActionRow(
                  key: const ValueKey('mine-contacts-entry'),
                  icon: Icons.people_outline_rounded,
                  title: '往来对象',
                  value: '$contactCount 人',
                  onTap: onOpenContacts,
                ),
              ],
            ),
            const SectionHeader(title: '账号与安全'),
            _SettingsCard(
              children: [
                SettingsSwitchRow(
                  icon: Icons.notifications_none_rounded,
                  title: '到期通知',
                  value: notificationsEnabled,
                  onChanged: onNotificationsChanged,
                ),
                SettingsActionRow(
                  icon: Icons.notifications_active_outlined,
                  title: '提醒偏好',
                  value: ReminderPreferences.label(reminderLeadDays),
                  onTap: () => _showReminderPreferences(context),
                ),
                SettingsActionRow(
                  icon: Icons.privacy_tip_outlined,
                  title: '隐私政策',
                  onTap: onOpenPrivacyPolicy,
                ),
                SettingsActionRow(
                  icon: Icons.article_outlined,
                  title: '平台注册协议',
                  onTap: onOpenAgreement,
                ),
              ],
            ),
            const SectionHeader(title: '账号操作'),
            _SettingsCard(
              children: [
                SettingsActionRow(
                  icon: Icons.logout_rounded,
                  title: '退出登录',
                  onTap: () => _confirmLogout(context),
                ),
                _DangerSettingsRow(
                  title: '注销账号',
                  onTap: () => _confirmDeleteAccount(context),
                ),
              ],
            ),
            const SectionHeader(title: '外观'),
            _SettingsCard(
              children: [
                SettingsSwitchRow(
                  icon: Icons.dark_mode_outlined,
                  title: '深色模式',
                  value: darkMode,
                  onChanged: onDarkModeChanged,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReminderPreferences(BuildContext context) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: context.card,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
              const SizedBox(height: 17),
              Text(
                '提醒偏好',
                style: AppTextStyles.serif(fontSize: 21, color: context.ink),
              ),
              const SizedBox(height: 5),
              Text(
                '提前几天提醒你，提醒时间固定为上午 9:00。',
                style: AppTextStyles.sans(
                  fontSize: 11,
                  color: context.ink3,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 14),
              ...ReminderPreferences.options.map(
                (days) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: days == reminderLeadDays
                        ? context.jadeSoft
                        : context.card2,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext, days),
                      borderRadius: BorderRadius.circular(13),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                ReminderPreferences.label(days),
                                style: AppTextStyles.sans(
                                  fontSize: 13,
                                  fontWeight: days == reminderLeadDays
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: days == reminderLeadDays
                                      ? context.jade
                                      : context.ink2,
                                ),
                              ),
                            ),
                            if (days == reminderLeadDays)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: context.jade,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && context.mounted && selected != reminderLeadDays) {
      onReminderLeadDaysChanged(selected);
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await _showAccountConfirmation(
      context,
      title: '退出登录？',
      description: '退出后将返回登录页，账本仍会保留。',
      confirmLabel: '退出登录',
    );
    if (confirmed && context.mounted) onLogout();
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final confirmed = await _showAccountConfirmation(
      context,
      title: '注销账号？',
      description: '这会清除本机上的全部账本数据，操作无法恢复。',
      confirmLabel: '确认注销',
      danger: true,
    );
    if (confirmed && context.mounted) onDeleteAccount();
  }

  Future<bool> _showAccountConfirmation(
    BuildContext context, {
    required String title,
    required String description,
    required String confirmLabel,
    bool danger = false,
  }) async {
    return await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: context.card,
          builder: (sheetContext) => SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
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
                  const SizedBox(height: 17),
                  Text(
                    title,
                    style: AppTextStyles.serif(
                      fontSize: 21,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    description,
                    style: AppTextStyles.sans(
                      fontSize: 12.5,
                      color: context.ink3,
                      height: 1.75,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: PrimaryButton(
                          label: '取消',
                          secondary: true,
                          height: 46,
                          onTap: () => Navigator.pop(sheetContext, false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(sheetContext, true),
                          style: TextButton.styleFrom(
                            backgroundColor: danger
                                ? context.cinnabarSoft
                                : context.jadeSoft,
                            foregroundColor: danger
                                ? context.cinnabar
                                : context.jade,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            confirmLabel,
                            style: AppTextStyles.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: danger ? context.cinnabar : context.jade,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ) ??
        false;
  }
}

enum LegalDocumentType {
  privacy(
    title: '隐私政策',
    body:
        '拾花借记使用手机号账号服务。你创建的物品、借还记录、联系人和相关图片会保存到你的账号，并可在登录同一账号的设备上恢复。\n\n'
        '本机仅保留必要的登录态和离线缓存。游客模式下录入的数据只在本次使用期间保留，登录后才会迁移到你的账号。\n\n'
        '通知权限仅用于到期提醒，不会用于营销推送。\n\n'
        '正式发布前，本页面将替换为经过审核的完整隐私政策文本。',
  ),
  agreement(
    title: '平台注册协议',
    body:
        '使用拾花借记前，请确认你已阅读并同意平台注册协议。\n\n'
        '当前版本使用手机号登录，借还、物品、联系人与图片会保存到你的账号。\n\n'
        '正式发布前，本页面将替换为经过审核的完整平台注册协议文本。',
  );

  const LegalDocumentType({required this.title, required this.body});

  final String title;
  final String body;
}

class LegalDocumentPage extends StatefulWidget {
  const LegalDocumentPage({
    super.key,
    required this.type,
    required this.onBack,
    required this.loadProtocol,
  });

  final LegalDocumentType type;
  final VoidCallback onBack;
  final Future<String> Function(bool refresh) loadProtocol;

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  late final Future<String> _future = widget.loadProtocol(false);

  @override
  Widget build(BuildContext context) {
    return LedgerScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: DetailHeader(
                title: widget.type.title,
                onBack: widget.onBack,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(17, 16, 17, 18),
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.line),
                      ),
                      child: FutureBuilder<String>(
                        future: _future,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 30),
                              child: Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            );
                          }
                          final text = snapshot.data;
                          if (text == null || text.isEmpty) {
                            return SizedBox(
                              height: 160,
                              child: Center(
                                child: Text(
                                  '暂无数据',
                                  key: const ValueKey('legal-empty-state'),
                                  style: AppTextStyles.sans(
                                    fontSize: 12,
                                    color: context.ink3,
                                  ),
                                ),
                              ),
                            );
                          }
                          return SelectableText(
                            text,
                            style: AppTextStyles.sans(
                              fontSize: 13,
                              color: context.ink2,
                              height: 1.9,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DangerSettingsRow extends StatelessWidget {
  const _DangerSettingsRow({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: context.cinnabarSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.person_remove_outlined,
                size: 16,
                color: context.cinnabar,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.sans(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: context.cinnabar,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: context.cinnabar.withValues(alpha: .65),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({
    super.key,
    required this.displayName,
    required this.avatarUrl,
    required this.phone,
    required this.onBack,
    required this.onSave,
  });

  final String displayName;
  final String? avatarUrl;
  final String phone;
  final VoidCallback onBack;
  final Future<void> Function(String nickName, String? avatarPath) onSave;

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _nameController;
  late final ImageAttachmentService _imageService;
  String? _avatarPath;
  String? _pickedPath;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.displayName);
    _imageService = ImageAttachmentService();
    _avatarPath = widget.avatarUrl;
  }

  @override
  void dispose() {
    if (!_saved && _pickedPath != null) {
      File(_pickedPath!).delete().then<void>((_) {}, onError: (_, _) {});
    }
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text.trim();
    final localAvatar = _avatarPath != null && !_isRemotePath(_avatarPath!)
        ? _avatarPath
        : null;
    return LedgerScaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DetailHeader(title: '编辑个人资料', onBack: widget.onBack),
                    const SizedBox(height: 18),
                    Center(
                      child: Semantics(
                        button: true,
                        label: '更换头像',
                        child: InkWell(
                          key: const ValueKey('profile-avatar-upload'),
                          onTap: _pickAvatar,
                          borderRadius: BorderRadius.circular(34),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              AvatarBadge(
                                label: name.isEmpty
                                    ? '拾'
                                    : name.substring(0, 1),
                                paletteIndex: 0,
                                size: 92,
                                radius: 30,
                                fontSize: 32,
                                imagePath: localAvatar,
                                imageUrl: localAvatar == null
                                    ? _avatarPath
                                    : null,
                                fallbackIcon: Icons.person_outline_rounded,
                              ),
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: context.jade,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: context.paper,
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 15,
                                    color: Color(0xFFF4FBF8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: context.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '昵称',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const ValueKey('profile-nickname-field'),
                            controller: _nameController,
                            maxLength: 20,
                            textInputAction: TextInputAction.done,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _save(),
                            style: AppTextStyles.sans(
                              fontSize: 15,
                              color: context.ink,
                            ),
                            decoration: const InputDecoration(
                              hintText: '请输入昵称',
                              counterText: '',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '登录手机号',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              color: context.card2,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: context.line2),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.phone_iphone_rounded,
                                  size: 17,
                                  color: context.ink4,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  widget.phone,
                                  style: AppTextStyles.mono(
                                    fontSize: 13,
                                    color: context.ink2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '昵称和头像会同步到账号，在其他设备登录后也会显示。',
                      style: AppTextStyles.sans(
                        fontSize: 10.5,
                        color: context.ink4,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              child: PrimaryButton(
                key: const ValueKey('profile-save'),
                label: _saving ? '保存中…' : '保存资料',
                onTap: _saving || name.isEmpty ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final picked = await _imageService.pickImages(limit: 1);
      if (!mounted || picked.isEmpty) return;
      final previous = _pickedPath;
      setState(() {
        _pickedPath = picked.first;
        _avatarPath = picked.first;
      });
      if (previous != null) {
        File(previous).delete().then<void>((_) {}, onError: (_, _) {});
      }
    } catch (_) {
      if (mounted) showNotice(context, '无法读取头像，请检查相册权限');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showNotice(context, '请填写昵称');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSave(name, _avatarPath);
      _saved = true;
    } on Object catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showNotice(context, error.toString());
      }
    }
  }

  bool _isRemotePath(String path) {
    return path.startsWith('http://') || path.startsWith('https://');
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.records,
    required this.displayName,
    required this.avatarUrl,
    required this.loggedIn,
    required this.onEditProfile,
  });

  final List<BorrowRecord> records;
  final String displayName;
  final String? avatarUrl;
  final bool loggedIn;
  final VoidCallback onEditProfile;

  @override
  Widget build(BuildContext context) {
    final lentItems = LedgerLogic.lentItemSummary(records);
    final outsideItemCount = records
        .where(
          (record) =>
              record.direction == RecordDirection.out &&
              record.kind == AssetKind.item &&
              record.isOpen,
        )
        .map((record) {
          final itemId = record.itemId?.trim() ?? '';
          return itemId.isNotEmpty ? itemId : record.title.trim();
        })
        .where((key) => key.isNotEmpty)
        .toSet()
        .length;
    return Semantics(
      button: loggedIn,
      label: loggedIn ? '编辑个人资料' : null,
      child: GestureDetector(
        onTap: loggedIn ? onEditProfile : null,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF304139), Color(0xFF17211D), Color(0xFF24342C)],
            ),
            borderRadius: BorderRadius.circular(23),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .16),
                blurRadius: 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  AvatarBadge(
                    key: const ValueKey('mine-avatar'),
                    label: loggedIn && displayName.isNotEmpty
                        ? displayName.substring(0, 1)
                        : '拾',
                    paletteIndex: 0,
                    size: 58,
                    radius: 18,
                    fontSize: 22,
                    imageUrl: avatarUrl,
                    fallbackIcon: Icons.person_outline_rounded,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                loggedIn ? displayName : '拾花人',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.serif(
                                  fontSize: 21,
                                  color: const Color(0xFFF1EEE2),
                                  letterSpacing: .05,
                                ),
                              ),
                            ),
                            if (!loggedIn) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0B867)
                                      .withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: const Color(0xFFE0B867)
                                        .withValues(alpha: .28),
                                  ),
                                ),
                                child: Text(
                                  '游客账本',
                                  style: AppTextStyles.serif(
                                    fontSize: 8.5,
                                    color: const Color(0xFFE2BE78),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (loggedIn)
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .08),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .12),
                        ),
                      ),
                      child: const Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: Color(0xB8F1EEE2),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: Colors.white.withValues(alpha: .13)),
                  ),
                ),
                child: Row(
                  children: [
                    MetricColumn(
                      key: const ValueKey('profile-lent-item-times'),
                      label: '借出次数',
                      value: '${lentItems.times} 次',
                      labelSize: 8.5,
                      labelColor: const Color(0x75F1EEE2),
                      valueSize: 11.5,
                      valueColor: const Color(0xFF7FD0B6),
                      spacing: 4,
                    ),
                    MetricColumn(
                      key: const ValueKey('profile-lent-item-count'),
                      label: '借出件数',
                      value: '${lentItems.itemCount} 件',
                      labelSize: 8.5,
                      labelColor: const Color(0x75F1EEE2),
                      valueSize: 11.5,
                      valueColor: const Color(0xFFE2BE78),
                      spacing: 4,
                    ),
                    MetricColumn(
                      key: const ValueKey('profile-outside-item-count'),
                      label: '待拾回',
                      value: '$outsideItemCount 件',
                      labelSize: 8.5,
                      labelColor: const Color(0x75F1EEE2),
                      valueSize: 11.5,
                      valueColor: const Color(0xFFF1EEE2),
                      spacing: 4,
                    ),
                    MetricColumn(
                      label: '往来记录',
                      value: '${records.length} 条',
                      labelSize: 8.5,
                      labelColor: const Color(0x75F1EEE2),
                      valueSize: 11.5,
                      valueColor: const Color(0xFFF1EEE2),
                      spacing: 4,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthSummaryCard extends StatelessWidget {
  const _MonthSummaryCard({required this.records});

  final List<BorrowRecord> records;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthly = records.where((record) {
      final occurredAt = LedgerLogic.effectiveOccurredAt(record);
      return occurredAt.year == now.year && occurredAt.month == now.month;
    }).toList();
    final lent = monthly
        .where((record) => record.direction == RecordDirection.out)
        .length;
    final borrowed = monthly
        .where((record) => record.direction == RecordDirection.borrowed)
        .length;
    final settled = monthly.where((record) => !record.isOpen).length;

    return Container(
      key: const ValueKey('month-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _MonthStamp(
                  label: '借出',
                  value: '$lent 笔',
                  background: context.jadeSoft,
                  borderColor: context.jade.withValues(alpha: .14),
                  valueColor: context.jade,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _MonthStamp(
                  label: '借入',
                  value: '$borrowed 笔',
                  background: context.indigoSoft,
                  borderColor: context.indigo.withValues(alpha: .12),
                  valueColor: context.indigo,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _MonthStamp(
                  label: '已结清',
                  value: '$settled 笔',
                  background: context.card2,
                  borderColor: context.line2,
                  valueColor: context.ink2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthStamp extends StatelessWidget {
  const _MonthStamp({
    required this.label,
    required this.value,
    required this.background,
    required this.borderColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color background;
  final Color borderColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: AppTextStyles.sans(fontSize: 9.5, color: context.ink3),
          ),
          const Spacer(),
          Text(
            value,
            style: AppTextStyles.mono(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        children: List.generate(children.length * 2 - 1, (index) {
          if (index.isOdd) {
            return Divider(
              height: 1,
              indent: 14,
              endIndent: 14,
              color: context.line2,
            );
          }
          return children[index ~/ 2];
        }),
      ),
    );
  }
}
