import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/diagnostics/debug_diagnostic_console.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_position_button.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_selection_scope.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_cover.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_window_prefetch.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/reading_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_scroll_policy.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/posts/application/post_controllers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/posts/application/post_render_diagnostics.dart';
import 'package:wenyousite_mobile/features/posts/discussion.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_composer_sheet.dart';
import 'package:wenyousite_mobile/features/reports/domain/report_models.dart';
import 'package:wenyousite_mobile/features/reports/presentation/report_widgets.dart';
import 'package:wenyousite_mobile/features/social/application/thread_subscription_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_published_floor_navigation.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_saved_post.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_app_bar_actions.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_bottom_bar.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_overview.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_reading_content.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_render_diagnostics.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_sections.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_target_utils.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_membership_controls.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_new_floors.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_published_floor_reading.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_reading_visit.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';
import 'package:wenyousite_mobile/features/wallet/presentation/wallet_widgets.dart';

class ThreadDetailPage extends ConsumerStatefulWidget {
  const ThreadDetailPage({
    required this.threadId,
    this.entryTarget = const ThreadDetailEntryTarget.none(),
    this.enableRenderDiagnostics = wenyouFieldDiagnosticsEnabled,
    super.key,
  });

  final String threadId;
  final ThreadDetailEntryTarget entryTarget;
  final bool enableRenderDiagnostics;

  @override
  ConsumerState<ThreadDetailPage> createState() => _ThreadDetailPageState();
}

class _ThreadDetailPageState extends ConsumerState<ThreadDetailPage> {
  final _pageInstanceToken = Object();
  final _subthreadScroll = ThreadDetailSubthreadScrollCoordinator();
  final _targetKey = GlobalKey();
  final _countKey = GlobalKey();
  final _itemListKey = GlobalKey();
  final _entryTargetCoordinator = ThreadDetailEntryTargetCoordinator();
  final _publishedNavigation = ThreadPublishedFloorNavigation();
  late final _latestRequest = ThreadLatestPostRequest(
    onStart: _cancelPendingLocate,
  );
  bool _entryDismissed = false;
  bool _wasCurrent = false;
  int? _publishedMetadataRevision;
  late final ReadingQuickScrollController _quickScroll =
      ReadingQuickScrollController(
        scrollController: _subthreadScroll.controller,
        pinnedHeaderKey: _subthreadScroll.headerKey,
        onUserNavigation: () {
          _manualReading();
          _publishedNavigation.release();
        },
      );
  late final _visit = ThreadReadingVisit(
    ref.read(threadReadingHistoryProvider),
    _quickScroll,
    () {
      if (mounted) setState(() {});
    },
  );

  void _manualReading() {
    _visit.dismiss();
    _cancelPendingNavigation();
  }

  String? _lastOpenedReplyTargetId;
  final _selection = DiscussionSelectionController();
  late final _prefetch = DiscussionWindowPrefetch(
    reading: _quickScroll,
    isMounted: () => mounted,
    canMutate: () =>
        !_selection.active && ModalRoute.of(context)?.isCurrent == true,
  );
  ThreadPostTargetModel? _numberTarget;
  ThreadDetailEntryTarget get _entryTarget {
    final id = _navigation.targetId;
    if (id != null) return ThreadDetailEntryTarget.post(id);
    return _entryDismissed
        ? const ThreadDetailEntryTarget.none()
        : widget.entryTarget;
  }

  late final _navigation =
      DiscussionNavigation<
          ({String subthreadId, ThreadFloorOrder order, String? authorId})
        >(
          reading: _quickScroll,
          onReturnStarted: _latestRequest.cancel,
          currentScope: () {
            final state = ref.read(_detailProvider);
            return (
              subthreadId: state.selectedSubthreadId!,
              order: state.floorOrder,
              authorId: state.floorAuthorId,
            );
          },
          locate: ({number, postId, required scope, required active}) => ref
              .read(_detailProvider.notifier)
              .locate(
                number: number,
                postId: postId,
                subthreadId: scope.subthreadId,
                order: scope.order,
                authorId: scope.authorId,
                active: active,
              ),
        )
        ..addListener(_onLocated);
  void _onLocated() {
    if (!mounted) return;
    final state = ref.read(_detailProvider);
    final floor = state.floors
        .where((item) => item.id == _navigation.targetId)
        .firstOrNull;
    if (floor == null) return;
    setState(() {
      if (!_publishedNavigation.loading) _publishedNavigation.clear();
      _numberTarget = ThreadPostTargetModel(
        requestedPostId: floor.id,
        threadId: widget.threadId,
        subthreadId: state.selectedSubthreadId!,
        floor: floor,
      );
      _targetAttempt++;
      _targetRevealed = false;
      _entryTargetCoordinator.rearmForRetry();
    });
  }

