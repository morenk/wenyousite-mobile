import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/cursor_page_request.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/request_epoch.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/paging.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/network_recovery.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_repository_ports.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_states.dart';

export 'package:wenyousite_mobile/features/notifications/application/notification_states.dart';

class NotificationUnreadController
    extends StateNotifier<NotificationUnreadState> {
  NotificationUnreadController(this._repository, {bool autoStart = true})
    : super(const NotificationUnreadState()) {
    if (autoStart) unawaited(runAutomaticNetworkRequests(refresh));
  }

  final NotificationRepository _repository;
  final _requestEpoch = RequestEpoch();
  var _pendingChanges = 0;
  var _clearRevision = 0;

  /// 仅实际完成且仍属当前批次的读取返回 true，跳过不能作为恢复证据。
  Future<bool> refresh({bool force = false}) async {
    if (!mounted || _pendingChanges > 0 || (state.isLoading && !force)) {
      return false;
    }
    final epoch = _requestEpoch.begin();
    state = NotificationUnreadState(
      count: state.count,
      isLoading: true,
      isReconciling: force,
    );
    try {
      final count = await _repository.fetchUnreadCount();
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return false;
      state = NotificationUnreadState(count: count < 0 ? 0 : count);
      return true;
    } on Object catch (error) {
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return false;
      state = NotificationUnreadState(
        count: state.count,
        failure: mapApplicationFailure(error, '未读通知数同步失败。'),
      );
      return false;
    }
  }

  void decrement() {
    if (!mounted) return;
    _setCount(state.count - 1);
  }

  void clear() {
    ++_clearRevision;
    _setCount(0);
  }

  void Function(bool) beginRemoval({required bool isUnread}) =>
      _beginChange(isUnread && mounted && state.count > 0 ? 1 : 0);

  void Function(bool) beginRead({bool all = false}) {
    if (!mounted) return (_) {};
    if (all) ++_clearRevision;
    return _beginChange(all ? state.count : state.count.clamp(0, 1));
  }

  /// 写入结算前暂停计数回读。失败先恢复本次扣减，避免断网后丢失重试入口。
  void Function(bool) _beginChange(int amount) {
    if (!mounted) return (_) {};
    ++_pendingChanges;
    final clearRevision = _clearRevision;
    _setCount(state.count - amount);
    var settled = false;
    return (succeeded) {
      if (!mounted || settled) return;
      settled = true;
      --_pendingChanges;
      // 后续全部已读已清空角标时，不能重新增加旧通知。
      if (!succeeded && clearRevision == _clearRevision) {
        _setCount(state.count + amount);
      }
      if (_pendingChanges == 0) unawaited(refresh(force: true));
    };
  }

  void _setCount(int value) {
    if (!mounted) return;
    _requestEpoch.invalidate();
    state = NotificationUnreadState(count: value < 0 ? 0 : value);
  }

  @override
  void dispose() {
    _requestEpoch.invalidate();
    super.dispose();
  }
}

final notificationUnreadControllerProvider =
    StateNotifierProvider<
      NotificationUnreadController,
      NotificationUnreadState
    >((ref) {
      ref.watch(viewerScopeProvider);
      final authenticated = ref.watch(
        sessionControllerProvider.select((session) => session.isAuthenticated),
      );
      return NotificationUnreadController(
        ref.watch(notificationRepositoryProvider),
        autoStart: authenticated,
      );
    }, dependencies: [viewerScopeProvider, notificationRepositoryProvider]);

enum _FirstPageRefresh { pull, poll }

class NotificationListController extends StateNotifier<NotificationListState> {
  NotificationListController(
    this._repository,
    this._unread, {
    bool autoStart = true,
  }) : super(const NotificationListState.loading()) {
    if (autoStart) unawaited(load());
  }

