import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'data/ledger_cloud_codec.dart';
import 'data/ledger_logic.dart';
import 'data/ledger_repository.dart';
import 'models.dart';
import 'screens/all_records.dart';
import 'screens/detail_mine.dart';
import 'screens/home_quick.dart';
import 'screens/items_contacts.dart';
import 'screens/splash_login.dart';
import 'services/api/api_client.dart';
import 'services/app_services.dart';
import 'services/app_session.dart';
import 'services/app_update.dart';
import 'services/due_notification_service.dart';
import 'services/guest_ledger_store.dart';
import 'services/ledger_cloud_store.dart';
import 'services/protocol_service.dart';
import 'services/reminder_preferences.dart';
import 'theme.dart';
import 'widgets/common.dart';
import 'widgets/app_update_dialog.dart';
import 'widgets/legal_consent_dialog.dart';

class AppFlow extends StatefulWidget {
  const AppFlow({
    super.key,
    required this.services,
    required this.darkMode,
    required this.onDarkModeChanged,
  });

  final AppServices services;
  final bool darkMode;
  final ValueChanged<bool> onDarkModeChanged;

  @override
  State<AppFlow> createState() => _AppFlowState();
}

class _AppFlowState extends State<AppFlow> with WidgetsBindingObserver {
  static const _startAtLogin = bool.fromEnvironment('SHJJ_START_AT_LOGIN');
  static const _startAtHome = bool.fromEnvironment('SHJJ_START_AT_HOME');
  static const _startTab = String.fromEnvironment('SHJJ_START_TAB');
  AppScreen _screen = _startAtHome
      ? AppScreen.shell
      : _startAtLogin
      ? AppScreen.login
      : AppScreen.splash;
  MainTab _tab = switch (_startTab) {
    'items' => MainTab.items,
    'mine' => MainTab.mine,
    _ => MainTab.home,
  };
  HomeFilter _homeFilter = HomeFilter.all;
  QuickQuadrant _quadrant = QuickQuadrant.lendItem;
  List<BorrowRecord> _records = List.of(SampleData.records);
  List<LibraryItem> _items = List.of(SampleData.items);
  List<ContactRecord> _contacts = List.of(SampleData.contacts);
  LibraryItem _selectedItem = SampleData.items.first;
  ContactRecord _selectedContact = SampleData.contacts.first;
  LibraryItem? _editingItem;
  BorrowRecord _selectedRecord = SampleData.records.first;
  LegalDocumentType _legalDocumentType = LegalDocumentType.privacy;
  String? _initialItemName;
  BorrowRecord? _editingRecord;
  BorrowRecord? _templateRecord;
  final List<BorrowRecord> _recordDetailStack = [];
  final List<({AppScreen screen, MainTab tab})> _navigationStack = [];
  AppScreen _quickBackScreen = AppScreen.shell;
  final LedgerRepository _repository = LedgerRepository();
  final DueNotificationService _notifications = DueNotificationService();
  final AppSession _session = AppSession();
  late final GuestLedgerStore _guestStore;
  late final LedgerCloudStore _cloudStore;
  bool _notificationPermissionGranted = false;
  bool _bootstrapping = true;
  int _reminderLeadDays = ReminderPreferences.defaultLeadDays;
  bool _updateCheckStarted = false;
  final Map<String, Map<String, DateTime>> _deleted = {};
  Timer? _cloudPushTimer;
  Timer? _midnightRefreshTimer;
  bool _cloudSyncing = false;
  bool _cloudApplying = false;
  bool _cloudPending = false;
  bool _cloudFailureNotified = false;
  bool _legalConsentCheckScheduled = false;
  String? _cloudError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _guestStore = GuestLedgerStore();
    _cloudStore = LedgerCloudStore(widget.services.config);
    _notifications.setReminderLeadDays(_reminderLeadDays);
    unawaited(_bootstrap());
    unawaited(_loadReminderPreferences());
    _scheduleLegalConsentCheck();
    _scheduleStatusRefresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cloudPushTimer?.cancel();
    _midnightRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused ||
            state == AppLifecycleState.detached) &&
        _session.loggedIn) {
      unawaited(_pushCloud());
    }
    if (state == AppLifecycleState.resumed) {
      _refreshRecordStatuses();
    }
  }

  Future<void> _bootstrap() async {
    await _session.restore();
    if (_session.loggedIn) {
      _repository.useAccount(_session.phone);
      _repository.setLocalPersist(true);
      await _guestStore.clear();
      _cloudPending = await _cloudStore.hasPendingChanges(_session.phone);
      final local = await _repository.load();
      if (!mounted) return;
      widget.services.api.token = _session.token;
      if (local.snapshot != null) {
        _applySnapshot(local.snapshot!);
      } else {
        _clearLedger();
      }
      setState(() {
        _bootstrapping = false;
        _screen = AppScreen.shell;
        _tab = MainTab.home;
      });
      await _refreshLoggedInLedger();
    } else {
      _repository.useAccount(null);
      _repository.setLocalPersist(false);
      await _repository.clearGuestScope();
      final cached = await _guestStore.load();
      if (!mounted) return;
      _applySnapshot(cached ?? _sampleSnapshot);
      setState(() => _bootstrapping = false);
    }
    unawaited(_prepareNotifications());
  }

  Future<void> _refreshLoggedInLedger() async {
    try {
      final detail = await widget.services.auth.userDetail();
      await _session.updateUser(RemoteUserProfile.fromJson(detail));
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _session.clear();
        widget.services.api.token = null;
        if (mounted) {
          setState(() {
            _navigationStack.clear();
            _screen = AppScreen.login;
          });
        }
        return;
      }
    } on Object {
      // Keep the cached profile when the profile endpoint is temporarily unavailable.
    }
    await _pullCloud();
    _scheduleUpdateCheck();
  }

  void _scheduleLegalConsentCheck() {
    if (_legalConsentCheckScheduled) return;
    _legalConsentCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showLegalConsentIfNeeded());
    });
  }

  Future<void> _showLegalConsentIfNeeded() async {
    if (await widget.services.protocols.hasAcceptedCurrentVersion()) return;
    if (!mounted) return;
    final accepted = await showLegalConsentDialog(
      context,
      loadProtocol: widget.services.loadProtocol,
    );
    if (!accepted || !mounted) return;
    await widget.services.protocols.acceptCurrentVersion();
  }

  LedgerSnapshot _snapshot() => LedgerSnapshot(
    records: _records,
    items: _items,
    contacts: _contacts,
    deleted: {
      for (final entry in _deleted.entries)
        entry.key: Map<String, DateTime>.from(entry.value),
    },
  );

  void _applySnapshot(LedgerSnapshot snapshot) {
    final records = LedgerLogic.refreshRecordStatuses(
      LedgerLogic.ensureUniqueRecordIds(snapshot.records),
    );
    setState(() {
      _records = records;
      _items = snapshot.items;
      _contacts = LedgerLogic.recomputeContacts(
        contacts: snapshot.contacts,
        records: records,
      );
      _deleted
        ..clear()
        ..addAll({
          for (final entry in snapshot.deleted.entries)
            entry.key: Map<String, DateTime>.from(entry.value),
        });
      _selectedRecord = _records.isEmpty
          ? SampleData.records.first
          : _records.first;
      _selectedItem = _items.isEmpty ? SampleData.items.first : _items.first;
      _selectedContact = _contacts.isEmpty
          ? SampleData.contacts.first
          : _contacts.first;
    });
  }

  void _clearLedger() {
    setState(() {
      _records = [];
      _items = [];
      _contacts = [];
      _deleted.clear();
      _selectedRecord = SampleData.records.first;
      _selectedItem = SampleData.items.first;
      _selectedContact = SampleData.contacts.first;
    });
  }

  Future<void> _pullCloud({bool? merge}) async {
    if (!_session.loggedIn || _cloudSyncing) return;
    _cloudSyncing = true;
    _cloudError = null;
    if (mounted) setState(() {});
    try {
      final remote = await _cloudStore.load(_session.phone);
      if (remote == null) {
        await _pushCloudToServer();
        return;
      }
      final incoming = LedgerCloudCodec.decode(remote);
      final useMerge = merge ?? _cloudPending;
      final snapshot = useMerge
          ? LedgerCloudCodec.merge(incoming, _snapshot())
          : incoming;
      _cloudApplying = true;
      _applySnapshot(snapshot);
      _cloudApplying = false;
      if (useMerge) {
        await _pushCloudToServer();
      } else {
        _cloudPending = false;
        await _cloudStore.clearPending(_session.phone);
        await _repository.save(_snapshot());
      }
      _cloudFailureNotified = false;
      if (mounted) setState(() {});
    } on Object catch (error) {
      _cloudApplying = false;
      _cloudError = error.toString();
      if (mounted) {
        setState(() {});
        _notifyCloudFailure();
      }
    } finally {
      _cloudSyncing = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _pushCloud() async {
    if (!_session.loggedIn || _cloudApplying) return;
    _cloudPushTimer?.cancel();
    _cloudSyncing = true;
    _cloudError = null;
    if (mounted) setState(() {});
    try {
      await _pushCloudToServer();
      _cloudFailureNotified = false;
    } catch (error) {
      _cloudError = error.toString();
      if (mounted) _notifyCloudFailure();
    } finally {
      _cloudSyncing = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _pushCloudToServer() async {
    if (!_session.loggedIn) return;
    final localSnapshot = _snapshot();
    final cloudSnapshot = await _materializeCloudMedia(localSnapshot);
    await _cloudStore.save(
      _session.phone,
      LedgerCloudCodec.encode(cloudSnapshot),
    );
    _cloudApplying = true;
    try {
      _applySnapshot(cloudSnapshot);
    } finally {
      _cloudApplying = false;
    }
    await _repository.save(_snapshot());
    await _deleteLocalMedia(localSnapshot);
    _cloudError = null;
    _cloudPending = false;
    await _cloudStore.clearPending(_session.phone);
  }

  Future<LedgerSnapshot> _materializeCloudMedia(LedgerSnapshot snapshot) async {
    final records = <BorrowRecord>[];
    for (final record in snapshot.records) {
      final paths = <String>[];
      for (final path in record.imagePaths) {
        paths.add(await widget.services.files.uploadPath(path));
      }
      records.add(record.copyWith(imagePaths: paths));
    }
    final contacts = <ContactRecord>[];
    for (final contact in snapshot.contacts) {
      final avatar = contact.avatarPath;
      contacts.add(
        avatar == null || avatar.isEmpty
            ? contact
            : contact.copyWith(
                avatarPath: await widget.services.files.uploadPath(avatar),
              ),
      );
    }
    final items = <LibraryItem>[];
    for (final item in snapshot.items) {
      final image = item.imagePath;
      items.add(
        image == null || image.isEmpty
            ? item
            : item.copyWith(
                imagePath: await widget.services.files.uploadPath(image),
              ),
      );
    }
    return LedgerSnapshot(
      records: records,
      items: items,
      contacts: contacts,
      deleted: snapshot.deleted,
    );
  }

  Future<void> _deleteLocalMedia(LedgerSnapshot snapshot) async {
    final paths = <String>{
      for (final record in snapshot.records) ...record.imagePaths,
      for (final contact in snapshot.contacts)
        if (contact.avatarPath != null) contact.avatarPath!,
      for (final item in snapshot.items)
        if (item.imagePath != null) item.imagePath!,
    };
    for (final path in paths) {
      if (path.startsWith('http://') || path.startsWith('https://')) continue;
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on Object {
        // Cache cleanup must not invalidate a successful cloud save.
      }
    }
  }

  void _cleanupMedia(Iterable<String> candidates) {
    final referenced = <String>{
      for (final record in _records) ...record.imagePaths,
      for (final contact in _contacts)
        if (contact.avatarPath != null) contact.avatarPath!,
      for (final item in _items)
        if (item.imagePath != null) item.imagePath!,
    };
    for (final path in candidates.toSet()) {
      if (!_isLocalMediaPath(path) || referenced.contains(path)) {
        continue;
      }
      unawaited(_deleteMediaFile(path));
    }
  }

  Future<void> _deleteMediaFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on Object {
      // A stale cache file must not block the ledger update.
    }
  }

  bool _isLocalMediaPath(String path) {
    return path.isNotEmpty &&
        !path.startsWith('http://') &&
        !path.startsWith('https://');
  }

  void _scheduleCloudPush() {
    if (!_session.loggedIn || _cloudApplying) return;
    _cloudPushTimer?.cancel();
    _cloudPushTimer = Timer(
      const Duration(milliseconds: 900),
      () => unawaited(_pushCloud()),
    );
  }

  void _scheduleStatusRefresh() {
    _midnightRefreshTimer?.cancel();
    final now = DateTime.now();
    final nextRefresh = DateTime(now.year, now.month, now.day + 1, 0, 5);
    _midnightRefreshTimer = Timer(nextRefresh.difference(now), () {
      _refreshRecordStatuses();
    });
  }

  void _refreshRecordStatuses() {
    final refreshed = LedgerLogic.refreshRecordStatuses(_records);
    var changed = refreshed.length != _records.length;
    if (!changed) {
      for (var index = 0; index < refreshed.length; index++) {
        final before = _records[index];
        final after = refreshed[index];
        if (before.id != after.id ||
            before.meta != after.meta ||
            before.state != after.state ||
            before.tone != after.tone) {
          changed = true;
          break;
        }
      }
    }
    if (!changed) {
      _scheduleStatusRefresh();
      return;
    }
    setState(() {
      _records = refreshed;
      _contacts = LedgerLogic.recomputeContacts(
        contacts: _contacts,
        records: refreshed,
      );
      final selectedIndex = refreshed.indexWhere(
        (record) => record.id == _selectedRecord.id,
      );
      _selectedRecord = selectedIndex >= 0
          ? refreshed[selectedIndex]
          : refreshed.isEmpty
          ? SampleData.records.first
          : refreshed.first;
      for (var index = 0; index < _recordDetailStack.length; index++) {
        final recordId = _recordDetailStack[index].id;
        final refreshedIndex = refreshed.indexWhere(
          (record) => record.id == recordId,
        );
        if (refreshedIndex >= 0) {
          _recordDetailStack[index] = refreshed[refreshedIndex];
        }
      }
    });
    _persistLedger();
    if (_notificationPermissionGranted) {
      unawaited(_notifications.syncAll(_records));
    }
    _scheduleStatusRefresh();
  }

  void _markDeleted(String collection, String key) {
    (_deleted[collection] ??= {})[key] = DateTime.now();
  }

  void _restoreDeleted(String collection, String key) {
    final values = _deleted[collection];
    values?.remove(key);
    if (values?.isEmpty ?? false) _deleted.remove(collection);
  }

  Future<void> _prepareNotifications() async {
    _notifications.setReminderLeadDays(_reminderLeadDays);
    await _notifications.initialize();
    final granted = await _notifications.hasPermission();
    if (mounted && granted != _notificationPermissionGranted) {
      setState(() => _notificationPermissionGranted = granted);
    }
    if (granted) {
      await _notifications.syncAll(_records);
    }
  }

  Future<void> _loadReminderPreferences() async {
    final days = await ReminderPreferences.load();
    _notifications.setReminderLeadDays(days);
    if (!mounted) return;
    setState(() => _reminderLeadDays = days);
    if (_notificationPermissionGranted) {
      await _notifications.syncAll(_records);
    }
  }

  Future<void> _setReminderLeadDays(int days) async {
    if (days == _reminderLeadDays) return;
    await ReminderPreferences.save(days);
    _notifications.setReminderLeadDays(days);
    if (!mounted) return;
    setState(() => _reminderLeadDays = days);
    if (_notificationPermissionGranted) {
      await _notifications.syncAll(_records);
    }
    _showNoticeAfterFrame(days == 0 ? '提醒已设为当天' : '提醒已设为提前 $days 天');
  }

  Future<void> _setNotificationsEnabled(bool enabled) async {
    if (!enabled) {
      await _notifications.cancelAll();
      if (!mounted) return;
      setState(() => _notificationPermissionGranted = false);
      _showNoticeAfterFrame('到期通知已关闭');
      return;
    }
    final granted = await _notifications.requestPermission();
    if (!mounted) return;
    setState(() => _notificationPermissionGranted = granted);
    if (granted) {
      await _notifications.syncAll(_records);
      if (mounted) _showNoticeAfterFrame('到期通知已开启');
    } else if (mounted) {
      _showNoticeAfterFrame('请在系统设置中允许拾花借记发送通知');
    }
  }

  void _persistLedger() {
    final snapshot = _snapshot();
    if (_session.loggedIn) {
      unawaited(_persistLoggedInSnapshot(snapshot));
    } else {
      unawaited(_guestStore.save(snapshot));
    }
  }

  Future<void> _persistLoggedInSnapshot(LedgerSnapshot snapshot) async {
    if (!_session.loggedIn) return;
    await _cloudStore.markPending(_session.phone);
    _cloudPending = true;
    await _repository.save(snapshot);
    if (!_session.loggedIn || !mounted) return;
    _scheduleCloudPush();
  }

  void _notifyCloudFailure() {
    if (_cloudFailureNotified || !mounted) return;
    _cloudFailureNotified = true;
    _showNoticeAfterFrame('网络不稳定，修改已保存在本机');
  }

  void _saveEntry(QuickEntryResult entry) {
    final existing = _editingRecord;
    if (existing == null &&
        !_session.loggedIn &&
        entry.quadrant.isItem &&
        _guestItemRecordCount >= 3) {
      _showNoticeAfterFrame('游客最多记录 3 次物品借用，登录后可不限次数');
      return;
    }
    final contacts = _contacts;
    var record = existing == null
        ? LedgerLogic.createRecord(entry: entry, contacts: contacts)
        : LedgerLogic.editRecord(
            existing: existing,
            entry: entry,
            contacts: contacts,
          );
    record = LedgerLogic.refreshRecordStatus(record);
    setState(() {
      _contacts = contacts;
      if (existing == null) {
        _records = [record, ..._records];
      } else {
        final index = _records.indexWhere((item) => item.id == existing.id);
        if (index >= 0) {
          _records = [..._records]..[index] = record;
        }
        if (existing.kind == AssetKind.item) {
          _items = LedgerLogic.syncItemOnDelete(
            items: _items,
            record: existing,
          );
        }
      }
      _items = LedgerLogic.syncItemOnCreate(items: _items, entry: entry);
      _contacts = LedgerLogic.recomputeContacts(
        contacts: _contacts,
        records: _records,
      );
      _selectedRecord = record;
      if (_recordDetailStack.isNotEmpty) {
        _recordDetailStack[_recordDetailStack.length - 1] = record;
      }
      _editingRecord = null;
      _templateRecord = null;
    });
    _persistLedger();
    if (_notificationPermissionGranted) {
      unawaited(_notifications.syncAll(_records));
    }
    if (existing == null) {
      _openShell(MainTab.home, notice: '已记下 · 与${entry.contactName}的往来');
    } else {
      setState(() => _screen = _quickBackScreen);
      _showNoticeAfterFrame('记录已更新');
    }
  }

  int get _guestItemRecordCount => _records
      .where(
        (record) =>
            record.kind == AssetKind.item && !record.id.startsWith('sample-'),
      )
      .length;

  void _editRecord(BorrowRecord record) {
    setState(() {
      _editingRecord = record;
      _templateRecord = null;
      _initialItemName = null;
      _quickBackScreen = AppScreen.recordDetail;
      _quadrant = switch ((record.direction, record.kind)) {
        (RecordDirection.borrowed, AssetKind.item) => QuickQuadrant.borrowItem,
        (RecordDirection.borrowed, _) => QuickQuadrant.borrowCash,
        (_, AssetKind.item) => QuickQuadrant.lendItem,
        _ => QuickQuadrant.lendCash,
      };
      _screen = AppScreen.quick;
    });
  }

  void _repeatRecord(BorrowRecord record) {
    setState(() {
      _editingRecord = null;
      _templateRecord = record;
      _initialItemName = record.kind == AssetKind.item
          ? record.itemId ?? record.title.replaceAll(RegExp(r'[《》]'), '')
          : null;
      _quickBackScreen = AppScreen.recordDetail;
      _quadrant = switch ((record.direction, record.kind)) {
        (RecordDirection.borrowed, AssetKind.item) => QuickQuadrant.borrowItem,
        (RecordDirection.borrowed, _) => QuickQuadrant.borrowCash,
        (_, AssetKind.item) => QuickQuadrant.lendItem,
        _ => QuickQuadrant.lendCash,
      };
      _screen = AppScreen.quick;
    });
  }

  void _extendRecord(BorrowRecord record, DateTime dueAt) {
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return;
    final dateLabel =
        '${dueAt.year}-${dueAt.month.toString().padLeft(2, '0')}-${dueAt.day.toString().padLeft(2, '0')}';
    final updated = LedgerLogic.refreshRecordStatus(
      LedgerLogic.extendDueDate(record, dueAt, dateLabel: dateLabel),
    );
    setState(() {
      _records = [..._records]..[index] = updated;
      _selectedRecord = updated;
      if (_recordDetailStack.isNotEmpty) {
        _recordDetailStack[_recordDetailStack.length - 1] = updated;
      }
    });
    _persistLedger();
    if (_notificationPermissionGranted) {
      unawaited(_notifications.syncRecord(updated));
    }
    _showNoticeAfterFrame('已续借至 $dateLabel');
  }

  void _settleRecord(BorrowRecord record, SettlementType type) {
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return;
    final updated = LedgerLogic.settle(record, type);
    setState(() {
      _records = [..._records]..[index] = updated;
      _items = LedgerLogic.syncItemOnSettlement(
        items: _items,
        record: record,
        type: type,
      );
      _contacts = LedgerLogic.recomputeContacts(
        contacts: _contacts,
        records: _records,
      );
      _selectedRecord = updated;
      if (_recordDetailStack.isNotEmpty) {
        _recordDetailStack[_recordDetailStack.length - 1] = updated;
      }
    });
    _persistLedger();
    unawaited(_notifications.cancelFor(record));
    _showNoticeAfterFrame(switch (type) {
      SettlementType.returned => '已拾回 · ${record.title} 已归还',
      SettlementType.offsetByFavor => '已抵消 · 这段往来暖和地两清了',
      SettlementType.gifted =>
        record.kind == AssetKind.money ? '已免除 · 这笔款项不再计入往来' : '已归档 · 这件物品转为了赠予',
    });
  }

  void _updateReturnDetails(
    BorrowRecord record,
    List<String> imagePaths,
    String note,
  ) {
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return;
    final previousImages = record.imagePaths;
    final lendImages = record.lendImagePaths.isNotEmpty
        ? record.lendImagePaths
        : record.imagePaths;
    final combinedImages = <String>{...lendImages, ...imagePaths}.toList();
    final now = DateTime.now();
    final updated = record.copyWith(
      imagePaths: List.unmodifiable(combinedImages),
      lendImagePaths: lendImages,
      returnImagePaths: List.unmodifiable(imagePaths),
      note: note,
      events: [
        ...record.events,
        RecordEvent(
          type: RecordEventType.edited,
          at: now,
          detail: '补充了归还照片与备注',
        ),
      ],
      updatedAt: now,
    );
    setState(() {
      _records = [..._records]..[index] = updated;
      _selectedRecord = updated;
      if (_recordDetailStack.isNotEmpty) {
        _recordDetailStack[_recordDetailStack.length - 1] = updated;
      }
    });
    _cleanupMedia(previousImages);
    _persistLedger();
    _showNoticeAfterFrame('归还信息已保存');
  }

  void _updateItem(LibraryItem updated) {
    final previousName = _selectedItem.name;
    final index = _items.indexWhere((item) => item.name == previousName);
    if (index < 0) return;
    final previousImage = _items[index].imagePath;
    if (updated.name != previousName &&
        _items.any((item) => item.name == updated.name)) {
      _showNoticeAfterFrame('「${updated.name}」已经在物品库中');
      return;
    }
    final nextItem = updated.copyWith(updatedAt: DateTime.now());
    setState(() {
      _items = [..._items]..[index] = nextItem;
      _selectedItem = nextItem;
      if (nextItem.name != previousName) {
        _markDeleted('items', previousName);
        final normalizedOldName = previousName.trim();
        _records = _records.map((record) {
          final normalizedTitle = record.title
              .replaceAll(RegExp(r'[《》]'), '')
              .trim();
          if (record.itemId != previousName &&
              normalizedTitle != normalizedOldName) {
            return record;
          }
          final bookTitle =
              record.title.startsWith('《') && record.title.endsWith('》');
          return record.copyWith(
            itemId: nextItem.name,
            title: bookTitle ? '《${nextItem.name}》' : nextItem.name,
            updatedAt: DateTime.now(),
          );
        }).toList();
        final selectedIndex = _records.indexWhere(
          (record) => record.id == _selectedRecord.id,
        );
        if (selectedIndex >= 0) {
          _selectedRecord = _records[selectedIndex];
        }
      }
      _restoreDeleted('items', nextItem.name);
    });
    if (previousImage != null) _cleanupMedia([previousImage]);
    _persistLedger();
    _showNoticeAfterFrame('物品资料已更新');
  }

  void _createItem(LibraryItem item) {
    final existing = _items.indexWhere((entry) => entry.name == item.name);
    if (existing >= 0) {
      _showNoticeAfterFrame('「${item.name}」已经在物品库中');
      return;
    }
    final nextItem = item.copyWith(updatedAt: DateTime.now());
    setState(() {
      _items = [nextItem, ..._items];
      _restoreDeleted('items', nextItem.name);
      _navigationStack.clear();
      _editingItem = null;
      _tab = MainTab.items;
      _screen = AppScreen.shell;
    });
    _persistLedger();
    _showNoticeAfterFrame('「${item.name}」已加入物品库');
  }

  void _saveItemPage(LibraryItem item) {
    final editingItem = _editingItem;
    if (editingItem == null) {
      _createItem(item);
      return;
    }
    _updateItem(item);
    setState(() => _editingItem = null);
    _goBack(fallbackTab: MainTab.items);
  }

  void _openContacts() {
    _pushScreen(AppScreen.contacts, tab: MainTab.mine);
  }

  void _openProfileEdit() {
    if (!_session.loggedIn) return;
    _pushScreen(AppScreen.profileEdit, tab: MainTab.mine);
  }

  String? _avatarPathForContact(String name) {
    for (final contact in _contacts) {
      if (contact.name == name) return contact.avatarPath;
    }
    return null;
  }

  Future<void> _saveProfile(String nickName, String? avatarPath) async {
    final remoteAvatar = avatarPath == null || avatarPath.isEmpty
        ? null
        : avatarPath.startsWith('http://') || avatarPath.startsWith('https://')
        ? avatarPath
        : await widget.services.files.uploadPath(avatarPath);
    await widget.services.profile.updateUserInfo(
      nickName: nickName,
      avatarUrl: remoteAvatar ?? '',
    );
    final raw = {
      ...?_session.user?.raw,
      'nickName': nickName,
      'pic': remoteAvatar ?? '',
    };
    await _session.updateUser(
      RemoteUserProfile(
        displayName: nickName,
        avatarUrl: remoteAvatar,
        raw: raw,
      ),
    );
    if (avatarPath != null && _isLocalMediaPath(avatarPath)) {
      unawaited(_deleteMediaFile(avatarPath));
    }
    if (!mounted) return;
    _goBack(fallbackTab: MainTab.mine);
    _showNoticeAfterFrame('个人资料已更新');
  }

  void _saveContact(ContactRecord contact) {
    if (!_addContactToLedger(contact)) return;
    _goBack(fallbackTab: MainTab.mine);
  }

  bool _addContactToLedger(ContactRecord contact) {
    if (_contacts.any((entry) => entry.name == contact.name)) {
      _showNoticeAfterFrame('「${contact.name}」已经在往来对象中');
      return false;
    }
    final nextContact = contact.copyWith(updatedAt: DateTime.now());
    setState(() {
      _restoreDeleted('contacts', nextContact.name);
      _contacts = LedgerLogic.recomputeContacts(
        contacts: [..._contacts, nextContact],
        records: _records,
      );
      _selectedContact = _contacts.last;
    });
    _persistLedger();
    _showNoticeAfterFrame('已新增联系人「${contact.name}」');
    return true;
  }

  void _addContactMemo(ContactRecord contact, ContactMemo memo) {
    final index = _contacts.indexWhere((item) => item.name == contact.name);
    if (index < 0) return;
    final updated = contact.copyWith(
      memos: [memo, ...contact.memos],
      updatedAt: DateTime.now(),
    );
    setState(() {
      _contacts = [..._contacts]..[index] = updated;
      _selectedContact = updated;
    });
    _persistLedger();
  }

  Future<ContactRecord?> _createContactFromQuick() {
    final existingNames = _contacts.map((contact) => contact.name).toSet();
    return Navigator.of(context).push<ContactRecord>(
      MaterialPageRoute(
        builder: (routeContext) => LedgerSurface(
          child: ContactCreatePage(
            key: const ValueKey('quick-contact-create'),
            existingNames: existingNames,
            onBack: () => Navigator.of(routeContext).pop(),
            onSave: (contact) {
              if (_addContactToLedger(contact)) {
                Navigator.of(routeContext).pop(contact);
              }
            },
          ),
        ),
      ),
    );
  }

  void _deleteItem() {
    final name = _selectedItem.name;
    final image = _selectedItem.imagePath;
    setState(() {
      _markDeleted('items', name);
      _items = _items.where((item) => item.name != name).toList();
      _editingItem = null;
      _navigationStack.clear();
      _screen = AppScreen.shell;
      _tab = MainTab.items;
    });
    if (image != null) _cleanupMedia([image]);
    _persistLedger();
    _showNoticeAfterFrame('「$name」已从物品库移除');
  }

  void _deleteRecord(BorrowRecord record) {
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return;
    final previousItems = _items;
    final previousImages = record.imagePaths;
    setState(() {
      _markDeleted('records', record.id);
      _records = [..._records]..removeAt(index);
      _items = LedgerLogic.syncItemOnDelete(items: _items, record: record);
      _contacts = LedgerLogic.recomputeContacts(
        contacts: _contacts,
        records: _records,
      );
      _selectedRecord = _records.isEmpty
          ? SampleData.records.first
          : _records.first;
      _recordDetailStack.clear();
      _navigationStack.clear();
      _screen = AppScreen.shell;
      _tab = MainTab.home;
    });
    if (previousImages.any(_isLocalMediaPath)) {
      Future<void>.delayed(const Duration(seconds: 5), () {
        _cleanupMedia(previousImages);
      });
    }
    _persistLedger();
    unawaited(_notifications.cancelFor(record));
    showNotice(
      context,
      '已删除「${record.title}」',
      actionLabel: '撤销',
      duration: const Duration(seconds: 4),
      onAction: () {
        if (!mounted) return;
        final insertAt = index.clamp(0, _records.length);
        setState(() {
          _restoreDeleted('records', record.id);
          _records = [..._records]..insert(insertAt, record);
          _items = previousItems;
          _contacts = LedgerLogic.recomputeContacts(
            contacts: _contacts,
            records: _records,
          );
          _selectedRecord = record;
        });
        _persistLedger();
        if (_notificationPermissionGranted) {
          unawaited(_notifications.syncRecord(record));
        }
      },
    );
  }

  Future<void> _completeLogin(LoginResult result) async {
    await _guestStore.clear();
    widget.services.api.token = result.token;
    await _session.save(
      token: result.token,
      phone: result.phone,
      user: result.user,
    );
    _repository.useAccount(result.phone);
    _repository.setLocalPersist(true);
    await _repository.clear();
    _applySnapshot(const LedgerSnapshot(records: [], items: [], contacts: []));
    await _repository.clearGuestScope();
    _cloudPending = false;
    await _cloudStore.clearPending(result.phone);
    if (!mounted) return;
    _openShell(MainTab.home);
    await _pullCloud(merge: false);
    _scheduleUpdateCheck();
  }

  Future<void> _enterGuestMode() async {
    _cloudPushTimer?.cancel();
    await _session.clear();
    widget.services.api.token = null;
    _cloudPending = false;
    _repository.useAccount(null);
    _repository.setLocalPersist(false);
    await _repository.clearGuestScope();
    final cached = await _guestStore.load();
    _applySnapshot(cached ?? _sampleSnapshot);
    if (mounted) {
      _openShell(MainTab.home, notice: '游客模式数据仅在本次使用中保留');
    }
  }

  Future<void> _logout() async {
    if (_session.loggedIn) {
      await _pushCloud();
      if (_cloudError != null) {
        if (mounted) _showNoticeAfterFrame('账本尚未同步，暂时无法退出登录');
        return;
      }
      try {
        await widget.services.auth.logout();
      } on Object {
        // Local logout still succeeds when the remote session is unavailable.
      }
    }
    final previousPhone = _session.phone;
    _cloudPushTimer?.cancel();
    await _session.clear();
    widget.services.api.token = null;
    _cloudPending = false;
    if (previousPhone.isNotEmpty) {
      _repository.setLocalPersist(true);
      _repository.useAccount(previousPhone);
      await _repository.clear();
    }
    _repository.setLocalPersist(false);
    _repository.useAccount(null);
    _applySnapshot(_sampleSnapshot);
    if (!mounted) return;
    setState(() {
      _navigationStack.clear();
      _screen = AppScreen.login;
      _tab = MainTab.home;
    });
  }

  LedgerSnapshot get _sampleSnapshot => LedgerSnapshot(
    records: List.of(SampleData.records),
    items: List.of(SampleData.items),
    contacts: List.of(SampleData.contacts),
  );

  Future<void> _deleteAccount() async {
    if (_session.loggedIn) {
      try {
        await widget.services.config.saveUserConfig(
          LedgerCloudStore.configKeyFor(_session.phone),
          'null',
        );
        await widget.services.auth.destroyUser();
      } on Object catch (error) {
        if (mounted) _showNoticeAfterFrame('注销失败：$error');
        return;
      }
    }
    final cleared = await _repository.clear();
    if (!mounted) return;
    if (!cleared) {
      _showNoticeAfterFrame('无法清除本机账本，请重试');
      return;
    }
    await _session.clear();
    widget.services.api.token = null;
    _repository.setLocalPersist(false);
    _repository.useAccount(null);
    await _repository.clearGuestScope();
    await _guestStore.clear();
    setState(() {
      _records = [];
      _items = [];
      _contacts = [];
      _deleted.clear();
      _selectedRecord = SampleData.records.first;
      _selectedItem = SampleData.items.first;
      _selectedContact = SampleData.contacts.first;
      _navigationStack.clear();
      _screen = AppScreen.login;
      _tab = MainTab.home;
    });
    unawaited(_notifications.syncAll(const []));
    _showNoticeAfterFrame('账号已注销，本机账本数据已清除');
  }

  void _openShell(MainTab tab, {String? notice}) {
    setState(() {
      _tab = tab;
      _screen = AppScreen.shell;
      _navigationStack.clear();
      _initialItemName = null;
      _editingRecord = null;
      _templateRecord = null;
    });
    unawaited(_prepareNotifications());
    _scheduleUpdateCheck();
    if (notice != null) {
      _showNoticeAfterFrame(notice);
    }
  }

  void _pushScreen(AppScreen screen, {MainTab? tab}) {
    setState(() {
      _navigationStack.add((screen: _screen, tab: _tab));
      _screen = screen;
      if (tab != null) _tab = tab;
    });
  }

  void _goBack({MainTab fallbackTab = MainTab.home}) {
    setState(() {
      if (_navigationStack.isNotEmpty) {
        final previous = _navigationStack.removeLast();
        _screen = previous.screen;
        _tab = previous.tab;
      } else {
        _screen = AppScreen.shell;
        _tab = fallbackTab;
      }
    });
  }

  void _handleSystemBack() {
    if (_bootstrapping) return;
    if (_screen == AppScreen.quick) {
      _closeQuick();
      return;
    }
    if (_screen == AppScreen.recordDetail) {
      if (_recordDetailStack.length > 1) {
        setState(() {
          _recordDetailStack.removeLast();
          _selectedRecord = _recordDetailStack.last;
        });
      } else {
        _recordDetailStack.clear();
        _goBack();
      }
      return;
    }
    if (_navigationStack.isNotEmpty) {
      _goBack();
      return;
    }
    if (_screen != AppScreen.shell) {
      setState(() => _screen = AppScreen.shell);
    }
  }

  void _scheduleUpdateCheck() {
    if (_updateCheckStarted) return;
    _updateCheckStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      AppUpdateInfo? info;
      try {
        info = await widget.services.checkForUpdate();
      } on Object {
        return;
      }
      if (!mounted || info == null) return;
      final result = await showAppUpdateDialog(
        context: context,
        info: info,
        installer: widget.services.updateInstallerService,
      );
      if (result == AppUpdateDialogResult.dismissed && !info.force) {
        await widget.services.updates.skipForToday(info.latestVersion);
      }
    });
  }

  void _openQuick([QuickQuadrant quadrant = QuickQuadrant.lendItem]) {
    if (_items.isEmpty) {
      unawaited(_showAddItemRequiredDialog());
      return;
    }
    setState(() {
      _initialItemName = null;
      _editingRecord = null;
      _templateRecord = null;
      _quadrant = quadrant;
      _quickBackScreen = AppScreen.shell;
      _screen = AppScreen.quick;
    });
  }

  void _openRecordDetail(BorrowRecord record) {
    if (_screen == AppScreen.recordDetail) {
      setState(() {
        _selectedRecord = record;
        _recordDetailStack.add(record);
      });
      return;
    }
    setState(() {
      _selectedRecord = record;
      _recordDetailStack
        ..clear()
        ..add(record);
    });
    _pushScreen(AppScreen.recordDetail);
  }

  void _closeQuick() {
    setState(() {
      _screen = _quickBackScreen;
      _initialItemName = null;
      _editingRecord = null;
      _templateRecord = null;
    });
  }

  Future<void> _showAddItemRequiredDialog() async {
    final goToCreate = await showLedgerConfirmationDialog(
      context,
      title: '请先添加物品',
      message: '新增往来前，请先到物品库添加至少一件物品。',
      confirmLabel: '去新增物品',
    );
    if (goToCreate != true || !mounted) return;
    setState(() => _editingItem = null);
    _pushScreen(AppScreen.itemCreate, tab: MainTab.items);
  }

  void _openLegalDocument(LegalDocumentType type) {
    setState(() => _legalDocumentType = type);
    _pushScreen(AppScreen.legalDocument);
  }

  void _showNoticeAfterFrame(String message) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showNotice(context, message);
    });
  }

  Future<void> _showReminder([BorrowRecord? record]) async {
    final openRecords = _records.where((item) => item.isOpen).toList();
    final target =
        record ??
        (_selectedRecord.isOpen
            ? _selectedRecord
            : openRecords.isEmpty
            ? null
            : openRecords.first);
    final reminderText = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.card,
      builder: (sheetContext) => ReminderSheet(
        initialTone: ReminderTone.banter,
        contactName: target?.who ?? '朋友',
        assetLabel: target == null
            ? '这笔往来'
            : target.kind == AssetKind.item
            ? target.title
            : '那笔${target.amount.replaceFirst(RegExp(r'^[+−]'), '')}',
        daysLate: target == null ? 2 : LedgerLogic.elapsedDaysFor(target),
        onCopy: (text) => Navigator.pop(sheetContext, text),
      ),
    );
    if (!mounted || reminderText == null) return;
    await Clipboard.setData(ClipboardData(text: reminderText));
    if (!mounted) return;
    if (target != null) {
      _appendRecordEvent(
        target,
        RecordEvent(
          type: RecordEventType.reminded,
          at: DateTime.now(),
          detail: '已复制一次提醒话术',
        ),
      );
    }
    _showNoticeAfterFrame('话术已复制 · 去微信粘贴给 ${target?.who ?? '对方'} 吧');
  }

  void _appendRecordEvent(BorrowRecord record, RecordEvent event) {
    final index = _records.indexWhere((item) => item.id == record.id);
    if (index < 0) return;
    final current = _records[index];
    final updated = current.copyWith(
      events: [...current.events, event],
      updatedAt: event.at,
    );
    setState(() {
      _records = [..._records]..[index] = updated;
      if (_selectedRecord.id == updated.id) _selectedRecord = updated;
      if (_recordDetailStack.isNotEmpty) {
        final stackIndex = _recordDetailStack.lastIndexWhere(
          (item) => item.id == updated.id,
        );
        if (stackIndex >= 0) {
          _recordDetailStack[stackIndex] = updated;
        }
      }
    });
    _persistLedger();
  }

  @override
  Widget build(BuildContext context) {
    final canLeaveApp =
        _screen == AppScreen.shell ||
        _screen == AppScreen.splash ||
        _screen == AppScreen.login;
    return PopScope(
      canPop: canLeaveApp,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleSystemBack();
      },
      child: LedgerSurface(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: const Cubic(.22, .72, .3, 1),
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (child, animation) {
            final offset = Tween<Offset>(
              begin: const Offset(.035, .015),
              end: Offset.zero,
            ).animate(animation);
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(position: offset, child: child),
            );
          },
          child: _buildScreen(),
        ),
      ),
    );
  }

  Widget _buildScreen() {
    if (_bootstrapping) {
      return const _BrandBootScreen(key: ValueKey('boot'));
    }
    return switch (_screen) {
      AppScreen.splash => SplashPage(
        key: const ValueKey('splash'),
        onLogin: () {
          _navigationStack.clear();
          setState(() => _screen = AppScreen.login);
        },
        onGuest: _enterGuestMode,
      ),
      AppScreen.login => LoginPage(
        key: const ValueKey('login'),
        onComplete: _completeLogin,
        onGuest: _enterGuestMode,
        onRequestCode: widget.services.requestLoginCode,
        onLogin:
            ({
              required phone,
              required code,
              required password,
              required codeMode,
            }) => widget.services.login(
              phone: phone,
              code: code,
              password: password,
              codeMode: codeMode,
            ),
        loadProtocol: (kind) => widget.services.loadProtocol(kind),
      ),
      AppScreen.shell => _MainShell(
        key: const ValueKey('shell'),
        tab: _tab,
        displayName: _session.loggedIn ? _session.displayName : '拾花人',
        avatarUrl: _session.avatarUrl,
        loggedIn: _session.loggedIn,
        records: _records,
        items: _items,
        contacts: _contacts,
        homeFilter: _homeFilter,
        darkMode: widget.darkMode,
        onTabChanged: (tab) => setState(() => _tab = tab),
        onQuickAdd: _openQuick,
        onQuickAction: _openQuick,
        onFilterChanged: (filter) => setState(() => _homeFilter = filter),
        onOpenAllRecords: () {
          setState(() => _homeFilter = HomeFilter.all);
          _pushScreen(AppScreen.allRecords, tab: MainTab.home);
        },
        onOpenRecord: _openRecordDetail,
        onOpenItem: (item) {
          setState(() => _selectedItem = item);
          _pushScreen(AppScreen.itemDetail, tab: MainTab.items);
        },
        onAddItem: () {
          setState(() => _editingItem = null);
          _pushScreen(AppScreen.itemCreate, tab: MainTab.items);
        },
        onOpenReminder: _showReminder,
        notificationsEnabled: _notificationPermissionGranted,
        onNotificationsChanged: _setNotificationsEnabled,
        reminderLeadDays: _reminderLeadDays,
        onReminderLeadDaysChanged: _setReminderLeadDays,
        onOpenContacts: _openContacts,
        onEditProfile: _openProfileEdit,
        onOpenPrivacyPolicy: () =>
            _openLegalDocument(LegalDocumentType.privacy),
        onOpenAgreement: () => _openLegalDocument(LegalDocumentType.agreement),
        onLogout: _logout,
        onDeleteAccount: _deleteAccount,
        onDarkModeChanged: widget.onDarkModeChanged,
      ),
      AppScreen.quick => QuickEntryPage(
        key: ValueKey(
          'quick-${_editingRecord?.id ?? _templateRecord?.id ?? _initialItemName ?? ''}',
        ),
        quadrant: _quadrant,
        contacts: _contacts,
        items: _items,
        records: _records,
        onQuadrantChanged: (value) => setState(() => _quadrant = value),
        onCreateContact: _createContactFromQuick,
        initialItemName: _initialItemName,
        initialRecord: _editingRecord,
        templateRecord: _templateRecord,
        onClose: _closeQuick,
        onSave: _saveEntry,
      ),
      AppScreen.itemDetail => ItemDetailPage(
        key: ValueKey('item-detail-${_selectedItem.name}'),
        item: _selectedItem,
        records: _records,
        contacts: _contacts,
        onBack: () => _goBack(fallbackTab: MainTab.items),
        onOpenRecord: _openRecordDetail,
        onOpenReminder: _showReminder,
        onEdit: () {
          setState(() => _editingItem = _selectedItem);
          _pushScreen(AppScreen.itemCreate, tab: MainTab.items);
        },
        onDelete: _deleteItem,
      ),
      AppScreen.itemCreate => ItemCreatePage(
        key: ValueKey('item-form-${_editingItem?.name ?? 'new'}'),
        item: _editingItem,
        onBack: () {
          setState(() => _editingItem = null);
          _goBack(fallbackTab: MainTab.items);
        },
        onSave: _saveItemPage,
      ),
      AppScreen.recordDetail => RecordDetailPage(
        key: const ValueKey('record-detail'),
        record: _selectedRecord,
        allRecords: _records,
        counterpartAvatarPath: _avatarPathForContact(_selectedRecord.who),
        onRepeat: () => _repeatRecord(_selectedRecord),
        onExtend: (dueAt) => _extendRecord(_selectedRecord, dueAt),
        onOpenRecord: _openRecordDetail,
        onBack: () {
          if (_recordDetailStack.length > 1) {
            setState(() {
              _recordDetailStack.removeLast();
              _selectedRecord = _recordDetailStack.last;
            });
          } else {
            _recordDetailStack.clear();
            _goBack();
          }
        },
        onReminder: _showReminder,
        onSettle: (type) => _settleRecord(_selectedRecord, type),
        onUpdateReturnDetails: (imagePaths, note) =>
            _updateReturnDetails(_selectedRecord, imagePaths, note),
        onEdit: () => _editRecord(_selectedRecord),
        onDelete: () => _deleteRecord(_selectedRecord),
      ),
      AppScreen.allRecords => AllRecordsPage(
        key: const ValueKey('all-records'),
        records: _records,
        filter: _homeFilter,
        onBack: () => _goBack(fallbackTab: MainTab.home),
        onFilterChanged: (filter) => setState(() => _homeFilter = filter),
        onOpenRecord: _openRecordDetail,
      ),
      AppScreen.legalDocument => LegalDocumentPage(
        key: ValueKey('legal-${_legalDocumentType.name}'),
        type: _legalDocumentType,
        loadProtocol: (refresh) => widget.services.loadProtocol(
          _legalDocumentType == LegalDocumentType.privacy
              ? ProtocolKind.privacy
              : ProtocolKind.registration,
          refresh: refresh,
        ),
        onBack: () => _goBack(fallbackTab: MainTab.mine),
      ),
      AppScreen.contacts => ContactsPage(
        key: const ValueKey('contacts'),
        contacts: _contacts,
        records: _records,
        onBack: () => _goBack(fallbackTab: MainTab.mine),
        onAddContact: () =>
            _pushScreen(AppScreen.contactCreate, tab: MainTab.mine),
        onOpenContact: (contact) {
          setState(() => _selectedContact = contact);
          _pushScreen(AppScreen.contactDetail, tab: MainTab.mine);
        },
      ),
      AppScreen.contactCreate => ContactCreatePage(
        key: const ValueKey('contact-create'),
        existingNames: _contacts.map((contact) => contact.name).toSet(),
        onBack: () => _goBack(fallbackTab: MainTab.mine),
        onSave: _saveContact,
      ),
      AppScreen.contactDetail => ContactDetailPage(
        key: ValueKey('contact-${_selectedContact.name}'),
        contact: _selectedContact,
        records: _records,
        onBack: () => _goBack(fallbackTab: MainTab.mine),
        onOpenRecord: _openRecordDetail,
        onAddMemo: (memo) => _addContactMemo(_selectedContact, memo),
      ),
      AppScreen.profileEdit => ProfileEditPage(
        displayName: _session.displayName,
        avatarUrl: _session.avatarUrl,
        phone: _session.phone,
        onBack: () => _goBack(fallbackTab: MainTab.mine),
        onSave: _saveProfile,
      ),
    };
  }
}

