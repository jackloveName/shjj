import 'dart:io';

import 'package:flutter/material.dart';

import '../data/ledger_logic.dart';
import '../models.dart';
import '../services/image_attachment_service.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/ledger_photo_gallery.dart';

int _storedLendCount(LibraryItem item) {
  final match = RegExp(r'借出过\s*(\d+)\s*次').firstMatch(item.meta);
  return match == null ? 0 : int.parse(match.group(1)!);
}

class ItemsPage extends StatefulWidget {
  const ItemsPage({
    super.key,
    required this.items,
    required this.records,
    required this.onOpenItem,
    required this.onAddItem,
  });

  final List<LibraryItem> items;
  final List<BorrowRecord> records;
  final ValueChanged<LibraryItem> onOpenItem;
  final VoidCallback onAddItem;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  String _query = '';

  List<LibraryItem> get _visibleItems {
    final items = widget.items.where((item) {
      final keyword = _query.trim();
      final matchesQuery =
          keyword.isEmpty ||
          item.name.contains(keyword) ||
          item.category.contains(keyword) ||
          item.meta.contains(keyword);
      return matchesQuery;
    }).toList();
    items.sort((left, right) {
      final rank = _rank(left).compareTo(_rank(right));
      return rank == 0 ? left.name.compareTo(right.name) : rank;
    });
    return items;
  }

  int _rank(LibraryItem item) {
    if (!item.isLent) return item.state == '已归档' ? 3 : 2;
    final record = _recordFor(item);
    return switch (record?.tone) {
      StatusTone.due => 0,
      StatusTone.today => 1,
      _ => 2,
    };
  }

  BorrowRecord? _recordFor(LibraryItem item) {
    for (final record in widget.records) {
      if (record.itemId == item.name ||
          record.title.replaceAll(RegExp(r'[《》]'), '') == item.name) {
        return record;
      }
    }
    return null;
  }

  int _lendCountFor(LibraryItem item) {
    final recordCount = widget.records.where((record) {
      return record.itemId == item.name ||
          record.title.replaceAll(RegExp(r'[《》]'), '') == item.name;
    }).length;
    final storedCount = _storedLendCount(item);
    return storedCount > recordCount ? storedCount : recordCount;
  }

  @override
  Widget build(BuildContext context) {
    final hasItems = widget.items.isNotEmpty;
    final items = _visibleItems;
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '我的物品库',
                        style: AppTextStyles.sans(
                          fontSize: 9.5,
                          color: context.jade,
                          letterSpacing: .12,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '拾物簿',
                        style: AppTextStyles.serif(
                          fontSize: 22,
                          color: context.ink,
                          letterSpacing: .06,
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasItems)
                  SizedBox(
                    height: 38,
                    child: FilledButton.icon(
                      key: const ValueKey('add-item-button'),
                      onPressed: widget.onAddItem,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                        '添加物品',
                        style: AppTextStyles.sans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFF4FBF8),
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: context.jade,
                        foregroundColor: const Color(0xFFF4FBF8),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        minimumSize: const Size(0, 38),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
              ],
            ),
            if (!hasItems)
              _ItemLibraryEmptyState(onAddItem: widget.onAddItem)
            else ...[
              const SizedBox(height: 12),
              SearchField(
                hint: '搜物品或借用人',
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.card.withValues(alpha: .62),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.line2),
                  ),
                  child: Text(
                    '没有找到匹配物品',
                    style: AppTextStyles.serif(
                      fontSize: 13,
                      color: context.ink3,
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 9),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _ItemListTile(
                      item: item,
                      record: _recordFor(item),
                      lendCount: _lendCountFor(item),
                      onTap: () => widget.onOpenItem(item),
                    );
                  },
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ItemLibraryEmptyState extends StatelessWidget {
  const _ItemLibraryEmptyState({required this.onAddItem});

  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('items-empty-state'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.card, context.jadeSoft.withValues(alpha: .72)],
        ),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: context.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? .18 : .045),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Icon(
              Icons.local_florist_outlined,
              size: 132,
              color: context.jade.withValues(alpha: .07),
            ),
          ),
          Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: context.card.withValues(alpha: .78),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.line2),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 31,
                  color: context.jade,
                ),
              ),
              const SizedBox(height: 15),
              Text(
                '先收进第一件常用物品',
                textAlign: TextAlign.center,
                style: AppTextStyles.serif(
                  fontSize: 21,
                  color: context.ink,
                  height: 1.4,
                  letterSpacing: .04,
                ),
              ),
              const SizedBox(height: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 292),
                child: Text(
                  '把常借的书、相机或露营用品记进拾物簿。以后新增往来时，就能直接从物品库选择。',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.sans(
                    fontSize: 11,
                    color: context.ink3,
                    height: 1.75,
                  ),
                ),
              ),
              const SizedBox(height: 17),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: context.card.withValues(alpha: .68),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: context.line2),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const _EmptyShelfStep(label: '录入物品'),
                    const _EmptyShelfDot(),
                    const _EmptyShelfStep(label: '借出'),
                    const _EmptyShelfDot(),
                    const _EmptyShelfStep(label: '归还归架'),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              PrimaryButton(
                key: const ValueKey('add-first-item-button'),
                label: '添加第一件物品',
                height: 48,
                onTap: onAddItem,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyShelfStep extends StatelessWidget {
  const _EmptyShelfStep({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppTextStyles.sans(
        fontSize: 9.5,
        fontWeight: FontWeight.w500,
        color: context.ink2,
      ),
    );
  }
}

class _EmptyShelfDot extends StatelessWidget {
  const _EmptyShelfDot();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        '·',
        style: AppTextStyles.serif(fontSize: 13, color: context.ink4),
      ),
    );
  }
}

class ItemCreatePage extends StatefulWidget {
  const ItemCreatePage({
    super.key,
    required this.onBack,
    required this.onSave,
    this.item,
  });

  final VoidCallback onBack;
  final ValueChanged<LibraryItem> onSave;
  final LibraryItem? item;

  @override
  State<ItemCreatePage> createState() => _ItemCreatePageState();
}