  void _readingChanged() {
    if (mounted) {
      _visit.changed();
      ref.read(_detailProvider.notifier).visibleFloorId =
          _quickScroll.visibleBookmark?.id;
    }
  }

  @override
  void initState() {
    super.initState();
    _quickScroll.addListener(_readingChanged);
    _publishedNavigation.addListener(_publishedChanged);
    _selection.addListener(() => _prefetch.resume());
  }

  void _openNumber() {
    _cancelPendingNavigation();
    if (_publishedNavigation.loading) _publishedNavigation.release();
    unawaited(
      showDiscussionNavigation(
        context: context,
        navigation: _navigation,
        replies: false,
        onCancelPending: _cancelPendingNavigation,
        maxNumber: ref.read(_detailProvider).maxNumber,
      ),
    );
  }

  void _cancelPendingNavigation() {
    _latestRequest.cancel();
    _cancelPendingLocate();
  }

  // 查最新发言和返回原楼的请求可能先后到达，以最后一次点击为准。
  void _cancelPendingLocate() {
    if (_navigation.cancelPending()) {
      ref.read(_detailProvider.notifier).cancelLocate();
    }
  }

  void _cancelNumberNavigation() {
    _latestRequest.cancel();
    _entryDismissed = true;
    _publishedNavigation.clear();
    _navigation.clear();
    _numberTarget = null;
    _entryTargetCoordinator.cancelForUserSelection();
  }

