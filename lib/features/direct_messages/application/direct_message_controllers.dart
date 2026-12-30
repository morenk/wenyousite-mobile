import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/core/application/cursor_page_request.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/application/write_reconciler.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/models/paging.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_pending_media.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/media/application/media_upload_ports.dart';
import 'package:wenyousite_mobile/features/media/application/media_upload_task_controller.dart';
import 'package:wenyousite_mobile/features/media/domain/media_upload_models.dart';

import 'direct_message_state_helpers.dart';
import 'direct_message_states.dart';
import 'direct_message_windows.dart';
import 'direct_unread_controller.dart';

export 'direct_conversation_target_controller.dart';
export 'direct_message_states.dart';
export 'direct_unread_controller.dart';

typedef DirectMessageRequestIdFactory = String Function();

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

class DirectConversationController
    extends StateNotifier<DirectConversationState> {
  DirectConversationController(
    this._conversationId,
    this._repository, {
    bool autoStart = true,
    this.readingAndMessages = false,
    Duration pollInterval = const Duration(seconds: 8),
    this._catchUpPollInterval = const Duration(seconds: 2),
    DirectMessageRequestIdFactory? requestIdFactory,
    MediaUploadGateway? mediaUploadGateway,
    this._onUnreadChanged,
    this._onOptimisticRead,
  }) : _requestIdFactory = requestIdFactory ?? const Uuid().v4,
       _pollInterval = pollInterval,
       super(const DirectConversationState.loading()) {
    _pendingMediaJobs = mediaUploadGateway == null
        ? null
        : DirectMessagePendingMediaJobs(mediaUploadGateway);
    if (autoStart) {
      unawaited(loadInitial());
      _schedulePoll(pollInterval);
    }
  }

  final String _conversationId;
  final bool readingAndMessages;
  String? _visibleIncoming;
  String? _visibleQuote;
  String? _receivedThrough;
  final DirectMessageRepository _repository;
  final DirectMessageRequestIdFactory _requestIdFactory;
  final Duration _pollInterval;
  final Duration _catchUpPollInterval;
  final Future<void> Function()? _onUnreadChanged;
  final void Function(bool) Function(DirectConversation)? _onOptimisticRead;
  late final DirectMessagePendingMediaJobs? _pendingMediaJobs;
  Timer? _pollTimer;
  var _epoch = 0;
  var _polling = false;
  var _pollingPaused = false;
  var _catchUpPollsRemaining = 0;
  String? _lastMarkedReadId;
  Future<void>? _markReadInFlight;

  Future<void> loadInitial() async {
    if (state.isMutating || _markReadInFlight != null) return;
    final epoch = ++_epoch;
    state = const DirectConversationState.loading();
    try {
      final results = await Future.wait<Object>([
        _repository.fetchConversation(_conversationId),
        _repository.fetchMessages(conversationId: _conversationId),
      ]);
      if (!mounted || epoch != _epoch) return;
      final conversation = results[0] as DirectConversation;
      final page = results[1] as CursorPage<DirectMessage>;
      validateDirectMessageParticipants(conversation, page.items);
      final anchor = readingAndMessages
          ? conversation.firstUnreadMessageId
          : null;
      var window = page;
      final outside =
          anchor != null && !page.items.any((item) => item.id == anchor);
      if (outside) {
        window = await _repository.fetchMessages(
          conversationId: _conversationId,
          fromMessageId: anchor,
          limit: 50,
        );
        if (!mounted || epoch != _epoch) return;
        validateDirectMessageParticipants(conversation, window.items);
        if (window.items.firstOrNull?.id != anchor) {
          throw const ApiFailure(
            reason: FailureReason.conflict,
            recoveryAction: FailureRecoveryAction.refresh,
            diagnosticCode: 'DM_UNREAD_POSITION_CHANGED',
          );
        }
      }
      _visibleIncoming = null;
      _visibleQuote = null;
      _receivedThrough = window.items.lastOrNull?.id;
      _lastMarkedReadId = null;
      state = DirectConversationState(
        phase: DirectConversationPhase.ready,
        conversation: conversation,
        unreadAnchor: anchor,
        messages: mergeDirectMessages(const [], window.items),
        newerAfter: outside && window.hasMore ? window.items.last.id : null,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
      unawaited(_markLatestIncomingRead());
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      state = DirectConversationState(
        phase: DirectConversationPhase.failed,
        failure: mapApplicationFailure(error, '私聊会话加载失败。'),
      );
    }
  }

  Future<void> refresh({bool resetPagination = false}) async {
    if (state.isMutating || _markReadInFlight != null) return;
    if (state.phase != DirectConversationPhase.ready) {
      await loadInitial();
      return;
    }
    if (state.isRefreshing || state.loadingNewer) return;
    final epoch = ++_epoch;
    final before = state;
    state = before.copyWith(
      isRefreshing: true,
      isLoadingOlder: false,
      transientFailure: null,
    );
    try {
      final results = await Future.wait<Object>([
        _repository.fetchConversation(_conversationId),
        _repository.fetchMessages(conversationId: _conversationId),
      ]);
      if (!mounted || epoch != _epoch) return;
      final conversation = results[0] as DirectConversation;
      final page = results[1] as CursorPage<DirectMessage>;
      validateDirectMessageParticipants(conversation, page.items);
      // 正向窗口尚未追上末页，不把末页拼到中间造成跳读。
      final visible = state.newerAfter == null
          ? await bridgeDirectWindow(
              _repository,
              conversation,
              _receivedThrough,
              page,
              () =>
                  mounted &&
                  epoch == _epoch &&
                  state.phase == DirectConversationPhase.ready,
            )
          : page.items.where(
              (item) => state.messages.any((old) => old.id == item.id),
            );
      if (visible == null ||
          !mounted ||
          epoch != _epoch ||
          state.phase != DirectConversationPhase.ready) {
        return;
      }
      final current = state;
      if (current.newerAfter == null) {
        _receivedThrough = visible.lastOrNull?.id ?? _receivedThrough;
      }
      state = current.copyWith(
        conversation: conversation,
        messages: mergeDirectMessages(current.messages, visible),
        cursor: resetPagination ? page.cursor : current.cursor,
        hasMore: resetPagination ? page.hasMore : current.hasMore,
        isRefreshing: false,
        transientFailure: null,
      );
      unawaited(_markLatestIncomingRead());
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      state = directConversationReadFailure(
        state,
        mapApplicationFailure(error, '私聊会话刷新失败，请重试。'),
      );
    }
  }

  Future<void> loadOlder() async {
    if (state.phase != DirectConversationPhase.ready ||
        state.isLoadingOlder ||
        state.isMutating ||
        !state.hasMore) {
      return;
    }
    final epoch = _epoch;
    final before = state;
    state = before.copyWith(isLoadingOlder: true, transientFailure: null);
    try {
      final page = await fetchEarlierDirectMessages(
        _repository,
        before,
        () =>
            mounted &&
            epoch == _epoch &&
            state.phase == DirectConversationPhase.ready,
      );
      if (page == null || !mounted || epoch != _epoch) return;
      state = state.copyWith(
        messages: mergeDirectMessages(state.messages, page.items),
        cursor: page.cursor,
        hasMore: page.hasMore,
        isLoadingOlder: false,
      );
    } on ApiFailure catch (failure) {
      if (!mounted || epoch != _epoch) return;
      if (isDirectConversationInaccessible(failure)) {
        state = directConversationReadFailure(state, failure);
        return;
      } else if (failure.isInvalidCursor) {
        await refresh(resetPagination: true);
        return;
      }
      state = state.copyWith(isLoadingOlder: false, transientFailure: failure);
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      state = directConversationReadFailure(
        state,
        mapApplicationFailure(error, '更早消息加载失败。'),
      );
    }
  }

  Future<void> loadNewer() async {
    final after = state.newerAfter;
    final conversation = state.conversation;
    if (after == null ||
        conversation == null ||
        state.loadingNewer ||
        state.isRefreshing) {
      return;
    }
    final epoch = _epoch;
    state = state.copyWith(loadingNewer: true, transientFailure: null);
    try {
      final page = await _repository.fetchMessages(
        conversationId: _conversationId,
        after: after,
        limit: 50,
      );
      if (!mounted || epoch != _epoch) return;
      validateDirectMessageParticipants(conversation, page.items);
      final last = page.items.lastOrNull?.id;
      if (page.hasMore && (last == null || last == after)) {
        throw const ApiFailure.invalidResponse(
          diagnosticCode: 'DM_NEWER_WINDOW_STALLED',
        );
      }
      _receivedThrough = last ?? _receivedThrough;
      state = state.copyWith(
        messages: mergeDirectMessages(state.messages, page.items),
        newerAfter: page.hasMore ? last : null,
        loadingNewer: false,
      );
    } on Object catch (error) {
      if (!mounted || epoch != _epoch) return;
      state = directConversationReadFailure(
        state.copyWith(loadingNewer: false),
        mapApplicationFailure(error, '新消息加载失败，请重试。'),
      );
    }
  }

  void observeQuote(String? id) {
    _visibleQuote = id;
  }

  Future<void> pollLatest() async {
    if (!mounted ||
        _polling ||
        state.phase != DirectConversationPhase.ready ||
        state.isRefreshing ||
        _pollingPaused) {
      return;
    }
    _polling = true;
    final epoch = _epoch;
    try {
      final first = _visibleQuote ?? state.replySource?.id;
      if (readingAndMessages && first != null) {
        final checked = await fetchDirectQuoteWindow(_repository, state, first);
        if (!mounted ||
            epoch != _epoch ||
            _pollingPaused ||
            state.phase != DirectConversationPhase.ready) {
          return;
        }
        state = state.copyWith(
          messages: mergeDirectMessages(state.messages, checked),
        );
      }
      if (state.newerAfter != null) return;
      var anchor = _receivedThrough;
      var rounds = 0;
      do {
        final page = await _repository.fetchMessages(
          conversationId: _conversationId,
          after: anchor,
          limit: 50,
        );
        if (!mounted || epoch != _epoch || _pollingPaused) return;
        final conversation = state.conversation;
        if (conversation == null) return;
        validateDirectMessageParticipants(conversation, page.items);
        if (page.items.isNotEmpty) {
          state = state.copyWith(
            messages: mergeDirectMessages(state.messages, page.items),
            transientFailure: null,
          );
          anchor = page.items.last.id;
          _receivedThrough = anchor;
        }
        rounds++;
        if (!page.hasMore || page.items.isEmpty || rounds >= 10) break;
      } while (true);
      unawaited(_markLatestIncomingRead());
    } on ApiFailure catch (failure) {
      if (!mounted || epoch != _epoch) return;
      if (isDirectConversationInaccessible(failure)) {
        state = directConversationReadFailure(state, failure);
      } else if (failure.isInvalidCursor) {
        await refresh(resetPagination: true);
      }
    } on Object {
      // 轮询失败保持当前可读记录；显式刷新仍会展示诊断请求 ID。
    } finally {
      _polling = false;
    }
  }

  void selectReply(String? id) {
    if (!mounted || !readingAndMessages) return;
    if (id != null &&
        (state.conversation?.canSend != true ||
            state.conversation?.status != DirectConversationStatus.accepted ||
            !state.messages.any(
              (item) =>
                  item.conversationId == _conversationId &&
                  item.id == id &&
                  !item.isRecalled &&
                  !item.isOptimistic,
            ))) {
      return;
    }
    state = state.copyWith(replyToId: id);
  }

  Future<bool> send({
    String? content,
    String? mediaId,
    MediaUploadInput? mediaInput,
    String? stickerAssetId,
  }) async {
    if (state.phase != DirectConversationPhase.ready) {
      return false;
    }
    final conversation = state.conversation;
    if (conversation == null || !conversation.canSend) return false;
    if (mediaId != null && mediaInput != null) return false;
    final source = state.replySource;
    if (state.replyToId != null &&
        (source == null ||
            !readingAndMessages ||
            conversation.status != DirectConversationStatus.accepted)) {
      state = state.copyWith(
        replyToId: null,
        transientFailure: const ApiFailure(
          reason: FailureReason.validation,
          recoveryAction: FailureRecoveryAction.keepDraft,
          diagnosticCode: 'DM_REPLY_EXPIRED',
        ),
      );
      return false;
    }
    // 乐观消息仅保存引用标识，预览由当前可见原文或发送结果提供。
    final quote = source == null
        ? null
        : DirectMessageQuote(id: source.id, senderId: source.senderId);
    final requestId = _requestIdFactory();
    late final DirectMessageDraft draft;
    try {
      draft = DirectMessageDraft.normalized(
        clientRequestId: requestId,
        content: content,
        mediaId: mediaInput == null ? mediaId : 'pending-local-media',
        replyToMessageId: source?.id,
        stickerAssetId: stickerAssetId,
      );
    } on Object catch (error) {
      state = state.copyWith(
        transientFailure: mapApplicationFailure(error, '消息内容不符合要求。'),
      );
      return false;
    }
    final pendingJobs = _pendingMediaJobs;
    if (mediaInput != null && pendingJobs == null) return false;
    final optimistic = mediaInput == null
        ? DirectMessage.optimistic(
            replyTo: quote,
            conversationId: _conversationId,
            recipientId: conversation.otherUser.id,
            draft: draft,
            createdAt: DateTime.now().toUtc(),
          )
        : DirectMessage.optimisticPendingMedia(
            replyTo: quote,
            conversationId: _conversationId,
            recipientId: conversation.otherUser.id,
            clientRequestId: requestId,
            content: draft.content,
            createdAt: DateTime.now().toUtc(),
          );
    final pendingMedia = Map<String, PendingDirectMessageMedia>.of(
      state.pendingMedia,
    );
    if (mediaInput != null) {
      pendingMedia[optimistic.id] = pendingJobs!.register(
        optimistic.id,
        mediaInput.withPurpose(MediaUploadPurpose.directMessage),
      );
    }
    state = state.copyWith(
      messages: mergeDirectMessages(state.messages, [optimistic]),
      replyToId: null,
      pendingMedia: Map.unmodifiable(pendingMedia),
      transientFailure: null,
    );
    return _deliverOptimistic(optimistic.id);
  }

  Future<bool> retryMessage(String optimisticMessageId) async {
    final message = state.messages
        .where((item) => item.id == optimisticMessageId)
        .firstOrNull;
    if (state.phase != DirectConversationPhase.ready ||
        message?.canRetryDelivery != true ||
        (message?.localDraft == null &&
            !(_pendingMediaJobs?.contains(optimisticMessageId) ?? false))) {
      return false;
    }
    final failures = Map<String, ApiFailure>.of(state.sendFailures)
      ..remove(optimisticMessageId);
    state = state.copyWith(
      messages: state.messages
          .map(
            (item) => item.id == optimisticMessageId
                ? item.copyWith(
                    deliveryState: DirectMessageDeliveryState.sending,
                  )
                : item,
          )
          .toList(growable: false),
      failedDraft: null,
      sendFailures: Map.unmodifiable(failures),
      transientFailure: null,
    );
    return _deliverOptimistic(optimisticMessageId);
  }

  Future<bool> _deliverOptimistic(String optimisticMessageId) async {
    final optimistic = state.messages
        .where((item) => item.id == optimisticMessageId)
        .firstOrNull;
    final conversation = state.conversation;
    var draft = optimistic?.localDraft;
    if (optimistic == null || conversation == null) {
      return false;
    }
    var submitting = false;
    try {
      if (draft == null) {
        final mediaId = await _pendingMediaJobs!.resolveMediaId(
          optimisticMessageId,
          onProgress: (media) {
            if (!mounted ||
                state.phase != DirectConversationPhase.ready ||
                state.conversationCanceled) {
              return;
            }
            final pending = Map<String, PendingDirectMessageMedia>.of(
              state.pendingMedia,
            )..[optimisticMessageId] = media;
            state = state.copyWith(pendingMedia: Map.unmodifiable(pending));
          },
        );
        draft = DirectMessageDraft.normalized(
          clientRequestId: optimistic.clientRequestId!,
          replyToMessageId: optimistic.replyTo?.id,
          content: optimistic.content,
          mediaId: mediaId,
        );
      }
      if (!mounted ||
          state.phase != DirectConversationPhase.ready ||
          state.conversation?.canSend != true ||
          state.conversationCanceled) {
        return false;
      }
      final reply = draft.replyToMessageId;
      if (reply != null &&
          !state.messages.any(
            (item) =>
                item.id == reply && !item.isRecalled && !item.isOptimistic,
          )) {
        throw const ApiFailure(
          reason: FailureReason.validation,
          recoveryAction: FailureRecoveryAction.none,
          diagnosticCode: 'DM_PENDING_REPLY_EXPIRED',
        );
      }
      submitting = true;
      final message = await _repository.sendMessage(
        conversationId: _conversationId,
        draft: draft,
      );
      if (!mounted ||
          state.phase != DirectConversationPhase.ready ||
          state.conversationCanceled) {
        return false;
      }
      validateDirectMessageParticipants(conversation, [
        message,
      ], requireOutgoing: true);
      final remaining = state.messages.where(
        (item) => item.id != optimisticMessageId && item.id != message.id,
      );
      final failures = Map<String, ApiFailure>.of(state.sendFailures)
        ..remove(optimisticMessageId);
      final pending = Map<String, PendingDirectMessageMedia>.of(
        state.pendingMedia,
      )..remove(optimisticMessageId);
      _pendingMediaJobs?.remove(optimisticMessageId);
      state = state.copyWith(
        messages: mergeDirectMessages(remaining, [message]),
        transientFailure: null,
        failedDraft: state.failedDraft?.clientRequestId == draft.clientRequestId
            ? null
            : state.failedDraft,
        sendFailures: Map.unmodifiable(failures),
        pendingMedia: Map.unmodifiable(pending),
      );
      _beginCatchUpPolling();
      return true;
    } on Object catch (error) {
      if (!mounted ||
          state.phase != DirectConversationPhase.ready ||
          state.conversationCanceled) {
        return false;
      }
      if (submitting &&
          error is ApiFailure &&
          isDirectConversationInaccessible(error)) {
        state = directConversationReadFailure(state, error);
        return false;
      }
      final reference = draft?.replyToMessageId;
      if (submitting &&
          error is ApiFailure &&
          error.httpStatus == 400 &&
          reference != null) {
        // 不能从通用 400 推断原文是否撤回。只重读原消息，不重放发送。
        try {
          final checked = await fetchDirectQuoteWindow(
            _repository,
            state,
            reference,
          );
          if (!mounted || state.phase != DirectConversationPhase.ready) {
            return false;
          }
          state = state.copyWith(
            messages: mergeDirectMessages(state.messages, checked),
          );
        } on Object catch (checkError) {
          if (!mounted) return false;
          state = DirectConversationState(
            phase: DirectConversationPhase.failed,
            failure: mapApplicationFailure(checkError, '引用已不可查看，请重新打开会话。'),
          );
          return false;
        }
      }
      final processing = error is MediaProcessingPending;
      final failure = processing
          ? const ApiFailure(
              source: FailureSource.expected,
              reason: FailureReason.timeout,
            )
          : mapApplicationFailure(
              error is MediaProcessingLookupFailure ? error.cause : error,
              '消息发送失败，请重试。',
            );
      final failures = Map<String, ApiFailure>.of(state.sendFailures)
        ..[optimisticMessageId] = failure;
      state = state.copyWith(
        messages: state.messages
            .map(
              (item) => item.id == optimisticMessageId
                  ? item.copyWith(
                      deliveryState: processing
                          ? DirectMessageDeliveryState.processingPending
                          : DirectMessageDeliveryState.failed,
                    )
                  : item,
            )
            .toList(growable: false),
        transientFailure: null,
        failedDraft: optimistic.localDraft == null ? null : draft,
        sendFailures: Map.unmodifiable(failures),
      );
      return false;
    }
  }

  Future<bool> retrySend() async {
    final message = state.messages
        .where((item) => item.canRetryDelivery)
        .lastOrNull;
    return message == null ? false : retryMessage(message.id);
  }

  void abandonFailedDraft() {
    final message = state.messages
        .where((item) => item.canRetryDelivery)
        .lastOrNull;
    if (message != null) abandonFailedMessage(message.id);
  }

  void abandonFailedMessage(String optimisticMessageId) {
    final message = state.messages
        .where((item) => item.id == optimisticMessageId)
        .firstOrNull;
    if (message?.canRetryDelivery != true) return;
    final failures = Map<String, ApiFailure>.of(state.sendFailures)
      ..remove(optimisticMessageId);
    final pending = Map<String, PendingDirectMessageMedia>.of(
      state.pendingMedia,
    )..remove(optimisticMessageId);
    _pendingMediaJobs?.remove(optimisticMessageId);
    state = state.copyWith(
      messages: state.messages
          .where((item) => item.id != optimisticMessageId)
          .toList(growable: false),
      failedDraft:
          state.failedDraft?.clientRequestId == message?.clientRequestId
          ? null
          : state.failedDraft,
      sendFailures: Map.unmodifiable(failures),
      pendingMedia: Map.unmodifiable(pending),
      transientFailure: null,
    );
  }

  Future<bool> handleRequest({required bool accept}) async {
    final conversation = state.conversation;
    if (state.phase != DirectConversationPhase.ready ||
        state.isMutating ||
        conversation == null ||
        (accept ? !conversation.canAccept : !conversation.canDecline)) {
      return false;
    }
    final before = state;
    state = before.copyWith(
      action: accept
          ? DirectConversationAction.accepting
          : DirectConversationAction.declining,
      transientFailure: null,
    );
    try {
      final updated = await _repository.handleRequest(
        conversationId: _conversationId,
        accept: accept,
      );
      if (!mounted) return false;
      final current = state;
      state = current.copyWith(
        conversation: updated,
        messages: accept ? current.messages : const [],
        cursor: accept ? current.cursor : null,
        hasMore: accept && current.hasMore,
        action: null,
        actionTargetId: null,
        transientFailure: null,
      );
      await _notifyUnreadChanged();
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        action: null,
        actionTargetId: null,
        transientFailure: mapApplicationFailure(error, '消息请求处理失败，请重试。'),
      );
      return false;
    }
  }

  Future<bool> toggleArchive() async {
    final conversation = state.conversation;
    if (state.phase != DirectConversationPhase.ready ||
        state.isMutating ||
        conversation == null) {
      return false;
    }
    final archived = conversation.archivedAt == null;
    ++_epoch;
    state = state.copyWith(
      conversation: conversation.copyWith(
        archivedAt: archived ? DateTime.now() : null,
      ),
      isRefreshing: false,
      isLoadingOlder: false,
      action: DirectConversationAction.archiving,
      transientFailure: null,
    );
    final outcome = await const WriteReconciler()
        .run<DirectConversation, DirectConversation>(
          write: () => _repository.setArchived(
            conversationId: _conversationId,
            archived: archived,
          ),
          read: () => _repository.fetchConversation(_conversationId),
          targetReached: (value) => (value.archivedAt != null) == archived,
          failureMessage: '会话归档操作失败，请重试。',
          isCurrent: () => mounted,
        );
    if (!mounted || outcome.isDiscarded || state.conversation == null) {
      return false;
    }
    final confirmed = outcome.projection ?? outcome.writeValue ?? conversation;
    state = state.copyWith(
      conversation: state.conversation!.copyWith(
        archivedAt: confirmed.archivedAt,
      ),
      action: null,
      actionTargetId: null,
      transientFailure: outcome.status == WriteOutcomeStatus.completed
          ? null
          : outcome.failure,
    );
    return outcome.status == WriteOutcomeStatus.completed;
  }

  Future<bool> recall(String messageId, {DateTime? now}) async {
    final conversation = state.conversation;
    final message = state.messages
        .where((item) => item.id == messageId)
        .firstOrNull;
    if (state.phase != DirectConversationPhase.ready ||
        state.isMutating ||
        conversation == null ||
        message == null ||
        message.isRecalled ||
        !message.isMine(conversation.otherUser.id)) {
      return false;
    }
    final timestamp = now ?? DateTime.now().toUtc();
    if (timestamp.difference(message.createdAt.toUtc()) >
        const Duration(minutes: 10)) {
      state = state.copyWith(
        transientFailure: const ApiFailure(
          userMessage: '这条消息已超过十分钟撤回时限。',
          businessCode: 40908,
        ),
      );
      return false;
    }
    final before = state;
    state = before.copyWith(
      action: DirectConversationAction.recalling,
      actionTargetId: messageId,
      transientFailure: null,
    );
    try {
      final result = await _repository.recall(messageId);
      if (!mounted || state.phase != DirectConversationPhase.ready) {
        return false;
      }
      if (result.conversationCanceled) {
        state = state.copyWith(
          messages: const [],
          action: null,
          actionTargetId: null,
          transientFailure: null,
          conversationCanceled: true,
          replyToId: null,
          conversation: state.conversation?.copyWith(lastMessage: null),
        );
      } else {
        state = state.copyWith(
          messages: mergeDirectMessages(state.messages, [
            for (final item in state.messages)
              if (item.id == messageId) item.asRecalled(timestamp),
          ]),
          conversation: state.conversation?.lastMessage?.id == messageId
              ? state.conversation?.copyWith(lastMessage: null)
              : state.conversation,
          action: null,
          actionTargetId: null,
          transientFailure: null,
        );
      }
      await _notifyUnreadChanged();
      return true;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        action: null,
        actionTargetId: null,
        transientFailure: mapApplicationFailure(error, '消息撤回失败，请重试。'),
      );
      return false;
    }
  }

  void markVisible(String id) {
    if (!mounted ||
        !readingAndMessages ||
        _pollingPaused ||
        state.conversation?.status != DirectConversationStatus.accepted) {
      return;
    }
    final index = state.messages.indexWhere(
      (item) =>
          item.id == id &&
          !item.isOptimistic &&
          item.senderId == state.conversation?.otherUser.id,
    );
    if (index < 0 ||
        index <
            state.messages.indexWhere(
              (item) => item.id == state.unreadAnchor,
            ) ||
        index <
            state.messages.indexWhere((item) => item.id == _visibleIncoming)) {
      return;
    }
    _visibleIncoming = id;
    unawaited(_markLatestIncomingRead());
  }

  Future<void> _markLatestIncomingRead() async {
    final conversation = state.conversation;
    if (conversation == null) return;
    final incoming = _latestIncomingMessage();
    if (incoming == null || incoming.id == _lastMarkedReadId) {
      return;
    }
    if (_markReadInFlight != null) return;
    final targetId = incoming.id;
    final finishUnread = readingAndMessages
        ? null
        : _onOptimisticRead?.call(conversation);
    if (!readingAndMessages) {
      state = state.copyWith(
        conversation: conversation.copyWith(unreadCount: 0),
      );
    }
    final operation = Future<void>.sync(
      () => _repository.markRead(
        conversationId: _conversationId,
        throughMessageId: targetId,
      ),
    );
    _markReadInFlight = operation;
    var marked = false;
    try {
      await operation;
      if (!mounted) return;
      marked = true;
      _lastMarkedReadId = targetId;
      if (state.newerAfter == null &&
          state.messages
                  .where((item) => item.senderId == conversation.otherUser.id)
                  .lastOrNull
                  ?.id ==
              targetId) {
        state = state.copyWith(
          conversation: state.conversation?.copyWith(unreadCount: 0),
        );
      }
      await _notifyUnreadChanged();
    } on Object {
      if (mounted && !readingAndMessages) {
        final current = state.conversation;
        if (current != null) {
          state = state.copyWith(
            conversation: current.copyWith(
              unreadCount: current.unreadCount + conversation.unreadCount,
            ),
          );
        }
      }
    } finally {
      finishUnread?.call(marked);
      _markReadInFlight = null;
      if (mounted &&
          marked &&
          _latestIncomingMessage()?.id != _lastMarkedReadId) {
        unawaited(_markLatestIncomingRead());
      }
    }
  }

  DirectMessage? _latestIncomingMessage() {
    final otherUserId = state.conversation?.otherUser.id;
    if (otherUserId == null) return null;
    return state.messages
        .where(
          (message) =>
              !message.isOptimistic &&
              message.senderId == otherUserId &&
              (!readingAndMessages || message.id == _visibleIncoming),
        )
        .lastOrNull;
  }

  Future<void> _notifyUnreadChanged() async {
    try {
      await _onUnreadChanged?.call();
    } on Object {
      // 会话操作已经成功，角标校准失败不回滚业务结果。
    }
  }

  void pausePolling() {
    _pollingPaused = true;
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void resumePolling() {
    if (!mounted) return;
    _pollingPaused = false;
    _beginCatchUpPolling();
    unawaited(pollLatest());
  }

  void _beginCatchUpPolling() {
    if (_pollingPaused || _pollInterval <= Duration.zero) return;
    _catchUpPollsRemaining = 3;
    _schedulePoll(_catchUpPollInterval);
  }

  void _schedulePoll(Duration interval) {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_pollingPaused || interval <= Duration.zero) return;
    _pollTimer = Timer(interval, () {
      unawaited(pollLatest());
      if (_catchUpPollsRemaining > 0) {
        _catchUpPollsRemaining--;
        _schedulePoll(
          _catchUpPollsRemaining > 0 ? _catchUpPollInterval : _pollInterval,
        );
      } else {
        _schedulePoll(_pollInterval);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pendingMediaJobs?.dispose();
    super.dispose();
  }
}

final directConversationControllerProvider = StateNotifierProvider.autoDispose
    .family<DirectConversationController, DirectConversationState, String>(
      (ref, conversationId) {
        ref.watch(viewerScopeProvider);
        return DirectConversationController(
          conversationId,
          ref.watch(directMessageRepositoryProvider),
          autoStart: ref.watch(authenticatedViewerProvider),
          readingAndMessages: ref.watch(
            appCapabilitiesProvider.select((value) => value.readingAndMessages),
          ),
          mediaUploadGateway: ref.watch(mediaUploadGatewayPortProvider),
          onOptimisticRead: ref
              .read(directUnreadControllerProvider.notifier)
              .beginRead,
          onUnreadChanged: () =>
              ref.read(directUnreadControllerProvider.notifier).refresh(),
        );
      },
      dependencies: [
        viewerScopeProvider,
        authenticatedViewerProvider,
        appCapabilitiesProvider,
        directMessageRepositoryProvider,
        mediaUploadGatewayPortProvider,
        directUnreadControllerProvider,
      ],
    );
