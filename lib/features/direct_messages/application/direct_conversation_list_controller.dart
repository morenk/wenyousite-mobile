import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/cursor_page_request.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/paging.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'direct_message_states.dart';

class DirectConversationListController
    extends StateNotifier<DirectConversationListState> {
  DirectConversationListController(
    this._view,
    this._repository, {
    bool autoStart = true,
  }) : super(DirectConversationListState.loading(_view)) {
    if (autoStart) unawaited(load());
  }

  final DirectConversationView _view;
  final DirectMessageRepository _repository;
  DirectUnreadState? _pairedUnread;
  bool _hasLoadedMore = false;
  var _epoch = 0;

  Future<void> load() async {
    if (!mounted) return;
    _hasLoadedMore = false;
    final epoch = ++_epoch;
    state = DirectConversationListState.loading(_view);
    try {
      final page = await _repository.fetchConversations(view: _view);
      if (!mounted || epoch != _epoch) return;
      state = DirectConversationListState(
        phase: DirectConversationListPhase.ready,
        view: _view,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      state = DirectConversationListState(
        phase: DirectConversationListPhase.failed,
        view: _view,
        failure: mapApplicationFailure(error, '私聊会话列表加载失败。'),
      );
    }
  }

  /// 切栏、回前台、下拉或返回会话时已经同步列表。只合并同轮角标，
  /// 不让迟到的回调重拉首屏，或抢占用户正在进行的分页。
  Future<void> refreshAfterUnread(
    DirectUnreadState request, {
    bool Function()? isVisibleAtTop,
  }) async {
    if (identical(_pairedUnread, request) ||
        !_canAutoRefresh ||
        state.phase != DirectConversationListPhase.ready ||
        isVisibleAtTop?.call() == false) {
      return;
    }
    await refresh(canApply: isVisibleAtTop);
  }

  bool get _canAutoRefresh =>
      mounted &&
      !_hasLoadedMore &&
      !state.isLoadingMore &&
      !state.isRefreshing &&
      state.phase != DirectConversationListPhase.loading &&
      state.refreshFailure == null &&
      state.loadMoreFailure == null;

  Future<void> refreshOnReturn({
    required DirectUnreadState pairedUnread,
  }) async {
    if (!_canAutoRefresh) return;
    await refresh(pairedUnread: pairedUnread);
  }

  Future<void> refresh({
    DirectUnreadState? pairedUnread,
    bool Function()? canApply,
  }) async {
    if (!mounted) return;
    _pairedUnread = pairedUnread?.isLoading == true ? pairedUnread : null;
    final epoch = ++_epoch;
    final before = state.copyWith(isLoadingMore: false);
    if (before.phase != DirectConversationListPhase.ready) {
      await load();
      return;
    }
    state = before.copyWith(isRefreshing: true, refreshFailure: null);
    try {
      final page = await _repository.fetchConversations(view: _view);
      if (!mounted || epoch != _epoch) return;
      if (canApply?.call() == false) {
        state = before;
        return;
      }
      _hasLoadedMore = false;
      state = DirectConversationListState(
        phase: DirectConversationListPhase.ready,
        view: _view,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      if (canApply?.call() == false) {
        state = before;
        return;
      }
      state = before.copyWith(
        isRefreshing: false,
        refreshFailure: mapApplicationFailure(error, '私聊会话刷新失败，请重试。'),
      );
    }
  }

  Future<void> loadMore() async {
    if (state.phase != DirectConversationListPhase.ready ||
        state.isLoadingMore ||
        state.isRefreshing ||
        !state.hasMore) {
      return;
    }
    final epoch = _epoch;
    final before = state;
    state = before.copyWith(isLoadingMore: true, loadMoreFailure: null);
    await loadCursorPage(
      fetch: () =>
          _repository.fetchConversations(view: _view, cursor: before.cursor),
      isCurrent: () => mounted && epoch == _epoch,
      onPage: (page) {
        _hasLoadedMore = true;
        state = DirectConversationListState(
          phase: DirectConversationListPhase.ready,
          view: _view,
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
        await refresh();
      },
      mapFailure: (error) => mapApplicationFailure(error, '更多私聊会话加载失败。'),
      onFailure: (failure) {
        state = before.copyWith(isLoadingMore: false, loadMoreFailure: failure);
      },
    );
  }
}

final directConversationListControllerProvider = StateNotifierProvider
    .autoDispose
    .family<
      DirectConversationListController,
      DirectConversationListState,
      DirectConversationView
    >(
      (ref, view) {
        ref.watch(viewerScopeProvider);
        return DirectConversationListController(
          view,
          ref.watch(directMessageRepositoryProvider),
          autoStart: ref.watch(authenticatedViewerProvider),
        );
      },
      dependencies: [
        viewerScopeProvider,
        authenticatedViewerProvider,
        directMessageRepositoryProvider,
      ],
    );