  final _renderDiagnostics = ThreadDetailRenderDiagnosticCoordinator();
  final _renderGeometry = ThreadDetailRenderGeometryProbe();
  var _targetAttempt = 0;
  var _targetRevealed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context) != false;
    if (_wasCurrent && !current) _cancelPendingNavigation();
    _wasCurrent = current;
  }

  @override
  void dispose() {
    _visit.dispose();
    _latestRequest.dispose();
    _publishedNavigation.dispose();
    _selection.dispose();
    _prefetch.dispose();
    _navigation.dispose();
    _quickScroll.dispose();
    _renderGeometry.dispose();
    _subthreadScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ThreadDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.threadId != widget.threadId ||
        oldWidget.entryTarget != widget.entryTarget) {
      _latestRequest.cancel();
      _entryDismissed = false;
      _lastOpenedReplyTargetId = null;
      _publishedNavigation.clear();
      _navigation.clear();
      _numberTarget = null;
      _targetAttempt += 1;
      _targetRevealed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _detailProvider;
    final actionsProvider = postActionControllerProvider(widget.threadId);
    final sessionScope = ref.watch(viewerScopeProvider);
    _entryTargetCoordinator.synchronize(
      threadId: widget.threadId,
      target: _entryTarget,
      sessionScope: sessionScope,
    );
    final targetPostId = _entryTarget.postId;
    final isPostTarget =
        _publishedNavigation.post == null &&
        targetPostId != null &&
        _entryTargetCoordinator.allowsTargetEffects;
    ref.listen(viewerScopeProvider, (previous, next) {
      if (previous == null || previous == next) return;
      _latestRequest.cancel();
      _entryDismissed = false;
      _lastOpenedReplyTargetId = null;
      _publishedNavigation.clear();
      _navigation.clear();
      _numberTarget = null;
      _targetAttempt += 1;
      _targetRevealed = false;
    });
    ref.listen<int>(actionsProvider.select((value) => value.pinRevision), (
      previous,
      next,
    ) {
      if (previous == null || next <= previous) return;
      unawaited(ref.read(provider.notifier).retryFloors());
    });
    final state = ref.watch(provider);
    _visit.synchronize(
      viewer: sessionScope,
      threadId: widget.threadId,
      state: state,
      explicitTarget: isPostTarget || _publishedNavigation.post != null,
      active:
          _wasCurrent &&
          (!isPostTarget || _targetRevealed) &&
          !_publishedNavigation.loading &&
          !_selection.active,
    );
    ref.listen(provider.select((value) => value.detail?.rpIdentityEnabled), (
      previous,
      next,
    ) {
      if (previous != null && next != null && previous != next) {
        ref.read(visibilityCacheInvalidatorProvider)();
      }
    });
    _quickScroll.synchronize(
      hasBefore: state.hasBefore,
      hasAfter: state.hasMore,
      contentRevision: (state.floors, state.selectedSubthread?.body),
      scope: (
        widget.threadId,
        state.selectedSubthreadId,
        state.floorOrder,
        state.floorAuthorId,
        sessionScope,
      ),
      enabled:
          (!isPostTarget || _targetRevealed) &&
          state.phase == ThreadDetailPhase.ready &&
          !state.isLoadingFloors &&
          state.selectedSubthread != null &&
          MediaQuery.viewInsetsOf(context).bottom == 0,
    );
    if (widget.enableRenderDiagnostics) {
      _renderDiagnostics.schedule(
        context: context,
        state: state,
        diagnostics: ref.read(postRenderDiagnosticsProvider),
        scrollViewportKey: _renderGeometry.scrollViewportKey,
        isMounted: () => mounted,
      );
      _renderGeometry.schedule(
        context: context,
        state: state,
        scrollController: _subthreadScroll.controller,
        isMounted: () => mounted,
      );
    }
    final controller = ref.read(provider.notifier);
    controller.canApplyPage = () => _prefetch.canApply;
    controller.beforeWindowApply = _quickScroll.preserveVisiblePosition;
    _prefetch.update(
      beforeCursor: state.window?.beforeCursor,
      afterCursor: state.window?.afterCursor,
      paginationRevision: controller.paginationRevision,
      ids: state.floors.map((item) => item.id).toList(),
      ready:
          !_publishedNavigation.loading &&
          !(_publishedNavigation.ready && !_publishedNavigation.aligned) &&
          (!isPostTarget || _targetRevealed) &&
          state.phase == ThreadDetailPhase.ready &&
          !state.isLoadingFloors &&
          !state.isPrefetchingFloors &&
          !state.isRefreshing &&
          state.transientFailure == null,
      hasBefore: state.hasBefore,
      hasAfter: state.hasMore,
      load: (before) => controller.loadAdjacent(before: before),
    );
    final session = ref.watch(sessionControllerProvider);
    final viewerId = ref.read(sessionControllerProvider.notifier).currentUserId;
    final actions = ref.watch(actionsProvider);
    final selectedSubthread = state.phase == ThreadDetailPhase.ready
        ? state.selectedSubthread
        : null;
    final target = targetPostId == null
        ? null
        : _numberTarget?.requestedPostId == targetPostId
        ? AsyncValue<ThreadPostTargetModel>.data(_numberTarget!)
        : ref.watch(_postTargetProvider(targetPostId));
    final resolvedTarget = resolvedThreadPostTarget(target);
    _applyEntryTarget(
      _entryTargetCoordinator.resolve(state: state, postTarget: resolvedTarget),
      provider,
    );
    final effectiveTarget = _entryTargetCoordinator.allowsTargetEffects
        ? resolvedTarget
        : null;
    _openReplyTargetWhenReady(state, effectiveTarget);
    final targetIndex = effectiveTarget == null
        ? -1
        : state.floors.indexWhere(
            (floor) => floor.id == effectiveTarget.floor.id,
          );
    final canLocateTarget =
        isPostTarget &&
        state.phase == ThreadDetailPhase.ready &&
        !state.isRefreshing &&
        !state.isLoadingFloors &&
        effectiveTarget != null &&
        effectiveTarget.focusedReplyId == null &&
        effectiveTarget.requestedPostId == targetPostId &&
        effectiveTarget.floor.id == targetPostId &&
        !effectiveTarget.floor.isDeleted &&
        effectiveTarget.threadId == widget.threadId &&
        state.selectedSubthreadId == effectiveTarget.subthreadId;
    final targetIssue = isPostTarget
        ? _targetIssue(state, target, effectiveTarget, targetIndex)
        : null;
    final readingBody = switch (state.phase) {
      ThreadDetailPhase.loading => const ThreadDetailLoadingState(),
      ThreadDetailPhase.failed => ThreadDetailFatalState(
        failure: state.failure,
        onRetry: () => ref.read(provider.notifier).loadInitial(),
      ),
      ThreadDetailPhase.ready => WenyouRefreshIndicator(
        onRefresh: _refreshDetail,
        child: KeyedSubtree(
          key: _renderGeometry.scrollViewportKey,
          child: CustomScrollView(
            key: PageStorageKey(
              'thread-detail-${widget.threadId}-'
              '${identityHashCode(_pageInstanceToken)}',
            ),
            controller: _subthreadScroll.controller,
            scrollCacheExtent: discussionScrollCacheExtent,
            physics: ReadingQuickScrollPhysics(
              controller: _quickScroll,
              parent: const AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              ...buildThreadDetailReadingSlivers(
                context,
                state,
                provider,
                _entryTargetCoordinator.allowsTargetEffects ? target : null,
                ref: ref,
                threadId: widget.threadId,
                subthreadScroll: _subthreadScroll,
                renderGeometry: _renderGeometry,
                quickScroll: _quickScroll,
                targetKey: _targetKey,
                itemListKey: _itemListKey,
                countKey: _countKey,
                onLocate: state.maxNumber > 0 ? _openNumber : null,
                onFilterChanged: _cancelNumberNavigation,
                firstNewId: _visit.firstNewId,
                onOriginalFloor: (id) =>
                    _openFloor(id, state.selectedSubthreadId!),
                onSelectSubthread: (id) =>
                    _selectSubthreadFromUser(id, provider),
                onCompose: _compose,
                onDeleteFloor: _deleteFloor,
                onToggleFloorPin: _toggleFloorPin,
                onDiscussion: _openDiscussion,
                onRequireLogin: _requireLogin,
                actions: actions,
                authenticated: session.isAuthenticated,
                viewerId: viewerId,
              ),
            ],
          ),
        ),
      ),
    };
    final readingWithTarget =
        isPostTarget && state.phase != ThreadDetailPhase.failed
        ? DiscussionTargetCover(
            scope: (
              widget.threadId,
              targetPostId,
              sessionScope,
              _targetAttempt,
            ),
            targetId: targetPostId,
            loadingLabel: '正在定位目标楼层',
            revealedLabel: '已定位到目标楼层',
            targetKey: _targetKey,
            itemListKey: _itemListKey,
            scrollController: _subthreadScroll.controller,
            targetIndex: targetIndex,
            itemCount: state.floors.length,
            canLocate: canLocateTarget,
            isLoadingPage: state.isLoadingFloors || state.isPrefetchingFloors,
            hasMore: state.window != null,
            targetOffset: _navigation.targetOffset,
            targetOffsetResolver: () =>
                _quickScroll.offsetForBookmark(_navigation.targetBookmark),
            onLoadMore: () => unawaited(
              ref
                  .read(provider.notifier)
                  .locateFloor(effectiveTarget!.floor.id),
            ),
            onRetry: _retryEntryTarget,
            onBack: _leaveDetail,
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
            child: readingBody,
          )
        : ThreadPublishedFloorReading(
            navigation: _publishedNavigation,
            targetKey: _targetKey,
            itemListKey: _itemListKey,
            scrollController: _subthreadScroll.controller,
            targetIndex: targetIndex,
            itemCount: state.floors.length,
            onRetry: () {
              final post = _publishedNavigation.post;
              if (post != null) unawaited(_locatePublished(post));
            },
            onUserScroll: () {
              _entryTargetCoordinator.cancelForUserSelection();
              _publishedNavigation.release();
            },
            child: readingBody,
          );
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    return ReadingScaffold(
      navigation: _navigation,
      canPop: canPop,
      onFallback: () => context.go(AppRouteLocations.home),
      routeKey: _renderGeometry.routeKey,
      scaffoldKey: _renderGeometry.scaffoldKey,
      ready: selectedSubthread != null && (!isPostTarget || _targetRevealed),
      replies: false,
      maxNumber: state.maxNumber,
      updates: selectedSubthread == null || state.floorAuthorId != null
          ? null
          : ThreadNewFloors(
              key: ValueKey((sessionScope, selectedSubthread.id, controller)),
              controller: controller,
              maxNumber: state.maxNumber,
              canCheck: () =>
                  !_selection.active &&
                  !_quickScroll.isDragging &&
                  !_publishedNavigation.loading &&
                  !_latestRequest.value,
              onOpen: (id) => _openFloor(id, selectedSubthread.id),
            ),
      appBar: WenyouReadingAppBar(
        key: _renderGeometry.appBarKey,
        leading: BackButton(
          key: const Key('thread-detail-back'),
          onPressed: _leaveDetail,
        ),
        actions: isPostTarget && !_targetRevealed
            ? const []
            : [
                if (state.phase == ThreadDetailPhase.ready &&
                    state.maxNumber > 0)
                  DiscussionPositionButton(
                    reading: _quickScroll,
                    entryKey: _countKey,
                    onPressed: _openNumber,
                    replies: false,
                  ),
                if (selectedSubthread != null) const ReadingSettingsButton(),
                ...buildThreadDetailAppBarActions(
                  threadId: widget.threadId,
                  latestRequest: _latestRequest,
                  state: state,
                  onSearch: () => context.pushNamed(
                    'thread-post-search',
                    pathParameters: {'threadId': widget.threadId},
                  ),
                  onLatestTarget: _openLatestPost,
                  onSelected: (action) => _handleThreadAction(
                    action,
                    state.detail!,
                    provider,
                    selectedSubthread: state.selectedSubthread,
                  ),
                ),
              ],
      ),
      body: ReadingProgressViewport(
        controller: _quickScroll,
        onUserDrag: _manualReading,
        hasMore: (!isPostTarget || _targetRevealed) && state.hasMore,
        loading:
            (!isPostTarget || _targetRevealed) && state.isPrefetchingFloors,
        loadFailed:
            (!isPostTarget || _targetRevealed) &&
            state.transientFailure != null &&
            state.retryAction == ThreadDetailRetryAction.loadMore,
        child: DiscussionSelectionScope(
          controller: _selection,
          child: readingWithTarget,
        ),
      ),
      bottomNavigationBar: state.phase == ThreadDetailPhase.ready
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selectedSubthread != null &&
                    (!isPostTarget || _targetRevealed))
                  if (state.floorAuthorId case final authorId?)
                    DiscussionAuthorNotice(
                      authorId: authorId,
                      directory: ref.watch(
                        postFloorDiscussionAuthorsProvider(
                          selectedSubthread.id,
                        ),
                      ),
                      onClear: () {
                        _cancelNumberNavigation();
                        _quickScroll.close();
                        unawaited(controller.setFloorAuthor(null));
                      },
                    )
                  else if (_visit.offer case final point?)
                    DiscussionNotice(
                      label: '继续阅读 · #${point.number} 楼',
                      closeLabel: '关闭继续阅读',
                      onClose: _manualReading,
                      onPressed: () => _openFloor(
                        point.postId,
                        selectedSubthread.id,
                        resume: point,
                      ),
                    ),
                KeyedSubtree(
                  key: _renderGeometry.bottomBarKey,
                  child: ExcludeSemantics(
                    excluding: isPostTarget && !_targetRevealed,
                    child: IgnorePointer(
                      ignoring: isPostTarget && !_targetRevealed,
                      child: ThreadDetailBottomBar(
                        detail: state.detail!,
                        authenticated: session.isAuthenticated,
                        canCompose: selectedSubthread != null,
                        onRequireAuthentication: _requireLogin,
                        onCountsChanged: () {
                          if (!mounted) return;
                          unawaited(
                            ref.read(provider.notifier).refreshActionCounts(),
                          );
                        },
                        onTip: () => _handleThreadAction(
                          ThreadDetailAppBarAction.tip,
                          state.detail!,
                          provider,
                          selectedSubthread: selectedSubthread,
                        ),
                        onCompose: selectedSubthread == null
                            ? () {}
                            : () => _compose(
                                threadDetailFloorTarget(
                                  state.detail!,
                                  selectedSubthread,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : null,
    );
  }

  AutoDisposeStateNotifierProvider<ThreadDetailController, ThreadDetailState>
  get _detailProvider => threadDetailControllerProvider((
    threadId: widget.threadId,
    pageInstanceToken: _pageInstanceToken,
    initialPostId: widget.entryTarget.postId,
    initialSubthreadId: widget.entryTarget.subthreadId,
  ));

  AutoDisposeFutureProvider<ThreadPostTargetModel> _postTargetProvider(
    String postId,
  ) => threadPostTargetProvider((
    pageInstanceToken: _pageInstanceToken,
    postId: postId,
  ));

  String get _location => AppRouteLocations.thread(
    widget.threadId,
    postId: widget.entryTarget.postId,
    subthreadId: widget.entryTarget.subthreadId,
  );

  Widget? _targetIssue(
    ThreadDetailState state,
    AsyncValue<ThreadPostTargetModel>? targetState,
    ThreadPostTargetModel? target,
    int targetIndex,
  ) {
    if (state.phase != ThreadDetailPhase.ready ||
        targetState == null ||
        targetState.isLoading) {
      return null;
    }
    if (targetState.hasError ||
        (target != null &&
            (target.threadId != widget.threadId ||
                state.detail?.subthreadById(target.subthreadId) == null))) {
      return ThreadTargetPostStatus(
        targetState: targetState,
        expectedThreadId: widget.threadId,
        availableSubthreadIds: {
          for (final item in state.detail!.subthreads) item.id,
        },
        onRetry: _retryEntryTarget,
      );
    }
    if (target == null) return null;
    if (target.floor.isDeleted ||
        (targetIndex >= 0 && state.floors[targetIndex].isDeleted)) {
      return const WenyouStatusBanner(
        tone: WenyouStatusTone.neutral,
        message: '目标内容已不可见',
      );
    }
    if (target.requestedPostId != _entryTarget.postId ||
        (target.focusedReplyId ?? target.floor.id) != target.requestedPostId) {
      return WenyouStatusBanner(
        tone: WenyouStatusTone.error,
        message: '目标内容定位失败，请重试。',
        action: TextButton(
          onPressed: _retryEntryTarget,
          child: const Text('重新确认'),
        ),
      );
    }
    final failure = state.transientFailure;
    if (!_targetRevealed && failure != null) {
      return WenyouStatusBanner(
        tone: WenyouStatusTone.error,
        message: failure.userMessage,
        detail: wenyouFailureDetail(failure),
        action: TextButton(
          onPressed: _retryEntryTarget,
          child: const Text('重试定位'),
        ),
      );
    }
    return null;
  }

  void _retryEntryTarget() {
    _targetAttempt += 1;
    _targetRevealed = false;
    _entryTargetCoordinator.rearmForRetry();
    final postId = _entryTarget.postId;
    if (postId != null && _navigation.targetId == null) {
      ref.invalidate(_postTargetProvider(postId));
    }
    if (ref.read(_detailProvider).phase == ThreadDetailPhase.ready) {
      final controller = ref.read(_detailProvider.notifier);
      final localTarget = _navigation.targetId;
      unawaited(
        localTarget == null
            ? controller.loadInitial()
            : controller.locateFloor(localTarget),
      );
    }
    setState(() {});
  }

  Future<void> _refreshDetail() async {
    if (_publishedNavigation.post != null) _cancelNumberNavigation();
    final selected = ref.read(_detailProvider).selectedSubthreadId;
    if (selected != null) {
      ref.invalidate(postFloorDiscussionAuthorsProvider(selected));
    }
    final routeTarget = _entryTarget.postId;
    if (routeTarget != null && _navigation.targetId == null) {
      ref.invalidate(_postTargetProvider(routeTarget));
    }
    await ref.read(_detailProvider.notifier).refresh();
  }

  void _leaveDetail() {
    final navigator = Navigator.maybeOf(context);
    if (navigator?.canPop() ?? false) {
      navigator!.pop();
    } else {
      context.go(AppRouteLocations.home);
    }
  }

  Future<void> _openManagement() async {
    final changed = await context.push<bool>(
      '/threads/${widget.threadId}/manage',
    );
    if (changed == true && mounted) {
      await ref.read(_detailProvider.notifier).refresh();
    }
  }

  Future<void> _handleThreadAction(
    ThreadDetailAppBarAction action,
    ThreadDetailModel detail,
    AutoDisposeStateNotifierProvider<ThreadDetailController, ThreadDetailState>
    provider, {
    required ThreadSubthreadModel? selectedSubthread,
  }) async {
    switch (action) {
      case ThreadDetailAppBarAction.editBody:
        if (selectedSubthread != null) {
          await _compose(threadDetailBodyTarget(detail, selectedSubthread));
        }
      case ThreadDetailAppBarAction.manage:
        await _openManagement();
      case ThreadDetailAppBarAction.tip:
        await showWenyouTipFlow(
          context: context,
          ref: ref,
          target: TipTarget.thread(
            id: detail.id,
            recipientUserId: detail.owner.id,
          ),
          recipientName: detail.owner.username,
          returnTo: _location,
          onSuccess: (_) => ref.read(provider.notifier).refresh(),
        );
      case ThreadDetailAppBarAction.report:
        await showWenyouReportFlow(
          context: context,
          ref: ref,
          target: ReportTarget.thread(detail.id),
          targetLabel: '这个主题',
          returnTo: _location,
        );
      case ThreadDetailAppBarAction.exitPlayer:
        await showThreadPlayerExitSheet(
          context: context,
          threadId: detail.id,
          onExited: () => _handlePlayerExited(detail),
        );
    }
  }

  Future<void> _handlePlayerExited(ThreadDetailModel detail) async {
    ref.invalidate(threadSubscriptionControllerProvider(detail.id));
    await ref.read(_detailProvider.notifier).refresh();
  }

  void _applyEntryTarget(
    ThreadDetailEntrySelection? selection,
    AutoDisposeStateNotifierProvider<ThreadDetailController, ThreadDetailState>
    provider,
  ) {
    if (selection == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_entryTargetCoordinator.isCurrent(selection.generation)) {
        return;
      }
      ref.read(provider.notifier).selectSubthread(selection.subthreadId);
    });
  }

  Future<void> _selectSubthreadFromUser(
    String subthreadId,
    AutoDisposeStateNotifierProvider<ThreadDetailController, ThreadDetailState>
    provider,
  ) {
    _quickScroll.close();
    _cancelNumberNavigation();
    return ref.read(provider.notifier).selectSubthread(subthreadId);
  }

  void _openReplyTargetWhenReady(
    ThreadDetailState state,
    ThreadPostTargetModel? target,
  ) {
    final focusedReplyId = target?.focusedReplyId;
    if (target == null ||
        focusedReplyId == null ||
        target.requestedPostId != _entryTarget.postId ||
        focusedReplyId != target.requestedPostId ||
        target.floor.isDeleted ||
        target.threadId != widget.threadId ||
        state.phase != ThreadDetailPhase.ready ||
        state.detail?.subthreadById(target.subthreadId) == null ||
        state.selectedSubthreadId != target.subthreadId ||
        ModalRoute.isCurrentOf(context) == false ||
        _lastOpenedReplyTargetId == target.requestedPostId) {
      return;
    }
    final attempt = _targetAttempt;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _lastOpenedReplyTargetId == focusedReplyId ||
          attempt != _targetAttempt ||
          _entryTarget.postId != focusedReplyId ||
          !_entryTargetCoordinator.allowsTargetEffects ||
          ModalRoute.of(context)?.isCurrent == false ||
          ref.read(_detailProvider).selectedSubthreadId != target.subthreadId) {
        return;
      }
      _lastOpenedReplyTargetId = focusedReplyId;
      // 旧链接没有父楼坐标，归属核验完后移除仅用于查找的空主题页。
      context.replace(
        AppRouteLocations.postReplies(
          widget.threadId,
          target.floor.id,
          postId: focusedReplyId,
        ),
        extra: WenyouCardOrigin.forReplacement(context),
      );
    });
  }

  Future<void> _compose(PostComposerTarget target) async {
    _quickScroll.close();
    final openedSessionScope = ref.read(sessionScopeProvider);
    final result = await showPostComposerSheet(
      replyDestination: threadReplyDestination(
        target,
        ref.read(_detailProvider).floors,
      ),
      supportsRpIdentity:
          ref.read(_detailProvider).detail?.supportsRpIdentity ?? false,
      context: context,
      target: target,
    );
    _prefetch.resume();
    if (result == null ||
        !mounted ||
        ref.read(sessionScopeProvider) != openedSessionScope) {
      return;
    }
    if (target.kind == PostComposerKind.createFloor) {
      ref.invalidate(postFloorDiscussionAuthorsProvider(target.subthreadId));
    }
    final controller = ref.read(_detailProvider.notifier);
    if (target.kind == PostComposerKind.editPost &&
        controller.applySavedFloor(result)) {
      // 同楼层保存保位，不重走入口定位，也不让 GET 目标拖住阅读更新。
      if (_numberTarget?.floor.id == result.id) {
        _numberTarget = ThreadPostTargetModel(
          requestedPostId: result.id,
          threadId: result.threadId,
          subthreadId: result.subthreadId,
          floor: savedPostAsFloor(result),
        );
      }
      unawaited(controller.refreshMetadata());
      return;
    }
    if (target.kind == PostComposerKind.createFloor ||
        target.kind == PostComposerKind.editPost) {
      await _locatePublished(result);
      return;
    }
    if (target.kind == PostComposerKind.createReply) {
      unawaited(controller.refreshMetadata(background: true));
      if (ModalRoute.of(context)?.isCurrent == false) return;
      final parent = result.parentPostId;
      final verifiedParent =
          result.threadId == widget.threadId &&
          result.subthreadId == target.subthreadId &&
          parent == target.parentPostId;
      unawaited(
        context.push<void>(
          AppRouteLocations.postTarget(
            widget.threadId,
            result.id,
            parentPostId: verifiedParent ? parent : null,
          ),
        ),
      );
      return;
    }
    await controller.refreshMetadata();
  }

  void _publishedChanged() {
    if (!mounted) return;
    setState(() {});
    if (_publishedNavigation.aligned &&
        _publishedMetadataRevision != _publishedNavigation.revision) {
      _publishedMetadataRevision = _publishedNavigation.revision;
      unawaited(
        ref.read(_detailProvider.notifier).refreshMetadata(background: true),
      );
    }
  }

  Future<void> _locatePublished(PostItem post) async {
    final scope = ref.read(sessionScopeProvider);
    final controller = ref.read(_detailProvider.notifier);
    _latestRequest.cancel();
    _entryDismissed = true;
    _navigation.clear();
    _numberTarget = null;
    _entryTargetCoordinator.cancelForUserSelection();
    await _publishedNavigation.locate(
      saved: post,
      controller: controller,
      order: ref.read(_detailProvider).floorOrder,
      authorId: ref.read(_detailProvider).floorAuthorId,
      readTarget: (active) => _navigation.goToPost(
        post.id,
        scope: (
          subthreadId: post.subthreadId,
          order: ref.read(_detailProvider).floorOrder,
          authorId: ref.read(_detailProvider).floorAuthorId,
        ),
        active: active,
        rememberPrevious: false,
      ),
      active: () =>
          mounted &&
          ref.read(sessionScopeProvider) == scope &&
          ModalRoute.of(context)?.isCurrent == true,
    );
    if (!mounted ||
        !_publishedNavigation.ready ||
        _publishedNavigation.post?.id != post.id) {
      return;
    }
    setState(() {
      _targetRevealed = true;
    });
  }

  void _requireLogin() {
    context.pushNamed('login', queryParameters: {'returnTo': _location});
  }

  void _openDiscussion(
    ThreadFloorModel floor, {
    String? focusedReplyId,
    WenyouCardOrigin? origin,
  }) {
    context.pushNamed(
      'post-replies',
      pathParameters: {'threadId': widget.threadId, 'postId': floor.id},
      queryParameters: {'post': ?focusedReplyId},
      extra: origin,
    );
  }

  Future<void> _openLatestPost(ThreadLatestPostModel target) async {
    final parentPostId = target.parentPostId;
    if (parentPostId != null) {
      unawaited(
        context.pushNamed<void>(
          'post-replies',
          pathParameters: {'threadId': widget.threadId, 'postId': parentPostId},
          queryParameters: {'post': target.id},
        ),
      );
      return;
    }
    await _openFloor(target.id, target.subthreadId, latest: true);
  }

  Future<void> _openFloor(
    String id,
    String subthreadId, {
    ThreadReadingPoint? resume,
    bool latest = false,
  }) async {
    if (!latest) _latestRequest.cancel();
    final session = ref.read(viewerScopeProvider);
    final state = ref.read(_detailProvider);
    if (state.selectedSubthreadId == null) return;
    if (_publishedNavigation.loading) _publishedNavigation.release();
    final route = ModalRoute.of(context);
    bool active() =>
        mounted &&
        route?.isCurrent != false &&
        ref.read(viewerScopeProvider) == session;
    try {
      final result = await _navigation.goToPost(
        id,
        entryOffset: resume?.offset,
        scope: (
          subthreadId: subthreadId,
          order: state.floorOrder,
          authorId: state.floorAuthorId,
        ),
        active: active,
      );
      if (!mounted || !active() || result == null) return;
      showDiscussionNavigationResult(
        context: context,
        navigation: _navigation,
        replies: false,
        cleared: result.clearedAuthor,
      );
    } on Object catch (error) {
      if (!mounted || !active()) return;
      final failure = mapApplicationFailure(error, '定位失败，请重试。');
      if (resume != null &&
          const {403, 404, 410}.contains(failure.httpStatus)) {
        _visit.removed(id);
      }
      final message = wenyouFailureMessage(
        failure,
        objectName: '楼层',
        operationName: '定位',
      );
      if (message == null) return;
      showWenyouSnackBar(context, message, tone: WenyouSnackBarTone.error);
    }
  }

  Future<void> _deleteFloor(ThreadFloorModel floor) async {
    final viewer = ref.read(viewerScopeProvider);
    final state = ref.read(_detailProvider);
    final detail = state.detail;
    final subthread = state.selectedSubthread;
    if (detail == null || subthread == null) return;
    bool current() =>
        mounted &&
        ref.read(viewerScopeProvider) == viewer &&
        ref.read(_detailProvider).selectedSubthreadId == subthread.id;
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '删除这个楼层？',
      confirmLabel: '删除',
    );
    if (confirmed != true || !mounted || !current()) return;
    final removed = await ref
        .read(postActionControllerProvider(widget.threadId).notifier)
        .remove(threadFloorAsPost(detail, subthread, floor));
    if (!removed || !mounted || !current()) return;
    _visit.removed(floor.id);
    showWenyouSnackBar(context, '楼层已删除。', tone: WenyouSnackBarTone.success);
    final targetId = _entryTarget.postId;
    if (targetId == floor.id) {
      setState(_cancelNumberNavigation);
      context.replace(
        AppRouteLocations.thread(widget.threadId, subthreadId: subthread.id),
        extra: WenyouCardOrigin.forReplacement(context),
      );
    }
    _quickScroll.preserveVisiblePosition();
    ref.invalidate(_postTargetProvider(floor.id));
    ref.invalidate(postFloorDiscussionAuthorsProvider(subthread.id));
    await ref.read(_detailProvider.notifier).removeDeletedFloor(floor.id);
  }

  Future<void> _toggleFloorPin(ThreadFloorModel floor) async {
    final state = ref.read(_detailProvider);
    final detail = state.detail;
    final subthread = state.selectedSubthread;
    if (detail == null || subthread == null) return;
    final actionsProvider = postActionControllerProvider(widget.threadId);
    final updated = await ref
        .read(actionsProvider.notifier)
        .setPinned(
          threadFloorAsPost(detail, subthread, floor),
          pinned: !floor.isPinned,
        );
    if (!mounted) return;
    if (updated) {
      showWenyouSnackBar(
        context,
        floor.isPinned ? '已取消楼层置顶。' : '楼层已置顶。',
        tone: WenyouSnackBarTone.success,
      );
    } else if (ref.read(actionsProvider).failure?.httpStatus == 403) {
      await ref.read(_detailProvider.notifier).refresh();
    }
  }
}