class _ItemCreatePageState extends State<ItemCreatePage> {
  static const _categories = ['书籍', '数码', '户外', '家居', '服饰', '其他'];
  late final TextEditingController _nameController;
  late final TextEditingController _noteController;
  late final ImageAttachmentService _imageService;
  late String _category;
  late int _artIndex;
  late bool _showImageMode;
  String? _imagePath;
  String? _newImagePath;
  bool _didSave = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item?.name ?? '');
    _noteController = TextEditingController(text: widget.item?.meta ?? '');
    _category = widget.item?.category ?? '其他';
    _artIndex = widget.item?.artIndex ?? ItemArt.genericIndex;
    _imagePath = widget.item?.imagePath;
    _showImageMode =
        widget.item == null || (_imagePath != null && _imagePath!.isNotEmpty);
    _imageService = ImageAttachmentService();
  }

  @override
  void dispose() {
    if (!_didSave && _newImagePath != null) {
      File(_newImagePath!).delete().then<void>((_) {}, onError: (_, _) {});
    }
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LedgerScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DetailHeader(
                      title: widget.item == null ? '新增物品' : '编辑物品',
                      onBack: widget.onBack,
                    ),
                    const SizedBox(height: 12),
                    _buildVisualEditor(context),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 19),
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: context.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '物品名称',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            key: const ValueKey('new-item-name'),
                            controller: _nameController,
                            style: AppTextStyles.sans(
                              fontSize: 15,
                              color: context.ink,
                            ),
                            decoration: const InputDecoration(
                              hintText: '例如：富士卡片机',
                              prefixIcon: Icon(
                                Icons.inventory_2_outlined,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '分类',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Material(
                            color: context.card2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: context.line),
                            ),
                            child: InkWell(
                              onTap: () async {
                                final category =
                                    await showModalBottomSheet<String>(
                                      context: context,
                                      backgroundColor: context.card,
                                      builder: (sheetContext) =>
                                          _ItemCategorySheet(
                                            categories: _categories,
                                            selected: _category,
                                          ),
                                    );
                                if (category != null && mounted) {
                                  setState(() => _category = category);
                                }
                              },
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                height: 52,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Text(
                                        _category,
                                        style: AppTextStyles.sans(
                                          fontSize: 14,
                                          color: context.ink,
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 19,
                                        color: context.ink4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '位置或备注',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            key: const ValueKey('item-note-field'),
                            controller: _noteController,
                            minLines: 3,
                            maxLines: 5,
                            textAlignVertical: TextAlignVertical.top,
                            style: AppTextStyles.sans(
                              fontSize: 13.5,
                              color: context.ink2,
                              height: 1.7,
                            ),
                            decoration: const InputDecoration(
                              hintText: '例如：书架第二层，精装版',
                              contentPadding: EdgeInsets.fromLTRB(
                                14,
                                11,
                                14,
                                11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              child: PrimaryButton(
                label: widget.item == null ? '保存物品' : '保存修改',
                onTap: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualEditor(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 42,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: context.card2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.line2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildVisualTab(
                    context,
                    imageMode: true,
                    label: '图片封面',
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _buildVisualTab(
                    context,
                    imageMode: false,
                    label: '内置图标',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_showImageMode)
            _buildImageMode(context)
          else
            _buildIconMode(context),
        ],
      ),
    );
  }

  Widget _buildVisualTab(
    BuildContext context, {
    required bool imageMode,
    required String label,
  }) {
    final selected = _showImageMode == imageMode;
    return GestureDetector(
      key: ValueKey(
        imageMode ? 'item-visual-image-tab' : 'item-visual-icon-tab',
      ),
      onTap: () => setState(() => _showImageMode = imageMode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? context.card : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected
              ? Border.all(color: context.jade.withValues(alpha: .3))
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              imageMode ? Icons.image_outlined : Icons.apps_rounded,
              size: 15,
              color: selected ? context.jade : context.ink3,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? context.jade : context.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageMode(BuildContext context) {
    final imagePath = _imagePath;
    if (imagePath == null || imagePath.isEmpty) {
      return InkWell(
        key: const ValueKey('item-image-picker'),
        onTap: _pickImage,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 142,
          width: double.infinity,
          decoration: BoxDecoration(
            color: context.paper2,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: context.line2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_photo_alternate_outlined,
                size: 28,
                color: context.jade.withValues(alpha: .58),
              ),
              const SizedBox(height: 8),
              Text(
                '点击上传物品图片',
                style: AppTextStyles.sans(fontSize: 10.5, color: context.ink3),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        InkWell(
          key: const ValueKey('item-image-picker'),
          onTap: _pickImage,
          borderRadius: BorderRadius.circular(13),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: SizedBox(
              width: double.infinity,
              height: 150,
              child: Image(
                image: ledgerImageProvider(imagePath),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    ItemArt(artIndex: _artIndex, size: 44),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickImage,
                icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                label: const Text('更换图片'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextButton.icon(
                key: const ValueKey('remove-item-image'),
                onPressed: _removeImage,
                icon: const Icon(Icons.delete_outline_rounded, size: 16),
                label: const Text('移除图片'),
                style: TextButton.styleFrom(
                  foregroundColor: context.cinnabar,
                  minimumSize: const Size(0, 36),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildIconMode(BuildContext context) {
    final artIndexes = [
      ItemArt.genericIndex,
      for (var index = 0; index < ItemArt.iconCount; index++)
        if (index != ItemArt.genericIndex) index,
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: artIndexes.length,
      itemBuilder: (context, index) {
        final artIndex = artIndexes[index];
        return GestureDetector(
          key: ValueKey('item-art-option-$artIndex'),
          onTap: () => setState(() => _artIndex = artIndex),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: artIndex == _artIndex ? context.jadeSoft : context.card2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: artIndex == _artIndex ? context.jade : context.line2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ItemArt(artIndex: artIndex, size: 24),
                if (artIndex == ItemArt.genericIndex) ...[
                  const SizedBox(height: 2),
                  Text(
                    '通用',
                    style: AppTextStyles.sans(
                      fontSize: 8.5,
                      color: artIndex == _artIndex
                          ? context.jade
                          : context.ink4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickImage() async {
    try {
      final picked = await _imageService.pickImages(limit: 1);
      if (!mounted || picked.isEmpty) return;
      final previousNewImage = _newImagePath;
      setState(() {
        _imagePath = picked.first;
        _newImagePath = picked.first;
        _showImageMode = true;
      });
      if (previousNewImage != null && previousNewImage != picked.first) {
        File(previousNewImage).delete().then<void>((_) {}, onError: (_, _) {});
      }
    } catch (_) {
      if (mounted) showNotice(context, '无法读取图片，请检查相册权限');
    }
  }

  void _removeImage() {
    final newImage = _newImagePath;
    setState(() {
      _imagePath = null;
      _newImagePath = null;
      _showImageMode = false;
    });
    if (newImage != null) {
      File(newImage).delete().then<void>((_) {}, onError: (_, _) {});
    }
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showNotice(context, '请填写物品名称');
      return;
    }
    final note = _noteController.text.trim();
    final existing = widget.item;
    final useImage =
        _showImageMode && _imagePath != null && _imagePath!.isNotEmpty;
    final savedImagePath = useImage ? _imagePath : null;
    if (!useImage && _newImagePath != null) {
      File(_newImagePath!).delete().then<void>((_) {}, onError: (_, _) {});
      _newImagePath = null;
    }
    _didSave = true;
    if (existing != null) {
      widget.onSave(
        existing.copyWith(
          name: name,
          category: _category,
          meta: note.isEmpty ? existing.meta : note,
          artIndex: _artIndex,
          imagePath: savedImagePath,
          clearImage: savedImagePath == null,
        ),
      );
      return;
    }
    widget.onSave(
      LibraryItem(
        name: name,
        category: _category,
        state: '在库',
        meta: note.isEmpty ? '新入库' : note,
        artIndex: _artIndex,
        imagePath: savedImagePath,
      ),
    );
  }
}

class _ItemListTile extends StatelessWidget {
  const _ItemListTile({
    required this.item,
    required this.record,
    required this.lendCount,
    required this.onTap,
  });

  final LibraryItem item;
  final BorrowRecord? record;
  final int lendCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone =
        record?.tone ?? (item.isLent ? StatusTone.info : StatusTone.ok);
    final detail = item.isLent ? item.meta : '借出过 $lendCount 次';
    return Material(
      key: ValueKey('item-row-${item.name}'),
      color: context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: [
              ItemVisual(item: item, size: 66),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StatusStamp(label: item.state, tone: tone),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.sans(
                        fontSize: 11,
                        color: item.isLent ? context.cinnabar : context.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 24,
                height: 34,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: context.ink4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ItemDetailPage extends StatelessWidget {
  const ItemDetailPage({
    super.key,
    required this.item,
    required this.records,
    this.contacts = const [],
    required this.onBack,
    required this.onOpenRecord,
    required this.onOpenReminder,
    required this.onEdit,
    required this.onDelete,
  });

  final LibraryItem item;
  final List<BorrowRecord> records;
  final List<ContactRecord> contacts;
  final VoidCallback onBack;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final ValueChanged<BorrowRecord> onOpenReminder;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final itemRecords = records
        .where(
          (record) =>
              record.itemId == item.name ||
              record.title.replaceAll(RegExp(r'[《》]'), '') == item.name,
        )
        .toList();
    final openItemRecords = itemRecords
        .where((record) => record.isOpen)
        .toList();
    final currentLoan = openItemRecords.isEmpty ? null : openItemRecords.first;
    String? currentLoanAvatarPath;
    if (currentLoan != null) {
      for (final contact in contacts) {
        if (contact.name == currentLoan.who) {
          currentLoanAvatarPath = contact.avatarPath;
          break;
        }
      }
    }
    final latestRecord = itemRecords.isEmpty ? null : itemRecords.first;
    final storedLendCount = _storedLendCount(item);
    final totalLendCount = storedLendCount > itemRecords.length
        ? storedLendCount
        : itemRecords.length;
    final averageLoanDays = itemRecords.isEmpty
        ? null
        : (itemRecords
                      .map(_recordDurationDays)
                      .fold<int>(0, (sum, days) => sum + days) /
                  itemRecords.length)
              .round();
    final imagePaths = itemRecords
        .expand((record) => record.imagePaths)
        .toSet()
        .toList();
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
                    DetailHeader(title: '物品详情', onBack: onBack),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      height: 230,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [context.card2, context.jadeSoft],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: context.line),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -8,
                            top: -8,
                            child: Icon(
                              Icons.local_florist_outlined,
                              size: 132,
                              color: context.jade.withValues(alpha: .09),
                            ),
                          ),
                          if (item.imagePath != null &&
                              item.imagePath!.isNotEmpty)
                            Positioned.fill(
                              child: Image(
                                image: ledgerImageProvider(item.imagePath!),
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                errorBuilder: (_, _, _) => Center(
                                  child: ItemArt(
                                    artIndex: item.artIndex,
                                    size: 98,
                                  ),
                                ),
                              ),
                            )
                          else
                            Center(
                              child: ItemArt(artIndex: item.artIndex, size: 98),
                            ),
                          Positioned(
                            left: 14,
                            top: 14,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: context.card.withValues(alpha: .8),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(color: context.line2),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.local_florist_outlined,
                                    size: 12,
                                    color: context.jade,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '拾花 · 物品在册',
                                    style: AppTextStyles.serif(
                                      fontSize: 8.5,
                                      color: context.ink3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      item.name,
                      style: AppTextStyles.serif(
                        fontSize: 26,
                        color: context.ink,
                        letterSpacing: .04,
                      ),
                    ),
                    if (!item.isLent) ...[
                      const SizedBox(height: 6),
                      Text(
                        item.meta,
                        style: AppTextStyles.sans(
                          fontSize: 12,
                          color: context.ink3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    _ItemStatsCard(
                      recordCount: totalLendCount,
                      averageLoanDays: averageLoanDays,
                      latestDate: latestRecord == null
                          ? '暂无'
                          : _recordDateLabel(latestRecord),
                    ),
                    if (currentLoan != null) ...[
                      const BrandSectionHeader(title: '一笺借出'),
                      _CurrentLoanCard(
                        record: currentLoan,
                        avatarPath: currentLoanAvatarPath,
                        dateLabel: _recordDateLabel(currentLoan),
                        dueLabel: currentLoan.dueAt == null
                            ? '未约定'
                            : _formatFullDate(currentLoan.dueAt!),
                        onOpenRecord: () => onOpenRecord(currentLoan),
                        onReminder: () => onOpenReminder(currentLoan),
                      ),
                    ],
                    if (imagePaths.isNotEmpty) ...[
                      BrandSectionHeader(
                        title: '物品照片',
                        trailing: '${imagePaths.length} 张',
                      ),
                      LedgerPhotoStrip(paths: imagePaths),
                    ],
                    const BrandSectionHeader(title: '流转轨迹'),
                    if (itemRecords.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: context.line),
                        ),
                        child: Text(
                          '暂时没有借出记录',
                          style: AppTextStyles.sans(
                            fontSize: 12,
                            color: context.ink4,
                          ),
                        ),
                      )
                    else
                      _ItemRecordTimeline(
                        records: itemRecords,
                        dateLabel: _recordDateLabel,
                        onOpenRecord: onOpenRecord,
                      ),
                    const BrandSignoff(),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                children: [
                  Expanded(
                    child: _ItemBottomAction(label: '编辑', onTap: onEdit),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ItemBottomAction(
                      label: '删除',
                      danger: true,
                      onTap: () => _deleteItem(context),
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

  String _recordDateLabel(BorrowRecord record) {
    final occurredAt = record.occurredAt;
    if (occurredAt != null) {
      return _formatFullDate(occurredAt);
    }
    final days = RegExp(r'(\d+)\s*天').firstMatch(record.meta)?.group(1);
    if (days == null) return '未记录';
    final date = DateTime.now().subtract(Duration(days: int.parse(days)));
    return _formatFullDate(date);
  }

  int _recordDurationDays(BorrowRecord record) {
    final days = RegExp(r'(\d+)\s*天').firstMatch(record.meta)?.group(1);
    if (days != null) return int.parse(days);
    final occurredAt = record.occurredAt;
    if (occurredAt == null) return 0;
    final elapsed = DateTime.now().difference(occurredAt).inDays;
    return elapsed < 0 ? 0 : elapsed;
  }

  String _formatFullDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _deleteItem(BuildContext context) async {
    final confirmed = await showLedgerConfirmationDialog(
      context,
      title: '删除「${item.name}」？',
      message: item.isLent
          ? '该物品仍在漂流中。删除物品档案不会结清对应的借出记录。'
          : '物品档案将从物品库中移除，历史借出记录仍会保留。',
      confirmLabel: '确认删除',
      danger: true,
    );
    if (confirmed && context.mounted) onDelete();
  }
}

class _ItemStatsCard extends StatelessWidget {
  const _ItemStatsCard({
    required this.recordCount,
    required this.averageLoanDays,
    required this.latestDate,
  });

  final int recordCount;
  final int? averageLoanDays;
  final String latestDate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: context.card2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line2),
      ),
      child: Row(
        children: [
          MetricColumn(
            label: '累计借出',
            value: '$recordCount 次',
            labelSize: 8.5,
            valueSize: 12,
            valueWeight: FontWeight.w600,
            valueColor: context.ink2,
            spacing: 4,
          ),
          MetricColumn(
            label: '平均借出',
            value: averageLoanDays == null ? '暂无' : '$averageLoanDays 天',
            labelSize: 8.5,
            valueSize: 12,
            valueWeight: FontWeight.w600,
            valueColor: context.ink2,
            spacing: 4,
          ),
          MetricColumn(
            label: '最近借出',
            value: latestDate,
            labelSize: 8.5,
            valueSize: 12,
            valueWeight: FontWeight.w600,
            valueColor: context.ink2,
            spacing: 4,
          ),
        ],
      ),
    );
  }
}

class _CurrentLoanCard extends StatelessWidget {
  const _CurrentLoanCard({
    required this.record,
    required this.avatarPath,
    required this.dateLabel,
    required this.dueLabel,
    required this.onOpenRecord,
    required this.onReminder,
  });

  final BorrowRecord record;
  final String? avatarPath;
  final String dateLabel;
  final String dueLabel;
  final VoidCallback onOpenRecord;
  final VoidCallback onReminder;

  @override
  Widget build(BuildContext context) {
    final remoteAvatar =
        avatarPath != null &&
        (avatarPath!.startsWith('http://') ||
            avatarPath!.startsWith('https://'));
    final dueColor = switch (record.tone) {
      StatusTone.due => context.cinnabar,
      StatusTone.today => context.gamboge,
      _ => context.ink2,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            context.card,
            Color.alphaBlend(
              context.jadeSoft.withValues(alpha: .38),
              context.card,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.jade.withValues(alpha: .16)),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AvatarBadge(
                key: const ValueKey('current-loan-avatar'),
                label: record.initial,
                paletteIndex: record.avatarIndex,
                size: 44,
                radius: 22,
                fontSize: 16,
                imagePath: remoteAvatar ? null : avatarPath,
                imageUrl: remoteAvatar ? avatarPath : null,
                fallbackIcon: Icons.person_outline_rounded,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        RelationStamp(relation: record.relation),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            record.who,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      record.meta,
                      style: AppTextStyles.sans(
                        fontSize: 10.5,
                        color: context.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusStamp(label: record.state, tone: record.tone),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            decoration: BoxDecoration(
              color: context.card.withValues(alpha: .74),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: context.line2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _LoanInfoCell(label: '借出日期', value: dateLabel),
                ),
                Container(
                  width: 1,
                  height: 30,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: context.line2,
                ),
                Expanded(
                  child: _LoanInfoCell(
                    label: '约定归还',
                    value: dueLabel,
                    valueColor: dueColor,
                  ),
                ),
              ],
            ),
          ),
          if (record.note.isNotEmpty) ...[
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.notes_rounded, size: 14, color: context.ink4),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    record.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.sans(
                      fontSize: 10.5,
                      color: context.ink3,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: onOpenRecord,
                  style: TextButton.styleFrom(
                    foregroundColor: context.ink2,
                    backgroundColor: context.card2,
                    minimumSize: const Size.fromHeight(42),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: context.line),
                    ),
                    textStyle: AppTextStyles.sans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: const Text('查看记录'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton.icon(
                  onPressed: onReminder,
                  style: TextButton.styleFrom(
                    foregroundColor: context.jade,
                    backgroundColor: context.jadeSoft,
                    minimumSize: const Size.fromHeight(42),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: context.jade.withValues(alpha: .18),
                      ),
                    ),
                    textStyle: AppTextStyles.sans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: const Icon(
                    Icons.notifications_active_outlined,
                    size: 16,
                  ),
                  label: const Text('提醒一下'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoanInfoCell extends StatelessWidget {
  const _LoanInfoCell({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.sans(
            fontSize: 9,
            color: context.ink4,
            letterSpacing: .04,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.mono(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: valueColor ?? context.ink2,
          ),
        ),
      ],
    );
  }
}

class _ItemRecordTimeline extends StatelessWidget {
  const _ItemRecordTimeline({
    required this.records,
    required this.dateLabel,
    required this.onOpenRecord,
  });

  final List<BorrowRecord> records;
  final String Function(BorrowRecord) dateLabel;
  final ValueChanged<BorrowRecord> onOpenRecord;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(records.length, (index) {
        final record = records[index];
        final isLast = index == records.length - 1;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    const SizedBox(height: 19),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: switch (record.tone) {
                          StatusTone.due => context.cinnabar,
                          StatusTone.today => context.gamboge,
                          StatusTone.ok => context.jade,
                          StatusTone.info => context.indigo,
                          StatusTone.quiet => context.ink4,
                        },
                        shape: BoxShape.circle,
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 1,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: context.line,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => onOpenRecord(record),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(7, 12, 4, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  RelationStamp(relation: record.relation),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      record.who,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.sans(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${dateLabel(record)} 借出 · ${record.meta}',
                                style: AppTextStyles.sans(
                                  fontSize: 10,
                                  color: context.ink3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusStamp(label: record.state, tone: record.tone),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _ItemBottomAction extends StatelessWidget {
  const _ItemBottomAction({
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.cinnabar : context.ink2;
    return Material(
      color: danger ? context.cinnabarSoft : context.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(
          color: danger ? context.cinnabar.withValues(alpha: .2) : context.line,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: AppTextStyles.sans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemCategorySheet extends StatelessWidget {
  const _ItemCategorySheet({required this.categories, required this.selected});

  final List<String> categories;
  final String selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Material(
        color: context.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              ...categories.map(
                (category) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(category),
                  trailing: category == selected
                      ? Icon(Icons.check_rounded, color: context.jade)
                      : null,
                  onTap: () => Navigator.pop(context, category),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({
    super.key,
    required this.contacts,
    required this.records,
    required this.onBack,
    required this.onAddContact,
    required this.onOpenContact,
  });

  final List<ContactRecord> contacts;
  final List<BorrowRecord> records;
  final VoidCallback onBack;
  final VoidCallback onAddContact;
  final ValueChanged<ContactRecord> onOpenContact;

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  @override
  Widget build(BuildContext context) {
    return LedgerScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 50,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: AppIconButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        framed: false,
                        onTap: widget.onBack,
                      ),
                    ),
                    Center(
                      child: Text(
                        '往来对象',
                        style: AppTextStyles.serif(
                          fontSize: 18,
                          color: context.ink,
                          letterSpacing: .06,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const ValueKey('add-contact-button'),
                        onPressed: widget.onAddContact,
                        style: TextButton.styleFrom(
                          foregroundColor: context.jade,
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          textStyle: AppTextStyles.sans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('新增联系人'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (widget.contacts.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 34,
                    horizontal: 18,
                  ),
                  decoration: BoxDecoration(
                    color: context.card2,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: context.line2),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.people_outline_rounded,
                        size: 26,
                        color: context.jade.withValues(alpha: .45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '还没有保存任何联系人',
                        style: AppTextStyles.serif(
                          fontSize: 13,
                          color: context.ink3,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...widget.contacts.map(
                  (contact) => ContactRow(
                    key: ValueKey('contact-row-${contact.name}'),
                    contact: contact,
                    borrowCount: LedgerLogic.itemLendCountFor(
                      contactName: contact.name,
                      records: widget.records,
                    ),
                    onTap: () => widget.onOpenContact(contact),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ContactCreatePage extends StatefulWidget {
  const ContactCreatePage({
    super.key,
    required this.existingNames,
    required this.onBack,
    required this.onSave,
  });

  final Set<String> existingNames;
  final VoidCallback onBack;
  final ValueChanged<ContactRecord> onSave;

  @override
  State<ContactCreatePage> createState() => _ContactCreatePageState();
}

class _ContactCreatePageState extends State<ContactCreatePage> {
  static const _relations = RelationStamp.relations;
  final _nameController = TextEditingController();
  late final ImageAttachmentService _avatarService;
  String? _avatarPath;
  String _relation = '朋友';
  bool _didSave = false;

  @override
  void initState() {
    super.initState();
    _avatarService = ImageAttachmentService();
  }

  @override
  void dispose() {
    if (!_didSave && _avatarPath != null) {
      File(_avatarPath!).delete().then<void>((_) {}, onError: (_, _) {});
    }
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text.trim();
    final avatarLabel = name.isEmpty ? '友' : name.substring(name.length - 1);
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
                    DetailHeader(title: '新增联系人', onBack: widget.onBack),
                    const SizedBox(height: 14),
                    Center(
                      child: Semantics(
                        button: true,
                        label: '上传头像',
                        child: Tooltip(
                          message: '上传头像',
                          child: InkWell(
                            key: const ValueKey('contact-avatar-upload'),
                            onTap: _pickAvatar,
                            borderRadius: BorderRadius.circular(28),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: context.card,
                                borderRadius: BorderRadius.circular(27),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: context.isDark ? .24 : .1,
                                    ),
                                    blurRadius: 22,
                                    offset: const Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  AvatarBadge(
                                    label: avatarLabel,
                                    paletteIndex: name.isEmpty
                                        ? 0
                                        : name.hashCode.abs() % 6,
                                    size: 76,
                                    radius: 24,
                                    fontSize: 28,
                                    imagePath: _avatarPath,
                                    fallbackIcon: Icons.person_outline_rounded,
                                  ),
                                  Positioned(
                                    right: -4,
                                    bottom: -4,
                                    child: Container(
                                      width: 26,
                                      height: 26,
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
                                        size: 13,
                                        color: Color(0xFFF4FBF8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 19),
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: context.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '姓名',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            key: const ValueKey('new-contact-name'),
                            controller: _nameController,
                            textInputAction: TextInputAction.done,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _save(),
                            style: AppTextStyles.sans(
                              fontSize: 15,
                              color: context.ink,
                            ),
                            decoration: const InputDecoration(
                              hintText: '例如：林小满',
                              prefixIcon: Icon(
                                Icons.person_outline_rounded,
                                size: 18,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '关系',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 9),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final itemWidth = (constraints.maxWidth - 16) / 3;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _relations
                                    .map(
                                      (relation) => SizedBox(
                                        width: itemWidth,
                                        child: _ContactRelationChoice(
                                          label: relation,
                                          selected: _relation == relation,
                                          onTap: () => setState(
                                            () => _relation = relation,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const BrandSignoff(),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              child: PrimaryButton(label: '保存', onTap: _save),
            ),
          ],
        ),
      ),
    );
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showNotice(context, '请填写联系人姓名');
      return;
    }
    if (widget.existingNames.contains(name)) {
      showNotice(context, '「$name」已经在往来对象中');
      return;
    }
    _didSave = true;
    widget.onSave(
      ContactRecord(
        name: name,
        relation: _relation,
        initial: name.substring(name.length - 1),
        avatarIndex: name.hashCode.abs() % 6,
        subtitle: '新联系人 · 尚未往来',
        balance: '已两清',
        tone: BalanceTone.muted,
        avatarPath: _avatarPath,
      ),
    );
  }

  Future<void> _pickAvatar() async {
    try {
      final picked = await _avatarService.pickImages(limit: 1);
      if (!mounted || picked.isEmpty) return;
      final previous = _avatarPath;
      setState(() => _avatarPath = picked.first);
      if (previous != null) {
        File(previous).delete().then<void>((_) {}, onError: (_, _) {});
      }
    } catch (_) {
      if (mounted) showNotice(context, '无法读取头像，请检查相册权限');
    }
  }
}

class _ContactRelationChoice extends StatelessWidget {
  const _ContactRelationChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final relationColor = RelationStamp.colorFor(context, label);
    final fillAlpha = selected
        ? (context.isDark ? .26 : .17)
        : (context.isDark ? .11 : .07);
    return Material(
      key: ValueKey('contact-relation-$label'),
      color: Color.alphaBlend(
        relationColor.withValues(alpha: fillAlpha),
        context.card,
      ),
      shape: StadiumBorder(
        side: BorderSide(
          color: relationColor.withValues(alpha: selected ? .62 : .22),
          width: selected ? 1.2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          height: 40,
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.sans(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: relationColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ContactDetailPage extends StatefulWidget {
  const ContactDetailPage({
    super.key,
    required this.contact,
    required this.records,
    required this.onBack,
    required this.onOpenRecord,
    required this.onAddMemo,
  });

  final ContactRecord contact;
  final List<BorrowRecord> records;
  final VoidCallback onBack;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final ValueChanged<ContactMemo> onAddMemo;

  @override
  State<ContactDetailPage> createState() => _ContactDetailPageState();
}

class _ContactDetailPageState extends State<ContactDetailPage> {
  @override
  Widget build(BuildContext context) {
    final contact = widget.contact;
    final relatedRecords = widget.records
        .where((record) => record.who == contact.name)
        .toList();
    final itemRecords =
        relatedRecords.where((record) => record.kind == AssetKind.item).toList()
          ..sort((left, right) {
            if (left.isOpen != right.isOpen) return left.isOpen ? -1 : 1;
            return LedgerLogic.effectiveOccurredAt(right)
                .compareTo(LedgerLogic.effectiveOccurredAt(left));
          });
    final moneyRecords =
        relatedRecords
            .where((record) => record.kind == AssetKind.money)
            .toList()
          ..sort((left, right) {
            if (left.isOpen != right.isOpen) return left.isOpen ? -1 : 1;
            return LedgerLogic.effectiveOccurredAt(right)
                .compareTo(LedgerLogic.effectiveOccurredAt(left));
          });
    final lentItemCount = relatedRecords
        .where(
          (record) =>
              record.direction == RecordDirection.out &&
              record.kind == AssetKind.item,
        )
        .length;
    final lentMoneyCount = relatedRecords
        .where(
          (record) =>
              record.direction == RecordDirection.out &&
              record.kind == AssetKind.money,
        )
        .length;
    final borrowedItemCount = relatedRecords
        .where(
          (record) =>
              record.direction == RecordDirection.borrowed &&
              record.kind == AssetKind.item,
        )
        .length;
    final borrowedMoneyCount = relatedRecords
        .where(
          (record) =>
              record.direction == RecordDirection.borrowed &&
              record.kind == AssetKind.money,
        )
        .length;
    return LedgerScaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DetailHeader(title: '人情名片', onBack: widget.onBack),
              const SizedBox(height: 6),
              _ContactHeroCard(
                contact: contact,
                relatedCount: relatedRecords.length,
                lentItemCount: lentItemCount,
                lentMoneyCount: lentMoneyCount,
                borrowedItemCount: borrowedItemCount,
                borrowedMoneyCount: borrowedMoneyCount,
              ),
              const BrandSectionHeader(
                key: ValueKey('contact-item-records-header'),
                title: '物品往来',
              ),
              if (itemRecords.isEmpty)
                _ContactEmptyCard(
                  icon: Icons.inventory_2_outlined,
                  message: '暂时没有物品往来',
                ),
              ...itemRecords.map(
                (record) => _ContactItemRecordCard(
                  record: record,
                  onTap: () => widget.onOpenRecord(record),
                ),
              ),
              if (moneyRecords.isNotEmpty) ...[
                const BrandSectionHeader(
                  key: ValueKey('contact-money-records-header'),
                  title: '金钱往来',
                ),
                ...moneyRecords.map(
                  (record) => _ContactMoneyRecordCard(
                    record: record,
                    onTap: () => widget.onOpenRecord(record),
                  ),
                ),
              ],
              BrandSectionHeader(
                key: const ValueKey('contact-memo-header'),
                title: '人情备忘录',
                trailing: '添加',
                showTrailingChevron: false,
                onTrailingTap: _addMemo,
              ),
              _ContactMemoCard(memos: widget.contact.memos),
              const BrandSignoff(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addMemo() async {
    final result = await Navigator.of(context).push<ContactMemo>(
      MaterialPageRoute(
        builder: (routeContext) =>
            LedgerSurface(child: _MemoCreatePage(initialDate: DateTime.now())),
      ),
    );
    if (!mounted || result == null) return;
    widget.onAddMemo(result);
    if (mounted) showNotice(context, '人情备忘已添加');
  }
}

class _ContactHeroCard extends StatelessWidget {
  const _ContactHeroCard({
    required this.contact,
    required this.relatedCount,
    required this.lentItemCount,
    required this.lentMoneyCount,
    required this.borrowedItemCount,
    required this.borrowedMoneyCount,
  });

  final ContactRecord contact;
  final int relatedCount;
  final int lentItemCount;
  final int lentMoneyCount;
  final int borrowedItemCount;
  final int borrowedMoneyCount;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final ink = dark ? const Color(0xFFF1EEE2) : const Color(0xFF29342D);
    final muted = dark ? const Color(0xA6F1EEE2) : const Color(0xFF776D5C);
    final border = dark ? const Color(0xFF4C5B52) : const Color(0xFFC8B68C);
    final lentColor = dark ? const Color(0xFF7FD0B6) : const Color(0xFF2C7A66);
    final borrowedColor = dark
        ? const Color(0xFFE2BE78)
        : const Color(0xFFA85A3D);
    final sealColor = dark ? const Color(0xFFD47965) : const Color(0xFFB44B35);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF1D2923), Color(0xFF111916)]
              : const [Color(0xFFFCF6E8), Color(0xFFF0E2C5)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: border.withValues(alpha: .58)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? .24 : .1),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ContactCardFramePainter(
                  color: border.withValues(alpha: .54),
                ),
              ),
            ),
          ),
          Positioned(
            right: -30,
            bottom: -46,
            child: Icon(
              Icons.local_florist_outlined,
              size: 154,
              color: laceColor(context, dark),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: dark
                            ? Colors.white.withValues(alpha: .06)
                            : Colors.white.withValues(alpha: .52),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: border.withValues(alpha: .45),
                        ),
                      ),
                      child: AvatarBadge(
                        label: contact.initial,
                        paletteIndex: contact.avatarIndex,
                        size: 58,
                        radius: 18,
                        fontSize: 23,
                        imagePath: contact.avatarPath,
                        fallbackIcon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              RelationStamp(
                                key: const ValueKey('contact-detail-relation'),
                                relation: contact.relation,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  contact.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.serif(
                                    fontSize: 24,
                                    color: ink,
                                    letterSpacing: .06,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Icon(
                                Icons.local_florist_outlined,
                                size: 12,
                                color: sealColor.withValues(alpha: .7),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '共 $relatedCount 次往来',
                                style: AppTextStyles.sans(
                                  fontSize: 10,
                                  color: muted,
                                  letterSpacing: .03,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _ContactSeal(color: sealColor),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: SizedBox(
                    height: 1,
                    child: _ContactDottedRule(
                      color: border.withValues(alpha: .44),
                    ),
                  ),
                ),
                Text(
                  '借还明细',
                  style: AppTextStyles.serif(
                    fontSize: 10.5,
                    color: muted,
                    letterSpacing: .12,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: dark ? .035 : .32),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border.withValues(alpha: .4)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _ContactHistoryMetric(
                              key: const ValueKey('contact-lent-item-count'),
                              label: '借出物品',
                              value: '$lentItemCount 次',
                              color: lentColor,
                              labelColor: muted,
                            ),
                          ),
                          _ContactMetricDivider(color: border),
                          Expanded(
                            child: _ContactHistoryMetric(
                              key: const ValueKey('contact-lent-money-count'),
                              label: '借出金钱',
                              value: '$lentMoneyCount 次',
                              color: lentColor,
                              labelColor: muted,
                            ),
                          ),
                        ],
                      ),
                      _ContactMetricRule(color: border),
                      Row(
                        children: [
                          Expanded(
                            child: _ContactHistoryMetric(
                              key: const ValueKey(
                                'contact-borrowed-item-count',
                              ),
                              label: '借入物品',
                              value: '$borrowedItemCount 次',
                              color: borrowedColor,
                              labelColor: muted,
                            ),
                          ),
                          _ContactMetricDivider(color: border),
                          Expanded(
                            child: _ContactHistoryMetric(
                              key: const ValueKey(
                                'contact-borrowed-money-count',
                              ),
                              label: '借入金钱',
                              value: '$borrowedMoneyCount 次',
                              color: borrowedColor,
                              labelColor: muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color laceColor(BuildContext context, bool dark) {
    return (dark ? context.jade : context.cinnabar).withValues(
      alpha: dark ? .055 : .045,
    );
  }
}

class _ContactSeal extends StatelessWidget {
  const _ContactSeal({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.045,
      child: Container(
        width: 38,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .045),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: color.withValues(alpha: .62), width: 1.2),
        ),
        child: Center(
          child: Text(
            '人\n情',
            textAlign: TextAlign.center,
            style: AppTextStyles.serif(
              fontSize: 10,
              color: color,
              height: 1.05,
              letterSpacing: .1,
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactDottedRule extends StatelessWidget {
  const _ContactDottedRule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (index) => Container(width: 3, height: 1, color: color),
          ),
        );
      },
    );
  }
}

class _ContactMetricDivider extends StatelessWidget {
  const _ContactMetricDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 30, color: color.withValues(alpha: .34));
  }
}

class _ContactMetricRule extends StatelessWidget {
  const _ContactMetricRule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: color.withValues(alpha: .34),
    );
  }
}

class _ContactHistoryMetric extends StatelessWidget {
  const _ContactHistoryMetric({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.labelColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.sans(fontSize: 9, color: labelColor),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.mono(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactCardFramePainter extends CustomPainter {
  const _ContactCardFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(7, 7, size.width - 14, size.height - 14),
          const Radius.circular(17),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + 5).clamp(0.0, metric.length).toDouble();
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_ContactCardFramePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _ContactItemRecordCard extends StatelessWidget {
  const _ContactItemRecordCard({required this.record, required this.onTap});

  final BorrowRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outgoing = record.direction == RecordDirection.out;
    final accent = outgoing ? context.jade : context.gamboge;
    final imagePath = record.imagePaths.isEmpty
        ? null
        : record.imagePaths.first;
    final fallback = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      color: context.card2,
      child: ItemArt(
        artIndex: record.title.hashCode.abs() % ItemArt.iconCount,
        size: 25,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: ValueKey('contact-item-record-${record.id}'),
        color: context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: BorderSide(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 11, 12, 11),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: imagePath == null || imagePath.isEmpty
                      ? fallback
                      : Image(
                          image: ledgerImageProvider(imagePath),
                          width: 52,
                          height: 52,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => fallback,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusStamp(label: record.state, tone: record.tone),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              record.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.sans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: context.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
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
                          const SizedBox(width: 5),
                          Text(
                            '·',
                            style: AppTextStyles.sans(
                              fontSize: 10,
                              color: context.ink4,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              record.meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.sans(
                                fontSize: 10.5,
                                color: context.ink3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.ink4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContactMoneyRecordCard extends StatelessWidget {
  const _ContactMoneyRecordCard({required this.record, required this.onTap});

  final BorrowRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outgoing = record.direction == RecordDirection.out;
    final accent = outgoing ? context.jade : context.gamboge;
    final soft = outgoing ? context.jadeSoft : context.gambogeSoft;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: ValueKey('contact-money-record-${record.id}'),
        color: context.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: BorderSide(color: context.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    outgoing
                        ? Icons.north_east_rounded
                        : Icons.south_west_rounded,
                    size: 21,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            outgoing ? '我借出' : '我借入',
                            style: AppTextStyles.sans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              record.title.isEmpty ? '借款' : record.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.sans(
                                fontSize: 10.5,
                                color: context.ink4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          StatusStamp(label: record.state, tone: record.tone),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              record.meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.sans(
                                fontSize: 10.5,
                                color: context.ink3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      record.amount,
                      style: AppTextStyles.mono(
                        fontSize: 14,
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

class _ContactEmptyCard extends StatelessWidget {
  const _ContactEmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line2),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: context.jade.withValues(alpha: .52)),
          const SizedBox(width: 9),
          Text(
            message,
            style: AppTextStyles.sans(fontSize: 11.5, color: context.ink3),
          ),
        ],
      ),
    );
  }
}

String _formatMemoDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

class _MemoCreatePage extends StatefulWidget {
  const _MemoCreatePage({required this.initialDate});

  final DateTime initialDate;

  @override
  State<_MemoCreatePage> createState() => _MemoCreatePageState();
}

class _MemoCreatePageState extends State<_MemoCreatePage> {
  late DateTime _selectedDate;
  late final TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
    _contentController = TextEditingController();
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    DetailHeader(
                      title: '添加人情备忘',
                      onBack: () => Navigator.pop(context),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 19),
                      decoration: BoxDecoration(
                        color: context.card,
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: context.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '时间',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Material(
                            color: context.paper2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: context.line),
                            ),
                            child: InkWell(
                              key: const ValueKey('memo-date-field'),
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                height: 52,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_outlined,
                                        size: 17,
                                        color: context.jade,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        _formatMemoDate(_selectedDate),
                                        style: AppTextStyles.mono(
                                          fontSize: 13,
                                          color: context.ink,
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 19,
                                        color: context.ink4,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '内容',
                            style: AppTextStyles.sans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: context.ink3,
                              letterSpacing: .08,
                            ),
                          ),
                          const SizedBox(height: 7),
                          TextField(
                            key: const ValueKey('memo-content-field'),
                            controller: _contentController,
                            minLines: 6,
                            maxLines: 10,
                            maxLength: 300,
                            textAlignVertical: TextAlignVertical.top,
                            style: AppTextStyles.sans(
                              fontSize: 13.5,
                              color: context.ink2,
                              height: 1.7,
                            ),
                            decoration: const InputDecoration(
                              hintText: '写下这次想记住的人情与分寸',
                              counterText: '',
                              contentPadding: EdgeInsets.fromLTRB(
                                14,
                                11,
                                14,
                                11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const BrandSignoff(),
                  ],
                ),
              ),
            ),
            BottomActionBar(
              child: PrimaryButton(label: '保存备忘', onTap: _save),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => LedgerDatePickerSheet(
        title: '选择备忘日期',
        initialDate: _selectedDate,
        firstDate: DateTime(2000),
        lastDate: DateTime(now.year, now.month, now.day),
      ),
    );
    if (selected != null && mounted) {
      setState(() => _selectedDate = selected);
    }
  }

  void _save() {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      showNotice(context, '请填写备忘内容');
      return;
    }
    Navigator.pop(
      context,
      ContactMemo(time: _formatMemoDate(_selectedDate), content: content),
    );
  }
}

class _ContactMemoCard extends StatelessWidget {
  const _ContactMemoCard({required this.memos});

  final List<ContactMemo> memos;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.line),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -2,
            top: -8,
            child: Icon(
              Icons.format_quote_rounded,
              size: 54,
              color: context.jade.withValues(alpha: .06),
            ),
          ),
          if (memos.isEmpty)
            Text(
              '还没有人情备忘，点右上角添加',
              style: AppTextStyles.sans(fontSize: 11.5, color: context.ink4),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: memos
                  .map(
                    (memo) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (memo.time.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: context.jadeSoft,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: context.jade.withValues(alpha: .14),
                                ),
                              ),
                              child: Text(
                                memo.time,
                                style: AppTextStyles.mono(
                                  fontSize: 9.5,
                                  color: context.jade,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                          ],
                          Expanded(
                            child: Text(
                              memo.content,
                              style: AppTextStyles.sans(
                                fontSize: 11.8,
                                color: context.ink2,
                                height: 1.75,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}