class _BrandBootScreen extends StatelessWidget {
  const _BrandBootScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return LedgerScaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: context.line),
                boxShadow: [
                  BoxShadow(
                    color: context.jade.withValues(alpha: .14),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/branding/app_icon_runtime.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 72,
              child: LinearProgressIndicator(
                minHeight: 2,
                borderRadius: BorderRadius.circular(2),
                color: context.jade,
                backgroundColor: context.line2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({
    super.key,
    required this.tab,
    required this.displayName,
    required this.avatarUrl,
    required this.loggedIn,
    required this.records,
    required this.items,
    required this.contacts,
    required this.homeFilter,
    required this.darkMode,
    required this.onTabChanged,
    required this.onQuickAdd,
    required this.onQuickAction,
    required this.onFilterChanged,
    required this.onOpenAllRecords,
    required this.onOpenRecord,
    required this.onOpenItem,
    required this.onAddItem,
    required this.onOpenReminder,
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

  final MainTab tab;
  final String displayName;
  final String? avatarUrl;
  final bool loggedIn;
  final List<BorrowRecord> records;
  final List<LibraryItem> items;
  final List<ContactRecord> contacts;
  final HomeFilter homeFilter;
  final bool darkMode;
  final ValueChanged<MainTab> onTabChanged;
  final VoidCallback onQuickAdd;
  final ValueChanged<QuickQuadrant> onQuickAction;
  final ValueChanged<HomeFilter> onFilterChanged;
  final VoidCallback onOpenAllRecords;
  final ValueChanged<BorrowRecord> onOpenRecord;
  final ValueChanged<LibraryItem> onOpenItem;
  final VoidCallback onAddItem;
  final ValueChanged<BorrowRecord> onOpenReminder;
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
    return LedgerScaffold(
      floatingActionButton: FloatingActionButton(
        heroTag: 'main-add',
        onPressed: onQuickAdd,
        tooltip: '记一笔',
        backgroundColor: context.jade,
        foregroundColor: const Color(0xFFF5FBF8),
        elevation: 7,
        shape: const StadiumBorder(),
        child: const Icon(Icons.add_rounded, size: 25),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: IndexedStack(
        index: tab.index,
        children: [
          HomePage(
            records: records,
            contacts: contacts,
            onQuickAdd: onQuickAdd,
            onQuickAction: onQuickAction,
            filter: homeFilter,
            onFilterChanged: onFilterChanged,
            onOpenAllRecords: onOpenAllRecords,
            onOpenRecord: onOpenRecord,
            onOpenReminder: (record) => onOpenReminder(record),
          ),
          ItemsPage(
            items: items,
            records: records,
            onOpenItem: onOpenItem,
            onAddItem: onAddItem,
          ),
          MinePage(
            records: records,
            displayName: displayName,
            avatarUrl: avatarUrl,
            loggedIn: loggedIn,
            contactCount: contacts.length,
            darkMode: darkMode,
            notificationsEnabled: notificationsEnabled,
            onNotificationsChanged: onNotificationsChanged,
            reminderLeadDays: reminderLeadDays,
            onReminderLeadDaysChanged: onReminderLeadDaysChanged,
            onOpenContacts: onOpenContacts,
            onEditProfile: onEditProfile,
            onOpenPrivacyPolicy: onOpenPrivacyPolicy,
            onOpenAgreement: onOpenAgreement,
            onLogout: onLogout,
            onDeleteAccount: onDeleteAccount,
            onDarkModeChanged: onDarkModeChanged,
          ),
        ],
      ),
      bottomNavigationBar: BottomDock(selected: tab, onTab: onTabChanged),
    );
  }
}
