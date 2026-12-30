import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_author_filter_restore.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_position_button.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_selection_scope.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_cover.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_window_prefetch.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_reply_action_bar.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/posts/application/post_controllers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_thread_context_ports.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_discussion_author.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/discussion_shortcuts.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_composer_sheet.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_composer_targets.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_discussion_states.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_replies_content.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_reply_context.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_reply_filters.dart';

class PostRepliesPage extends ConsumerStatefulWidget {
  const PostRepliesPage({
    required this.threadId,
    required this.rootPostId,
    this.focusedReplyId,
    this.timeReference,
    super.key,
  });

  final String threadId;
  final String rootPostId;
  final String? focusedReplyId;
  final DateTime? timeReference;

  @override
  ConsumerState<PostRepliesPage> createState() => _PostRepliesPageState();
}

class _PostRepliesPageState extends ConsumerState<PostRepliesPage> {
  final _pageInstanceToken = Object();
  final _targetKey = GlobalKey();
  final _countKey = GlobalKey();
  final _itemListKey = GlobalKey();
  final _scrollController = ScrollController();
  final _composeObstructionKey = GlobalKey();
  late final ReadingQuickScrollController _quickScroll =
      ReadingQuickScrollController(
        scrollController: _scrollController,
        onUserNavigation: _resumeReading,
      );
  var _openingComposer = false;
  bool _wasCurrent = false;
  var _targetAttempt = 0;
  var _targetRevealed = false;
  var _targetCancelled = false;
  final _selection = DiscussionSelectionController();
  late final _prefetch = DiscussionWindowPrefetch(
    reading: _quickScroll,
    isMounted: () => mounted,
    canMutate: () =>
        !_selection.active && ModalRoute.of(context)?.isCurrent == true,
  );
  late final _navigation =
      DiscussionNavigation<({PostReplyOrder order, String? authorId})>(
        reading: _quickScroll,
        currentScope: () {
          final state = ref.read(_provider);
          return (order: state.order, authorId: state.authorId);
        },
        locate: ({number, postId, required scope, required active}) => ref
            .read(_provider.notifier)
            .locate(
              number: number,
              postId: postId,
              order: scope.order,
              authorId: scope.authorId,
              active: active,
            ),
      )..addListener(_onLocated);
  PostDiscussionControllerProvider get _provider =>
      postDiscussionControllerProvider((
        pageInstanceToken: _pageInstanceToken,
        target: (rootPostId: rootPostId, focusedReplyId: widget.focusedReplyId),
      ));
  void _onLocated() {
    if (mounted) {
      setState(() {
        _targetAttempt++;
        _targetRevealed = false;
        _targetCancelled = false;
      });
    }
  }

  void _readingChanged() {
    if (mounted) {
      ref.read(_provider.notifier).visibleReplyId =
          _quickScroll.visibleBookmark?.id;
    }
  }

  @override
  void initState() {
    super.initState();
    _quickScroll.addListener(_readingChanged);
    _selection.addListener(() => _prefetch.resume());
  }

  void _resumeReading() {
    if (_navigation.cancelPending()) {
      ref.read(_provider.notifier).cancelLocate();
    }
  }

  void _openNumber() {
    _resumeReading();
    unawaited(
      showDiscussionNavigation(
        context: context,
        navigation: _navigation,
        replies: true,
        onCancelPending: _resumeReading,
        maxNumber: ref.read(_provider).maxNumber,
      ),
    );
  }

  final _authorFilterRestore =
      DiscussionAuthorFilterRestoreCoordinator<PostDiscussionAuthor>(
        authorIdOf: (author) => author.userId,
      );