  final NotificationRepository _repository;
  final NotificationUnreadController _unread;
  final _requestEpoch = RequestEpoch();
  bool _hasLoadedMore = false;
  _FirstPageRefresh? _refreshingFirstPage;
  int? _pendingUnreadCount;

  Future<void> selectFilter(NotificationFilter filter) async {
    if (!mounted || filter == state.filter) return;
    await load(filter: filter);
  }

  Future<void> load({NotificationFilter? filter}) async {
    if (!mounted) return;
    final nextFilter = filter ?? state.filter;
    final epoch = _requestEpoch.begin();
    _refreshingFirstPage = null;
    _hasLoadedMore = false;
    _pendingUnreadCount = null;
    state = NotificationListState.loading(filter: nextFilter);
    try {
      final page = await _repository.fetchPage(filter: nextFilter);
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return;
      state = NotificationListState(
        phase: NotificationListPhase.ready,
        filter: nextFilter,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    } on Object catch (error) {
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return;
      state = NotificationListState(
        phase: NotificationListPhase.failed,
        filter: nextFilter,
        failure: mapApplicationFailure(error, '通知列表加载失败，请稍后重试。'),
      );
    }
  }

  /// 角标增加时如正忙、滚动或查看详情，留到下次成功轮询再尝试。
  /// 只在应用结果后消耗本次增量，途中出现的新增量需要下一次回读。
  Future<void> refreshAfterUnreadPoll(
    int previousCount,
    int count,
    bool Function() isVisibleAtTop,
  ) async {
    if (!mounted) return;
    if (count == 0) _pendingUnreadCount = null;
    if (count > previousCount) _pendingUnreadCount = count;
    if (_pendingUnreadCount == null ||
        _refreshingFirstPage != null ||
        _hasLoadedMore ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy ||
        state.actionFailure != null ||
        state.loadMoreFailure != null ||
        !isVisibleAtTop()) {
      return;
    }
    await _refreshFirstPage(isVisibleAtTop: isVisibleAtTop);
  }

  /// 回前台和重新进入消息时延续原列表。已翻页或仍有操作反馈时，
  /// 等用户主动下拉，不用首屏响应挤掉当前阅读位置或错误提示。
  Future<void> refreshOnReturn() async {
    if (!mounted || _refreshingFirstPage != null) return;
    if (state.phase == NotificationListPhase.failed) {
      await load();
      return;
    }
    if (_hasLoadedMore ||
        state.actionFailure != null ||
        state.loadMoreFailure != null) {
      return;
    }
    await refresh();
  }

  /// 下拉时保留当前列表、滚动位置和分页游标，允许用户继续操作卡片。
  Future<void> refresh() async {
    if (!mounted ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy ||
        _refreshingFirstPage == _FirstPageRefresh.pull) {
      return;
    }
    await _refreshFirstPage();
  }

  Future<void> _refreshFirstPage({bool Function()? isVisibleAtTop}) async {
    final epoch = _requestEpoch.begin();
    final pending = _pendingUnreadCount;
    final before = state;
    _refreshingFirstPage = isVisibleAtTop == null
        ? _FirstPageRefresh.pull
        : _FirstPageRefresh.poll;
    // 手动下拉优先于轮询。期间若切换筛选、翻页或操作通知，保留较新的结果。
    bool canApply() =>
        mounted &&
        _requestEpoch.isCurrent(epoch) &&
        identical(state, before) &&
        (isVisibleAtTop == null ||
            (_pendingUnreadCount != null && isVisibleAtTop()));
    try {
      final page = isVisibleAtTop == null
          ? await _repository.fetchPage(filter: before.filter)
          : await runAutomaticNetworkRequests(
              () => _repository.fetchPage(filter: before.filter),
            );
      if (!canApply()) return;
      if (_pendingUnreadCount == pending) _pendingUnreadCount = null;
      _hasLoadedMore = false;
      state = NotificationListState(
        phase: NotificationListPhase.ready,
        filter: before.filter,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    } on Object catch (error) {
      if (!canApply()) return;
      state = _readyFrom(
        before,
        actionFailure: mapApplicationFailure(error, '通知更新失败，请下拉刷新。'),
      );
    } finally {
      if (_requestEpoch.isCurrent(epoch)) _refreshingFirstPage = null;
    }
  }

  Future<void> loadMore() async {
    if (!mounted ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy ||
        !state.hasMore) {
      return;
    }
    final epoch = _requestEpoch.current;
    final before = state;
    state = _readyFrom(before, isLoadingMore: true, clearFailures: true);
    await loadCursorPage(
      fetch: () =>
          _repository.fetchPage(filter: before.filter, cursor: before.cursor),
      isCurrent: () => mounted && _requestEpoch.isCurrent(epoch),
      onPage: (page) {
        _hasLoadedMore = true;
        state = NotificationListState(
          phase: NotificationListPhase.ready,
          filter: before.filter,
          items: mergeUniqueBy(
            before.items,
            page.items,
            keyOf: (item) => item.id,
          ),
          cursor: page.cursor,
          hasMore: page.hasMore,
        );
      },
      onInvalidCursor: () async {
        await load(filter: before.filter);
      },
      mapFailure: (error) => mapApplicationFailure(error, '更多通知加载失败，请稍后重试。'),
      onFailure: (failure) {
        state = _readyFrom(
          before,
          loadMoreFailure: failure,
          clearFailures: true,
        );
      },
    );
  }

  Future<bool> markRead(String id) async {
    if (!mounted ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy) {
      return false;
    }
    final index = state.items.indexWhere((item) => item.id == id);
    if (index < 0 || state.items[index].isRead) return true;
    final epoch = _requestEpoch.current;
    final before = state;
    final optimistic = [...before.items];
    if (before.filter.unreadOnly) {
      optimistic.removeAt(index);
    } else {
      optimistic[index] = optimistic[index].copyWith(isRead: true);
    }
    state = NotificationListState(
      phase: NotificationListPhase.ready,
      filter: before.filter,
      items: optimistic,
      cursor: before.cursor,
      hasMore: before.hasMore,
      loadMoreFailure: before.loadMoreFailure,
      pendingId: id,
      pendingAction: NotificationPendingAction.markRead,
    );
    final settleUnread = _unread.beginRead();
    try {
      await _repository.setReadStatus(id, isRead: true);
      settleUnread(true);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      state = _readyFrom(state);
      if (before.filter.unreadOnly && state.items.isEmpty && state.hasMore) {
        unawaited(loadMore());
      }
      return true;
    } on Object catch (error) {
      settleUnread(false);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      state = _readyFrom(
        before,
        actionFailure: mapApplicationFailure(error, '通知没有标记为已读，请稍后重试。'),
      );
      return false;
    }
  }

  Future<bool> remove(String id) async {
    if (!mounted ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy) {
      return false;
    }
    final item = state.items
        .where((candidate) => candidate.id == id)
        .firstOrNull;
    if (item == null) return false;
    final epoch = _requestEpoch.current;
    final before = state;
    state = NotificationListState(
      phase: NotificationListPhase.ready,
      filter: before.filter,
      items: [
        for (final candidate in before.items)
          if (candidate.id != id) candidate,
      ],
      cursor: before.cursor,
      hasMore: before.hasMore,
      loadMoreFailure: before.loadMoreFailure,
      pendingId: id,
      pendingAction: NotificationPendingAction.remove,
    );
    final settleUnread = _unread.beginRemoval(isUnread: !item.isRead);
    try {
      await _repository.remove(id);
      settleUnread(true);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      final updated = before.items
          .where((candidate) => candidate.id != id)
          .toList(growable: false);
      state = NotificationListState(
        phase: NotificationListPhase.ready,
        filter: before.filter,
        items: updated,
        // Cursor is opaque even when its bytes happen to equal a removed ID.
        cursor: before.cursor,
        hasMore: before.hasMore,
        loadMoreFailure: before.loadMoreFailure,
      );
      return true;
    } on Object catch (error) {
      settleUnread(false);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      final failure = mapApplicationFailure(error, '通知没有删除，请稍后重试。');
      if (failure.hasUnknownWriteOutcome) {
        try {
          final page = await _repository.fetchPage(filter: before.filter);
          if (!mounted || !_requestEpoch.isCurrent(epoch)) return false;
          // 首屏缺少目标不能证明删除，保留失败反馈但展示重新读取的列表。
          state = NotificationListState(
            phase: NotificationListPhase.ready,
            filter: before.filter,
            items: page.items,
            cursor: page.cursor,
            hasMore: page.hasMore,
            actionFailure: failure,
          );
          return false;
        } on Object {
          if (!mounted || !_requestEpoch.isCurrent(epoch)) return false;
        }
      }
      state = _readyFrom(before, actionFailure: failure);
      return false;
    }
  }

  Future<bool> markAllRead() async {
    if (!mounted ||
        state.phase != NotificationListPhase.ready ||
        state.isBusy) {
      return false;
    }
    final epoch = _requestEpoch.current;
    final before = state;
    state = NotificationListState(
      phase: NotificationListPhase.ready,
      filter: before.filter,
      items: before.filter.unreadOnly
          ? const []
          : before.items
                .map((item) => item.copyWith(isRead: true))
                .toList(growable: false),
      cursor: before.filter.unreadOnly ? null : before.cursor,
      hasMore: !before.filter.unreadOnly && before.hasMore,
      loadMoreFailure: before.filter.unreadOnly ? null : before.loadMoreFailure,
      pendingAction: NotificationPendingAction.markAllRead,
    );
    final settleUnread = _unread.beginRead(all: true);
    try {
      await _repository.markAllRead();
      settleUnread(true);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      state = _readyFrom(state);
      if (before.filter.unreadOnly) _hasLoadedMore = false;
      return true;
    } on Object catch (error) {
      settleUnread(false);
      if (!mounted) return false;
      if (!_requestEpoch.isCurrent(epoch)) return false;
      state = _readyFrom(
        before,
        actionFailure: mapApplicationFailure(error, '全部标为已读失败，请稍后重试。'),
      );
      return false;
    }
  }

  void clearActionFailure() {
    if (!mounted || state.actionFailure == null) return;
    state = _readyFrom(state);
  }

  @override
  void dispose() {
    _requestEpoch.invalidate();
    super.dispose();
  }

  NotificationListState _readyFrom(
    NotificationListState source, {
    bool isLoadingMore = false,
    ApiFailure? loadMoreFailure,
    String? pendingId,
    NotificationPendingAction? pendingAction,
    ApiFailure? actionFailure,
    bool clearFailures = false,
  }) {
    return NotificationListState(
      phase: NotificationListPhase.ready,
      filter: source.filter,
      items: source.items,
      cursor: source.cursor,
      hasMore: source.hasMore,
      isLoadingMore: isLoadingMore,
      loadMoreFailure: clearFailures
          ? loadMoreFailure
          : loadMoreFailure ?? source.loadMoreFailure,
      pendingId: pendingId,
      pendingAction: pendingAction,
      actionFailure: actionFailure,
    );
  }
}

final notificationListControllerProvider =
    StateNotifierProvider.autoDispose<
      NotificationListController,
      NotificationListState
    >(
      (ref) {
        ref.watch(viewerScopeProvider);
        return NotificationListController(
          ref.watch(notificationRepositoryProvider),
          ref.watch(notificationUnreadControllerProvider.notifier),
          autoStart: ref.watch(authenticatedViewerProvider),
        );
      },
      dependencies: [
        viewerScopeProvider,
        authenticatedViewerProvider,
        notificationRepositoryProvider,
        notificationUnreadControllerProvider,
      ],
    );
