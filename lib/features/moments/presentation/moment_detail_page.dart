import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent, ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/bookmark_folder_catalog.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_target_cover.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_bookmark_folder_picker.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_composer_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_reply_card.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_internal_reference_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_overflow_content.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_transient_target_frame.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/media/domain/reading_image_gallery.dart';
import 'package:wenyousite_mobile/features/moments/application/moment_controllers.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_comment_composer.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_comment_navigation.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_comment_pagination.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_detail_comment_body.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_detail_interaction_bar.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_widgets.dart';
import 'package:wenyousite_mobile/features/reports/domain/report_models.dart';
import 'package:wenyousite_mobile/features/reports/presentation/report_widgets.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';
import 'package:wenyousite_mobile/features/wallet/presentation/wallet_widgets.dart';

class MomentDetailPage extends ConsumerStatefulWidget {
  const MomentDetailPage({
    required this.momentId,
    this.targetCommentId,
    super.key,
  });

  final String momentId;
  final String? targetCommentId;

  @override
  ConsumerState<MomentDetailPage> createState() => _MomentDetailPageState();
}

class _MomentDetailPageState extends ConsumerState<MomentDetailPage> {
  static const _contentCacheExtent = 4000.0;

  final _scrollController = ScrollController();
  final _targetKey = GlobalKey();
  final _itemListKey = GlobalKey();
  var _targetAttempt = 0;
  var _targetRevealed = false;
  var _userNavigated = false;
  final _composeObstructionKey = GlobalKey();
  late final _quickScroll = ReadingQuickScrollController(
    scrollController: _scrollController,
    onUserNavigation: _onUserNavigation,
  );
  var _commentComposerOpen = false;
  MomentCommentDraft? _commentDraft;
  MomentComment? _commentDraftReplyTo;

  MomentCommentContextScope? get _targetScope {
    final commentId = widget.targetCommentId?.trim();
    if (commentId == null || commentId.isEmpty) return null;
    return (momentId: widget.momentId, commentId: commentId);
  }

  String get _location => AppRouteLocations.moment(
    widget.momentId,
    commentId: _targetScope?.commentId,
  );