  String get threadId => widget.threadId;
  String get rootPostId => widget.rootPostId;
  String? get focusedReplyId =>
      _targetCancelled ? null : _navigation.targetId ?? widget.focusedReplyId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) != false;
    if (_wasCurrent && !current) _resumeReading();
    _wasCurrent = current;
  }

  @override
  void didUpdateWidget(covariant PostRepliesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusedReplyId != widget.focusedReplyId ||
        oldWidget.rootPostId != widget.rootPostId ||
        oldWidget.threadId != widget.threadId) {
      _navigation.clear();
      _targetAttempt += 1;
      _targetRevealed = false;
      _targetCancelled = false;
    }
  }

  @override
  void dispose() {
    _selection.dispose();
    _prefetch.dispose();
    _navigation.dispose();
    _quickScroll.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    final actionsProvider = postActionControllerProvider(threadId);
    final authorsProvider = postReplyDiscussionAuthorsProvider(rootPostId);
    final viewerScope = ref.watch(viewerScopeProvider);
    ref.listen(postDiscussionChangeProvider(rootPostId), (_, change) {
      if (change == null || identical(change.source, _pageInstanceToken)) {
        return;
      }
      final controller = ref.read(provider.notifier);
      final deleted = change.deletedReplyId;
      final state = ref.read(provider);
      if (state.phase == PostDiscussionPhase.restricted) return;
      ref.invalidate(authorsProvider);
      if (deleted == null) ref.invalidate(postThreadContextProvider(threadId));
      if (deleted != null && deleted == focusedReplyId) {
        _navigation.cancelTarget();
        setState(() => _targetCancelled = true);
      }
      if (state.phase != PostDiscussionPhase.ready) {
        unawaited(controller.load(locateEntry: !_targetCancelled));
      } else if (deleted != null &&
          state.replies.any((reply) => reply.id == deleted)) {
        _quickScroll.preserveVisiblePosition();
        unawaited(controller.removeDeletedReply(deleted));
      } else {
        unawaited(controller.refresh(afterMutation: true));
      }
    });
    ref.listen(viewerScopeProvider, (previous, next) {
      if (previous == null || previous == next) return;
      _navigation.clear();
      _targetAttempt += 1;
      _targetRevealed = false;
      _targetCancelled = false;
      if (previous.session != next.session) {
        ref
          ..invalidate(actionsProvider)
          ..invalidate(authorsProvider);
      }
    });
    final state = ref.watch(provider);
    final isTargetEntry = focusedReplyId != null;
    _quickScroll.synchronize(
      hasBefore: state.hasBefore,
      hasAfter: state.hasMore,
      contentRevision: (state.root, state.replies),
      scope: (threadId, rootPostId, state.order, state.authorId, viewerScope),
      enabled:
          (!isTargetEntry || _targetRevealed) &&
          state.phase == PostDiscussionPhase.ready &&
          state.root?.threadId == threadId &&
          MediaQuery.viewInsetsOf(context).bottom == 0,
    );
    final controller = ref.read(provider.notifier);
    controller.canApplyPage = () => _prefetch.canApply;
    controller.beforeWindowApply = _quickScroll.preserveVisiblePosition;
    _prefetch.update(
      beforeCursor: state.window?.beforeCursor,
      afterCursor: state.window?.afterCursor,
      paginationRevision: controller.paginationRevision,
      ids: state.replies.map((item) => item.id).toList(),
      ready:
          (!isTargetEntry || _targetRevealed) &&
          state.phase == PostDiscussionPhase.ready &&
          !state.isRefreshing &&
          !state.isPrefetchingReplies &&
          state.transientFailure == null,
      hasBefore: state.hasBefore,
      hasAfter: state.hasMore,
      load: (before) => controller.loadAdjacent(before: before),
    );
    final actions = ref.watch(actionsProvider);
    // 账号或可见范围变更时，不能让新页面沿用上一次的目录和权限。
    final discussionAuthors = ref.watch(authorsProvider).unwrapPrevious();
    _authorFilterRestore.scheduleIfMissing(
      scopeId: rootPostId,
      selectedAuthorId: state.authorId,
      authors: discussionAuthors,
      readCurrent: () => (
        selectedAuthorId: ref.read(provider).authorId,
        authors: ref.read(authorsProvider).unwrapPrevious(),
      ),
      clearAuthor: () => ref.read(provider.notifier).setAuthor(null),
      isMounted: () => mounted,
    );
    final threadContext = ref
        .watch(postThreadContextProvider(threadId))
        .unwrapPrevious()
        .valueOrNull;
    final session = ref.watch(sessionControllerProvider);
    final viewerId = ref.read(sessionControllerProvider.notifier).currentUserId;
    final routeCanPop = ModalRoute.of(context)?.canPop ?? false;
    final readyRoot =
        state.phase == PostDiscussionPhase.ready &&
            state.root?.threadId == threadId
        ? state.root
        : null;
    final targetIndex = focusedReplyId == null
        ? -1
        : state.replies.indexWhere((reply) => reply.id == focusedReplyId);
    final canLocateTarget =
        isTargetEntry &&
        state.phase == PostDiscussionPhase.ready &&
        readyRoot != null &&
        !state.isRefreshing;
    final targetIssue =
        isTargetEntry &&
            !_targetRevealed &&
            state.phase == PostDiscussionPhase.ready &&
            state.transientFailure != null
        ? WenyouStatusBanner(
            tone: WenyouStatusTone.error,
            message: state.transientFailure!.userMessage,
            detail: wenyouFailureDetail(state.transientFailure),
            action: TextButton(
              onPressed: () => _retryFocusedEntry(provider),
              child: const Text('重试定位'),
            ),
          )
        : null;
    final discussionBody = switch (state.phase) {
      PostDiscussionPhase.loading => WenyouPageBody(
        maxWidth: 600,
        child: WenyouDetailSkeleton(
          label: isTargetEntry ? '正在定位目标回复' : '正在加载楼中楼讨论',
        ),
      ),
      PostDiscussionPhase.failed => PostDiscussionFailure(
        failure: state.failure,
        onRetry: () => ref.read(provider.notifier).load(),
      ),
      PostDiscussionPhase.restricted => PostDiscussionFailure(
        failure: state.failure,
        onRetry: null,
      ),
      PostDiscussionPhase.ready =>
        readyRoot == null
            ? const PostRouteMismatch()
            : WenyouRefreshIndicator(
                onRefresh: () => _refreshDiscussion(provider),
                child: PostDiscussionList(
                  ownerId: threadContext?.ownerId,
                  supportsRpIdentity:
                      threadContext?.supportsRpIdentity ?? false,
                  state: state,
                  countKey: _countKey,
                  onLocate: state.maxNumber > 0 ? _openNumber : null,
                  actions: actions,
                  viewerId: viewerId,
                  authenticated: session.isAuthenticated,
                  focusedReplyId: isTargetEntry ? focusedReplyId : null,
                  targetKey: _targetKey,
                  itemListKey: _itemListKey,
                  scrollController: _scrollController,
                  quickScroll: _quickScroll,
                  canReport: threadContext?.canReport ?? false,
                  canManageThread: threadContext?.canManageThread ?? false,
                  discussionAuthors: discussionAuthors,
                  onRetryAuthors: () => ref.invalidate(authorsProvider),
                  onOrderChanged: (order) {
                    _cancelTargetForUserFilter();
                    _quickScroll.close();
                    ref.read(provider.notifier).setOrder(order);
                  },
                  onAuthorChanged: _changeAuthor,
                  onOriginal: _openOriginal,
                  onRetry: () =>
                      ref.read(provider.notifier).retryTransientFailure(),
                  timeReference: widget.timeReference,
                  onCompose: (target) =>
                      _compose(context, ref, provider, target),
                  onDelete: (post, root) => _delete(
                    context,
                    ref,
                    provider,
                    actionsProvider,
                    post,
                    root: root,
                  ),
                  onTogglePin: (post) =>
                      _togglePin(context, ref, provider, post),
                ),
              ),
    };
    final readingWithTarget =
        isTargetEntry &&
            state.phase != PostDiscussionPhase.failed &&
            state.phase != PostDiscussionPhase.restricted &&
            (readyRoot != null || state.phase == PostDiscussionPhase.loading)
        ? DiscussionTargetCover(
            scope: (
              threadId,
              rootPostId,
              focusedReplyId,
              viewerScope,
              _targetAttempt,
            ),
            targetId: focusedReplyId!,
            loadingLabel: '正在定位目标回复',
            revealedLabel: '已定位到目标回复',
            targetKey: _targetKey,
            itemListKey: _itemListKey,
            scrollController: _scrollController,
            targetIndex: targetIndex,
            itemCount: state.replies.length,
            canLocate: canLocateTarget,
            isLoadingPage: state.isPrefetchingReplies,
            hasMore: state.window != null,
            targetOffset: _navigation.targetOffset,
            targetOffsetResolver: () =>
                _quickScroll.offsetForBookmark(_navigation.targetBookmark),
            onLoadMore: () => unawaited(
              ref.read(provider.notifier).locateReply(focusedReplyId!),
            ),
            onRetry: () => _retryFocusedEntry(provider),
            onBack: () => _goBack(context),
            issue: targetIssue,
            onRevealed: () {
              if (mounted && !_targetRevealed) {
                setState(() => _targetRevealed = true);
              }
            },
            onCovered: () {
              if (mounted && _targetRevealed) {
                setState(() => _targetRevealed = false);
              }
            },
            child: discussionBody,
          )
        : discussionBody;
    return PopScope<Object?>(
      canPop: routeCanPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goToRoot(context);
      },
      child: Scaffold(
        appBar: WenyouReadingAppBar(
          leading: routeCanPop
              ? null
              : BackButton(onPressed: () => _goBack(context)),
          title: readyRoot == null
              ? const Text('楼中楼讨论')
              : PostDiscussionTitle(root: readyRoot),
          actions: [
            if (readyRoot != null &&
                state.maxNumber > 0 &&
                (!isTargetEntry || _targetRevealed))
              DiscussionPositionButton(
                reading: _quickScroll,
                entryKey: _countKey,
                onPressed: _openNumber,
                replies: true,
              ),
            _returnToRootAction(context),
          ],
        ),
        body: ReadingProgressViewport(
          controller: _quickScroll,
          onUserDrag: _resumeReading,
          hasMore: (!isTargetEntry || _targetRevealed) && state.hasMore,
          loading:
              (!isTargetEntry || _targetRevealed) && state.isPrefetchingReplies,
          loadFailed:
              (!isTargetEntry || _targetRevealed) &&
              state.transientFailure != null &&
              state.retryAction == PostDiscussionRetryAction.loadMore,
          child: DiscussionSelectionScope(
            controller: _selection,
            child: readingWithTarget,
          ),
        ),
        // 保持测量节点稳定，避免切号期间 Scaffold 同时保留新旧发表入口。
        // Scaffold 已将阅读视口缩短到底栏上缘，不再重复扣除底栏高度。
        bottomNavigationBar: KeyedSubtree(
          key: _composeObstructionKey,
          child: ExcludeSemantics(
            excluding: isTargetEntry && !_targetRevealed,
            child: IgnorePointer(
              ignoring: isTargetEntry && !_targetRevealed,
              child: readyRoot == null
                  ? const SizedBox.shrink()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (state.authorId case final author?)
                          DiscussionAuthorNotice(
                            authorId: author,
                            directory: discussionAuthors,
                            onClear: () => _changeAuthor(null),
                          ),
                        WenyouReplyActionBar(
                          children: [
                            Expanded(
                              child: WenyouReplyFieldAction(
                                key: const Key('post-reply-compose'),
                                fieldKey: const Key('post-reply-compose-field'),
                                authenticated: session.isAuthenticated,
                                onPressed: session.isAuthenticated
                                    ? () => _compose(
                                        context,
                                        ref,
                                        provider,
                                        postReplyTarget(readyRoot, readyRoot),
                                      )
                                    : () => context.pushNamed(
                                        'login',
                                        queryParameters: {
                                          'returnTo': _location(),
                                        },
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  void _retryFocusedEntry(PostDiscussionControllerProvider provider) {
    if (!mounted) return;
    setState(() {
      _targetAttempt += 1;
      _targetRevealed = false;
      _targetCancelled = false;
    });
    unawaited(ref.read(provider.notifier).load());
  }

  Future<void> _refreshDiscussion(
    PostDiscussionControllerProvider provider, {
    bool afterMutation = false,
  }) async {
    ref.invalidate(postReplyDiscussionAuthorsProvider(rootPostId));
    ref.invalidate(postThreadContextProvider(threadId));
    await ref.read(provider.notifier).refresh(afterMutation: afterMutation);
  }

  // 写入可能晚于页面退出。只向操作开始时同一父楼、同一访问范围的页面发送确认。
  VoidCallback _captureChange({String? deletedReplyId}) {
    final changes = ref.read(postDiscussionChangeProvider(rootPostId).notifier);
    final change = PostDiscussionChange(
      source: _pageInstanceToken,
      deletedReplyId: deletedReplyId,
    );
    return () {
      if (changes.mounted) changes.state = change;
    };
  }

  void _changeAuthor(String? author) {
    _cancelTargetForUserFilter();
    _quickScroll.close();
    unawaited(ref.read(_provider.notifier).setAuthor(author));
  }

  Future<void> _openOriginal(PostItem source) async {
    final id = source.replyToPostId;
    if (id == null ||
        source.parentPostId != rootPostId ||
        source.threadId != threadId) {
      return;
    }
    final route = ModalRoute.of(context);
    final viewer = ref.read(viewerScopeProvider);
    bool active() =>
        mounted &&
        route?.isCurrent != false &&
        ref.read(viewerScopeProvider) == viewer;
    _quickScroll.close();
    if (id == rootPostId) {
      _resumeReading();
      final previous = _quickScroll.captureBookmark();
      final scope = _quickScroll.scope;
      _scrollController.jumpTo(_scrollController.position.minScrollExtent);
      showWenyouSnackBar(
        context,
        '已定位到原楼层。',
        actionLabel: '回到刚才',
        onAction: () {
          if (active() && _quickScroll.scope == scope) {
            unawaited(
              _locateReply(
                previous?.id ?? source.id,
                active,
                offset: previous?.offset,
              ),
            );
          }
        },
      );
      return;
    }
    await _locateReply(id, active, source: source);
  }

  Future<void> _locateReply(
    String id,
    bool Function() active, {
    PostItem? source,
    double? offset,
  }) async {
    try {
      final result = await _navigation.goToPost(
        id,
        active: active,
        entryOffset: offset,
        rememberPrevious: source != null,
        fallback: source == null
            ? null
            : ReadingBookmark(
                id: source.id,
                number: source.replyNumber,
                offset: 0,
                scope: _quickScroll.scope,
              ),
      );
      if (!mounted || result == null || !active() || source == null) return;
      showDiscussionNavigationResult(
        context: context,
        navigation: _navigation,
        replies: true,
        cleared: result.clearedAuthor,
      );
    } on Object catch (error) {
      if (!mounted || !active()) return;
      final message = wenyouFailureMessage(
        mapApplicationFailure(error, '定位失败，请重试。'),
        objectName: '原回复',
        operationName: '定位',
      );
      if (message == null) return;
      showWenyouSnackBar(context, message, tone: WenyouSnackBarTone.error);
    }
  }

  void _cancelTargetForUserFilter() {
    _navigation.clear();
    if (focusedReplyId == null || _targetCancelled) return;
    setState(() => _targetCancelled = true);
  }

  void _goBack(BuildContext context) =>
      Navigator.of(context).canPop() ? context.pop() : _goToRoot(context);

  void _goToRoot(BuildContext context) => context.go(
    AppRouteLocations.thread(threadId, postId: rootPostId),
    extra: WenyouRouteTransitionIntent.instantFallback,
  );

  Widget _returnToRootAction(BuildContext context) {
    return IconButton(
      tooltip: '返回原楼层',
      onPressed: () => _goToRoot(context),
      icon: const WenyouIcon(WenyouIconIds.contentLayers),
    );
  }

  String _location() {
    final query = <String, String>{'post': ?focusedReplyId};
    return Uri(
      pathSegments: ['', 'threads', threadId, 'posts', rootPostId, 'replies'],
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  Future<void> _compose(
    BuildContext context,
    WidgetRef ref,
    PostDiscussionControllerProvider provider,
    PostComposerTarget target,
  ) async {
    _quickScroll.close();
    if (_openingComposer) return;
    _openingComposer = true;
    final openedSessionScope = ref.read(sessionScopeProvider);
    final notifyReaders = _captureChange();
    try {
      final discussion = ref.read(provider);
      final result = await showPostComposerSheet(
        replyDestination: discussionReplyDestination(
          target,
          discussion.root,
          discussion.replies,
        ),
        supportsRpIdentity:
            ref
                .read(postThreadContextProvider(target.threadId))
                .unwrapPrevious()
                .valueOrNull
                ?.supportsRpIdentity ??
            false,
        context: context,
        target: target,
      );
      if (result != null) notifyReaders();
      if (!mounted) return;
      if (ref.read(sessionScopeProvider) != openedSessionScope) return;
      if (result != null) {
        await _refreshDiscussion(provider, afterMutation: true);
      }
    } finally {
      _openingComposer = false;
      _prefetch.resume();
      if (mounted) setState(() {});
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PostDiscussionControllerProvider provider,
    AutoDisposeStateNotifierProvider<PostActionController, PostActionState>
    actionsProvider,
    PostItem post, {
    required bool root,
  }) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: root ? '删除原楼层？' : '删除这条回复？',
      message: root ? '原楼层删除后，楼中楼讨论将不再可访问。' : '删除后无法恢复。',
      confirmLabel: '删除',
      cancelLabel: '取消',
      tone: WenyouConfirmationTone.destructive,
    );
    if (confirmed != true || !context.mounted) return;
    final notifyReaders = _captureChange(deletedReplyId: root ? null : post.id);
    final removed = await ref.read(actionsProvider.notifier).remove(post);
    if (!removed) return;
    notifyReaders();
    if (!context.mounted) return;
    if (root) {
      context.go(AppRouteLocations.thread(threadId));
    } else {
      ref.invalidate(postReplyDiscussionAuthorsProvider(rootPostId));
      if (focusedReplyId == post.id) {
        _navigation.cancelTarget();
        setState(() => _targetCancelled = true);
      }
      _quickScroll.preserveVisiblePosition();
      await ref.read(provider.notifier).removeDeletedReply(post.id);
    }
  }

  Future<void> _togglePin(
    BuildContext context,
    WidgetRef ref,
    PostDiscussionControllerProvider provider,
    PostItem post,
  ) async {
    final actionsProvider = postActionControllerProvider(threadId);
    final actions = ref.read(actionsProvider.notifier);
    final notifyReaders = _captureChange();
    final updated = await actions.setPinned(post, pinned: !post.isPinned);
    if (updated) notifyReaders();
    if (!context.mounted) return;
    if (updated) {
      showWenyouSnackBar(
        context,
        post.isPinned ? '已取消楼层置顶。' : '楼层已置顶。',
        tone: WenyouSnackBarTone.success,
      );
      await _refreshDiscussion(provider, afterMutation: true);
    } else if (ref.read(actionsProvider).failure?.httpStatus == 403) {
      ref.invalidate(postThreadContextProvider(threadId));
      await _refreshDiscussion(provider);
    }
  }
}