  @override
  void didUpdateWidget(covariant MomentDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.momentId != widget.momentId ||
        oldWidget.targetCommentId != widget.targetCommentId) {
      _resetTarget();
    }
  }

  @override
  void dispose() {
    _quickScroll.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = momentDetailControllerProvider(widget.momentId);
    final state = ref.watch(provider);
    final targetScope = _targetScope;
    final targetValue = targetScope == null
        ? null
        : ref.watch(momentCommentContextProvider(targetScope));
    final projection = projectMomentCommentNavigation(
      comments: state.comments,
      replyPages: state.replyPages,
      order: state.commentOrder,
      context:
          targetValue == null || targetValue.isLoading || targetValue.hasError
          ? null
          : targetValue.valueOrNull,
    );
    final session = ref.watch(sessionControllerProvider);
    final sessionScope = ref.watch(sessionScopeProvider);
    ref.listen(sessionScopeProvider, (_, _) => _resetTarget());
    final targetFailed =
        targetValue != null && targetValue.hasError && !targetValue.isLoading;
    final useTargetCover =
        targetScope != null &&
        state.phase != MomentLoadPhase.failed &&
        !targetFailed &&
        (!_userNavigated || _targetRevealed);
    final locating = useTargetCover && !_targetRevealed;
    final viewerId = ref.read(sessionControllerProvider.notifier).currentUserId;
    _quickScroll.synchronize(
      hasAfter: state.hasMoreComments,
      scope: (
        widget.momentId,
        widget.targetCommentId,
        state.commentOrder,
        sessionScope,
      ),
      enabled:
          state.phase == MomentLoadPhase.ready &&
          !_commentComposerOpen &&
          MediaQuery.viewInsetsOf(context).bottom == 0,
      contentRevision: (
        state.detail,
        projection.comments,
        projection.replyPages,
      ),
    );
    ref.listen(provider.select((value) => value.transientFailure), (
      previous,
      next,
    ) {
      if (next != null && next != previous) {
        showWenyouSnackBar(
          context,
          next.userMessage,
          tone: WenyouSnackBarTone.error,
          pacing: WenyouSnackBarPacing.extended,
        );
      }
    });
    final body = switch (state.phase) {
      MomentLoadPhase.loading when locating => const SizedBox.shrink(),
      MomentLoadPhase.loading => const Align(
        alignment: Alignment.topCenter,
        child: WenyouContentFrame(
          top: 16,
          child: WenyouDetailSkeleton(label: '正在加载动态详情'),
        ),
      ),
      MomentLoadPhase.failed => MomentDetailFailure(
        failure: state.failure,
        onRetry: () => ref.read(provider.notifier).load(),
      ),
      MomentLoadPhase.ready => ReadingProgressViewport(
        controller: _quickScroll,
        hasMore:
            state.hasMoreComments ||
            projection.comments.any(
              (comment) =>
                  comment.hasMoreReplies(projection.replyPages[comment.id]),
            ),
        loading: state.isLoadingMoreComments,
        bottomObstructionKey: _composeObstructionKey,
        child: MomentCommentPagination(
          momentId: widget.momentId,
          scrollController: _scrollController,
          onScroll: _handleReadingScroll,
          enabled:
              !locating &&
              (!projection.injectedRoot || _userNavigated) &&
              !_commentComposerOpen &&
              (ModalRoute.of(context)?.isCurrent ?? true) &&
              MediaQuery.viewInsetsOf(context).bottom == 0,
          child: WenyouRefreshIndicator(
            onRefresh: () => _refresh(provider),
            child: CustomScrollView(
              key: const PageStorageKey('moment-detail-scroll'),
              controller: _scrollController,
              scrollCacheExtent: const ScrollCacheExtent.pixels(
                _contentCacheExtent,
              ),
              physics: ReadingQuickScrollPhysics(
                controller: _quickScroll,
                parent: const AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: WenyouContentFrame(
                    top: context.wenyouTokens.space16,
                    child: ReadingPositionAnchor(
                      controller: _quickScroll,
                      label: '动态正文',
                      child: _MomentDetailPanel(detail: state.detail!),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: WenyouContentFrame(
                    top: context.wenyouTokens.space12,
                    child: _CommentOrderControls(
                      state: state,
                      onOrderChanged: (order) =>
                          ref.read(provider.notifier).selectCommentOrder(order),
                    ),
                  ),
                ),
                if (targetFailed)
                  SliverToBoxAdapter(
                    child: WenyouContentFrame(
                      top: context.wenyouTokens.space12,
                      child: MomentCommentTargetStatus(
                        value: targetValue,
                        onRetry: _retryTarget,
                      ),
                    ),
                  ),
                if (projection.comments.isEmpty)
                  SliverToBoxAdapter(
                    child: WenyouContentFrame(
                      top: context.wenyouTokens.space12,
                      child: const WenyouEmptyState(
                        icon: WenyouIconIds.metricComments,
                        title: '还没有评论',
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    key: _itemListKey,
                    itemCount: projection.comments.length,
                    itemBuilder: (context, index) {
                      final comment = projection.comments[index];
                      return WenyouContentFrame(
                        top: index == 0 ? context.wenyouTokens.space12 : 0,
                        child: Column(
                          children: [
                            if (index > 0)
                              Divider(height: context.wenyouTokens.space24),
                            _MomentRootCommentPanel(
                              quickScroll: _quickScroll,
                              root: comment,
                              galleryNewestFirst:
                                  state.commentOrder ==
                                  MomentCommentOrder.newest,
                              replyPage: projection.replyPages[comment.id],
                              busyCommentIds: state.busyCommentIds,
                              viewerId: viewerId,
                              returnTo: _location,
                              targetCommentId: projection.targetId,
                              targetKey: _targetKey,
                              onReply: !state.detail!.card.canInteract
                                  ? null
                                  : (target) => _authenticated(
                                      () => _openCommentComposer(target),
                                    ),
                              onDelete: (target) =>
                                  _deleteComment(context, provider, target),
                              onReport: (target) =>
                                  _reportComment(context, target),
                              onLoadReplies: () => ref
                                  .read(provider.notifier)
                                  .loadReplies(comment.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                if (state.isLoadingMoreComments ||
                    state.commentPageFailure != null)
                  SliverToBoxAdapter(
                    child: WenyouContentFrame(
                      top: context.wenyouTokens.space12,
                      child: Center(
                        child: WenyouLoadMoreControl(
                          hasMore: state.hasMoreComments,
                          isLoading: state.isLoadingMoreComments,
                          failure: state.commentPageFailure,
                          onLoadMore: () => ref
                              .read(provider.notifier)
                              .loadMoreComments(retry: true),
                          loadingLabel: '正在加载评论',
                          showEndLabel: false,
                          retryKey: const Key('moment-comments-retry'),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: SizedBox(height: context.wenyouTokens.space16),
                ),
              ],
            ),
          ),
        ),
      ),
    };
    final canPop = Navigator.maybeOf(context)?.canPop() ?? false;
    final scaffold = Scaffold(
      appBar: WenyouReadingAppBar(
        leading: BackButton(
          key: const Key('moment-detail-back'),
          onPressed: _leaveDetail,
        ),
        title: const Text('动态'),
        actions: locating ? const [] : _momentAppBarActions(state, provider),
      ),
      body: useTargetCover
          ? DiscussionTargetCover(
              scope: (targetScope, sessionScope, _targetAttempt),
              targetId: targetScope.commentId,
              loadingLabel: '正在定位评论…',
              revealedLabel: '已定位到目标评论',
              targetKey: _targetKey,
              itemListKey: _itemListKey,
              scrollController: _scrollController,
              targetIndex: projection.targetRootIndex,
              itemCount: projection.comments.length,
              canLocate:
                  state.phase == MomentLoadPhase.ready &&
                  !state.isRefreshing &&
                  projection.targetId != null,
              isLoadingPage: state.isLoadingMoreComments,
              // 评论上下文直接提供目标，定位不扫描普通评论分页。
              hasMore: false,
              onLoadMore: _retryTarget,
              onRetry: _retryTarget,
              onBack: _leaveDetail,
              onRevealed: () => setState(() => _targetRevealed = true),
              child: body,
            )
          : body,
      bottomNavigationBar:
          state.phase == MomentLoadPhase.ready && !_commentComposerOpen
          ? Visibility(
              key: _composeObstructionKey,
              visible: !locating,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: MomentDetailInteractionBar(
                card: state.detail!.card,
                authenticated: session.isAuthenticated,
                pendingAction: state.pendingMomentAction,
                onTip: state.detail!.canEdit || !state.detail!.card.canInteract
                    ? null
                    : () => unawaited(
                        showWenyouTipFlow(
                          context: context,
                          ref: ref,
                          target: TipTarget.moment(
                            id: state.detail!.card.id,
                            recipientUserId: state.detail!.card.author.id,
                          ),
                          recipientName: state.detail!.card.author.username,
                          returnTo: _location,
                          onSuccess: (_) => ref.read(provider.notifier).load(),
                        ),
                      ),
                onLike: () => _authenticated(
                  () => ref.read(provider.notifier).toggleLike(),
                ),
                onBookmark: () => _authenticated(() {
                  unawaited(
                    _toggleBookmark(
                      ref.read(provider.notifier),
                      wasBookmarked: state.detail!.card.viewerBookmarked,
                      canInteract: state.detail!.card.canInteract,
                    ),
                  );
                }),
                onComment: () => _authenticated(() => _openCommentComposer()),
              ),
            )
          : null,
    );
    return PopScope<Object?>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted) context.go(AppRouteLocations.moments);
      },
      child: scaffold,
    );
  }

  void _handleReadingScroll(ScrollNotification notification) {
    // 远端主评论可能被插到列表末尾。定位或回看上文时续页会把目标
    // 挤出视口，等用户主动向列表末尾阅读或快翻后再恢复预取。
    if (notification is UserScrollNotification &&
        notification.depth == 0 &&
        notification.metrics.axis == Axis.vertical &&
        notification.direction == ScrollDirection.reverse) {
      _onUserNavigation();
    }
  }

  void _onUserNavigation() {
    if (_userNavigated || _targetScope == null) return;
    setState(() => _userNavigated = true);
  }

  void _resetTarget() {
    _targetAttempt++;
    _targetRevealed = false;
    _userNavigated = false;
  }

  void _retryTarget() {
    setState(_resetTarget);
    _invalidateTargetContext();
  }

  Future<void> _refresh(
    AutoDisposeStateNotifierProvider<MomentDetailController, MomentDetailState>
    provider,
  ) async {
    _quickScroll.close();
    _resetTarget();
    _invalidateTargetContext();
    await ref.read(provider.notifier).load();
  }

  void _invalidateTargetContext() {
    final scope = _targetScope;
    if (scope != null) ref.invalidate(momentCommentContextProvider(scope));
  }

  void _leaveDetail() {
    final navigator = Navigator.maybeOf(context);
    if (navigator?.canPop() ?? false) {
      navigator!.pop();
    } else {
      context.go(AppRouteLocations.moments);
    }
  }

  List<Widget> _momentAppBarActions(
    MomentDetailState state,
    AutoDisposeStateNotifierProvider<MomentDetailController, MomentDetailState>
    provider,
  ) {
    return [
      if (state.detail case final detail? when !detail.canEdit)
        WenyouReportButton(
          key: const Key('moment-detail-report'),
          target: ReportTarget.moment(detail.card.id),
          targetLabel: '这条动态',
          returnTo: _location,
          iconOnly: true,
        ),
      if (state.detail?.canEdit ?? false)
        IconButton(
          key: const Key('moment-detail-edit'),
          onPressed: () async {
            _quickScroll.close();
            final result = await context.pushNamed<MomentDetail>(
              'moment-edit',
              pathParameters: {'momentId': widget.momentId},
            );
            if (result != null && mounted) {
              await ref.read(provider.notifier).load();
            }
          },
          tooltip: '编辑动态',
          icon: const WenyouIcon(WenyouIconIds.actionEdit),
        ),
    ];
  }

  void _authenticated(VoidCallback action) {
    if (ref.read(sessionControllerProvider).isAuthenticated) {
      action();
    } else {
      _openLogin();
    }
  }

  Future<void> _toggleBookmark(
    MomentDetailController controller, {
    required bool wasBookmarked,
    required bool canInteract,
  }) async {
    if (wasBookmarked) {
      await controller.toggleBookmark();
      return;
    }
    if (!canInteract) return;
    final folder = await showBookmarkFolderPicker(
      closeBeforeWrite: true,
      context: context,
      catalog: ref.read(
        bookmarkFolderCatalogProvider(BookmarkFolderContentKind.moment),
      ),
      onConfirm: (folderId) async {
        final succeeded = await controller.toggleBookmark(folderId: folderId);
        if (succeeded) return;
        throw controller.momentActionFailure ??
            const ApiFailure(userMessage: '收藏失败，请稍后重试。');
      },
    );
    if (!mounted || folder == null) return;
    showWenyouSnackBar(
      context,
      '已收藏到“${folder.name}”。',
      tone: WenyouSnackBarTone.success,
    );
  }

  void _openLogin() {
    context.push(AppRouteLocations.login(returnTo: _location));
  }

  Future<void> _openCommentComposer([MomentComment? replyTo]) async {
    if (!ref.read(sessionControllerProvider).isAuthenticated) {
      _openLogin();
      return;
    }
    final provider = momentDetailControllerProvider(widget.momentId);
    if (ref.read(provider).detail?.card.canInteract != true) return;
    var currentReplyTo = replyTo ?? _commentDraftReplyTo;
    _quickScroll.close();
    setState(() => _commentComposerOpen = true);
    try {
      await showWenyouComposerSheet<void>(
        context: context,
        builder: (sheetContext) => StatefulBuilder(
          builder: (context, setSheetState) => Consumer(
            builder: (context, sheetRef, _) {
              final state = sheetRef.watch(provider);
              return Align(
                alignment: Alignment.bottomCenter,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: SizedBox(
                    width: double.infinity,
                    child: MomentCommentComposer(
                      momentId: widget.momentId,
                      replyTo: currentReplyTo,
                      initialDraft: _commentDraft ?? const MomentCommentDraft(),
                      onDraftChanged: (draft) {
                        _commentDraft = draft.isEmpty ? null : draft;
                      },
                      isSending: state.isSendingComment,
                      onCancelReply: () =>
                          setSheetState(() => currentReplyTo = null),
                      onClose: () => Navigator.of(sheetContext).pop(),
                      onSend: (input) async {
                        final created = await sheetRef
                            .read(provider.notifier)
                            .sendComment(input);
                        if (created != null) {
                          _commentDraft = null;
                          _commentDraftReplyTo = null;
                          _invalidateTargetContext();
                        }
                        return created != null;
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    } finally {
      if (mounted) {
        _commentDraftReplyTo = _commentDraft == null ? null : currentReplyTo;
        setState(() => _commentComposerOpen = false);
      }
    }
  }

  Future<void> _deleteComment(
    BuildContext context,
    AutoDisposeStateNotifierProvider<MomentDetailController, MomentDetailState>
    provider,
    MomentComment comment,
  ) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '删除评论？',
      confirmLabel: '删除',
      confirmKey: const Key('moment-comment-delete-confirm'),
    );
    if (confirmed == true && mounted) {
      final removed = await ref
          .read(provider.notifier)
          .removeComment(comment.id);
      if (!removed || !mounted || !context.mounted) return;
      if (_targetScope?.commentId == comment.id) {
        context.replace(
          AppRouteLocations.moment(widget.momentId),
          extra: WenyouCardOrigin.forReplacement(context),
        );
      }
      _invalidateTargetContext();
    }
  }

  Future<void> _reportComment(BuildContext context, MomentComment comment) {
    return showWenyouReportFlow(
      context: context,
      ref: ref,
      target: ReportTarget.momentComment(comment.id),
      targetLabel: '这条评论',
      returnTo: _location,
    );
  }
}

class _MomentDetailPanel extends StatelessWidget {
  const _MomentDetailPanel({required this.detail});

  final MomentDetail detail;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final card = detail.card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.space8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                card.title,
                style: Theme.of(context).textTheme.wenyouDetailTitle,
              ),
              SizedBox(height: tokens.space12),
              MomentAuthorLine(
                author: card.author,
                createdAt: card.createdAt,
                onTap: () => context.pushNamed(
                  'user-profile',
                  pathParameters: {'userId': card.author.id},
                ),
              ),
            ],
          ),
        ),
        if (detail.images.isNotEmpty) ...[
          SizedBox(height: tokens.space16),
          MomentGallery(
            momentId: detail.card.id,
            images: detail.images,
            version: detail.version,
            coverMedia: detail.card.coverMedia,
          ),
        ],
        if (detail.content.isNotEmpty) ...[
          SizedBox(height: tokens.space12),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.space8),
            child: WenyouInternalReferenceText(
              content: detail.content,
              selectable: true,
              style: Theme.of(
                context,
              ).textTheme.wenyouBody.copyWith(height: 1.7),
            ),
          ),
        ],
      ],
    );
  }
}

class _CommentOrderControls extends StatelessWidget {
  const _CommentOrderControls({
    required this.state,
    required this.onOrderChanged,
  });

  final MomentDetailState state;
  final ValueChanged<MomentCommentOrder> onOrderChanged;

  @override
  Widget build(BuildContext context) {
    return WenyouDiscussionListControls<MomentCommentOrder>.orderOnly(
      countLabel:
          '${state.detail?.card.commentCount ?? state.comments.length} 条评论',
      countKey: const Key('moment-comments-count'),
      orderKey: const Key('moment-comments-order'),
      order: state.commentOrder,
      orderOptions: [
        for (final order in MomentCommentOrder.values)
          WenyouDiscussionOrderOption(
            value: order,
            label: order == MomentCommentOrder.newest ? '最新在前' : '最早在前',
            summaryLabel: order == MomentCommentOrder.newest ? '倒序' : '正序',
          ),
      ],
      enabled: !state.isRefreshing && !state.isLoadingMoreComments,
      onOrderChanged: onOrderChanged,
    );
  }
}

class _MomentRootCommentPanel extends StatelessWidget {
  const _MomentRootCommentPanel({
    required this.quickScroll,
    required this.root,
    required this.galleryNewestFirst,
    required this.replyPage,
    required this.busyCommentIds,
    required this.viewerId,
    required this.returnTo,
    required this.targetCommentId,
    required this.targetKey,
    required this.onReply,
    required this.onDelete,
    required this.onReport,
    required this.onLoadReplies,
  });

  final MomentRootComment root;
  final ReadingQuickScrollController quickScroll;
  final bool galleryNewestFirst;
  final MomentReplyPageState? replyPage;
  final Set<String> busyCommentIds;
  final String? viewerId;
  final String returnTo;
  final String? targetCommentId;
  final GlobalKey targetKey;
  final ValueChanged<MomentComment>? onReply;
  final ValueChanged<MomentComment> onDelete;
  final Future<void> Function(MomentComment) onReport;
  final VoidCallback onLoadReplies;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final replies = root.visibleReplies(replyPage);
    final remaining = root.replyCount - replies.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _targetFrame(
          root,
          MomentCommentBody(
            comment: root,
            galleryOrder: galleryNewestFirst
                ? ReadingGalleryOrder.newest
                : ReadingGalleryOrder.oldest,
            busy: busyCommentIds.contains(root.id),
            onReply: onReply == null ? null : () => onReply!(root),
            onDelete: root.canDelete ? () => onDelete(root) : null,
            onReport: () => onReport(root),
            reportReturnTo: root.author.id == viewerId ? null : returnTo,
          ),
        ),
        if (replies.isNotEmpty) ...[
          SizedBox(height: tokens.space12),
          WenyouDiscussionReplyGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < replies.length; index++) ...[
                  _targetFrame(
                    replies[index],
                    MomentCommentBody(
                      comment: replies[index],
                      compact: true,
                      busy: busyCommentIds.contains(replies[index].id),
                      onReply: onReply == null
                          ? null
                          : () => onReply!(replies[index]),
                      onDelete: replies[index].canDelete
                          ? () => onDelete(replies[index])
                          : null,
                      onReport: () => onReport(replies[index]),
                      reportReturnTo: replies[index].author.id == viewerId
                          ? null
                          : returnTo,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (replyPage?.failure == null && root.hasMoreReplies(replyPage)) ...[
          SizedBox(height: tokens.space8),
          Align(
            alignment: Alignment.centerLeft,
            child: WenyouOverflowAction(
              key: Key('moment-replies-${root.id}'),
              label: remaining > 0 ? '展开楼中楼（$remaining 条）' : '展开更多回复',
              icon: WenyouIconIds.navigationNext,
              backgroundColor: tokens.panel,
              appearance: WenyouOverflowActionAppearance.quiet,
              loading: replyPage?.isLoading ?? false,
              onPressed: replyPage?.isLoading ?? false ? null : onLoadReplies,
            ),
          ),
        ],
        if (replyPage?.failure != null)
          WenyouStatusBanner(
            message: replyPage!.failure!.userMessage,
            tone: WenyouStatusTone.error,
            action: TextButton(
              onPressed: onLoadReplies,
              child: const Text('重试'),
            ),
          ),
      ],
    );
  }

  Widget _targetFrame(MomentComment comment, Widget child) {
    final anchored = ReadingPositionAnchor(
      controller: quickScroll,
      label: '${comment.author.username}的回复附近',
      child: child,
    );
    if (comment.id != targetCommentId) return anchored;
    return WenyouTransientTargetFrame(
      key: targetKey,
      targetId: comment.id,
      announcement: '已定位到目标评论',
      child: anchored,
    );
  }
}
