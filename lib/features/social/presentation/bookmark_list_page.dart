import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/bookmark_browser.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_bookmark_folder_picker.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_bookmark_manage_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_list_controller.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_list_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/domain/bookmark_list_models.dart';
import 'package:wenyousite_mobile/features/social/presentation/social_list_rows.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_widgets.dart';

class BookmarkListPage extends ConsumerWidget {
  const BookmarkListPage({
    required this.folderId,
    this.initialFolderName,
    super.key,
  });

  final String folderId;
  final String? initialFolderName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookmarkListControllerProvider(folderId));
    final title =
        state.folderById(folderId)?.name ?? initialFolderName ?? '收藏夹';
    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouBrowsePageBackground(context),
        title: Text(title),
      ),
      body: BookmarkListView(folderId: folderId),
    );
  }
}

class BookmarkListView extends ConsumerWidget {
  const BookmarkListView({
    required this.folderId,
    this.additionalRefresh,
    this.onCatalogChanged,
    super.key,
  });

  final String folderId;
  final Future<void> Function()? additionalRefresh;
  final Future<void> Function()? onCatalogChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bookmarkListControllerProvider(folderId);
    final state = ref.watch(provider);
    final categoryCatalog = ref.watch(threadCategoryCatalogControllerProvider);
    final notifier = ref.read(provider.notifier);
    return switch (state.phase) {
      BookmarkListPhase.loading => const WenyouPageBody(
        maxWidth: 600,
        child: WenyouListSkeleton(label: '正在加载收藏内容', contentCards: true),
      ),
      BookmarkListPhase.failed => WenyouPageBody(
        maxWidth: 600,
        child: WenyouRetryFailure(
          panel: true,
          icon: WenyouIconIds.statusOffline,
          title: '收藏列表加载失败',
          message: state.failure?.userMessage ?? '请稍后重试。',
          failure: state.failure,
          retryKey: const Key('bookmark-list-retry'),
          onRetry: notifier.load,
          retryLabel: '重试',
        ),
      ),
      BookmarkListPhase.ready => BookmarkBrowser<BookmarkListItem>(
        key: ValueKey((folderId, ref.watch(viewerScopeProvider))),
        items: state.items,
        title: (item) => item.title,
        searchText: (item) => [
          item.title,
          item.ownerName,
          ?item.preview,
          for (final tag in item.tags) tag.name,
        ].join(' '),
        hasMore: state.hasMore,
        loadMore: notifier.loadMore,
        busy: state.isBusy,
        failed: state.loadMoreFailure != null || state.failure != null,
        builder: (visible, view) => _ReadyBookmarkList(
          view: view,
          visible: visible,
          state: state,
          categoryCatalog: categoryCatalog,
          onRefresh: () => Future.wait([
            notifier.refresh(),
            ref
                .read(threadCategoryCatalogControllerProvider.notifier)
                .refresh(),
            if (additionalRefresh case final refresh?) refresh(),
          ]),
          onRetryFolders: () async {
            await Future.wait([
              notifier.reloadFolders(),
              ref
                  .read(threadCategoryCatalogControllerProvider.notifier)
                  .refresh(),
            ]);
          },
          onRetryList: () async {
            await Future.wait([
              notifier.retrySelectedFolder(),
              ref
                  .read(threadCategoryCatalogControllerProvider.notifier)
                  .refresh(),
            ]);
          },
          onMove: (item) async {
            final folder = await showBookmarkFolderPicker(
              closeBeforeWrite: true,
              context: context,
              catalog: ref.read(bookmarkListRepositoryProvider),
              mode: BookmarkFolderPickerMode.move,
              currentFolderId: item.folderId,
              onConfirm: (targetFolderId) async {
                final succeeded = await notifier.moveBookmark(
                  item.bookmarkId,
                  targetFolderId,
                );
                if (succeeded) return;
                throw ref.read(provider).actionFailure ??
                    const ApiFailure(userMessage: '移动收藏失败，请稍后重试。');
              },
            );
            if (!context.mounted || folder == null) return;
            if (onCatalogChanged case final refresh?) unawaited(refresh());
            showWenyouSnackBar(
              context,
              '已移动到“${folder.name}”。',
              tone: WenyouSnackBarTone.success,
            );
          },
          onLoadMore: notifier.loadMore,
          onRemove: (bookmarkId) async {
            final succeeded = await notifier.removeBookmark(bookmarkId);
            if (!context.mounted || !succeeded) return;
            if (onCatalogChanged case final refresh?) unawaited(refresh());
            showWenyouSnackBar(
              context,
              '已取消收藏。',
              tone: WenyouSnackBarTone.success,
            );
          },
          onDismissFailure: notifier.clearActionFailure,
        ),
      ),
    };
  }
}

class _ReadyBookmarkList extends StatelessWidget {
  const _ReadyBookmarkList({
    required this.state,
    required this.visible,
    required this.view,
    required this.categoryCatalog,
    required this.onRefresh,
    required this.onRetryFolders,
    required this.onRetryList,
    required this.onMove,
    required this.onLoadMore,
    required this.onRemove,
    required this.onDismissFailure,
  });

  final List<BookmarkListItem> visible;
  final BookmarkView view;
  final BookmarkListState state;
  final ThreadCategoryCatalogState categoryCatalog;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onRetryFolders;
  final Future<void> Function() onRetryList;
  final Future<void> Function(BookmarkListItem item) onMove;
  final Future<void> Function() onLoadMore;
  final Future<void> Function(String bookmarkId) onRemove;
  final VoidCallback onDismissFailure;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = wenyouHorizontalPagePadding(
      context,
      availableWidth: width,
    );
    return WenyouRefreshIndicator(
      onRefresh: state.isBusy ? () async {} : onRefresh,
      child: buildSocialList(
        padding: EdgeInsets.fromLTRB(
          horizontal,
          tokens.space8,
          horizontal,
          tokens.space32,
        ),
        items: visible,
        gap: tokens.cardGap,
        leading: [
          if (state.folderFailure != null) ...[
            SizedBox(height: tokens.space12),
            _CenteredContent(
              child: WenyouRetryFailure(
                inline: true,
                message: state.folderFailure!.userMessage,
                failure: state.folderFailure,
                retryKey: const Key('bookmark-folders-retry'),
                onRetry: state.isBusy ? null : onRetryFolders,
                retryLabel: '重试分类',
              ),
            ),
          ],
          if (state.actionFailure != null) ...[
            SizedBox(height: tokens.space12),
            _CenteredContent(
              child: WenyouStatusBanner(
                tone: WenyouStatusTone.error,
                message: state.actionFailure!.userMessage,
                detail: wenyouFailureDetail(
                  state.actionFailure,
                  treatAsWrite: true,
                ),
                action: TextButton(
                  key: const Key('bookmark-list-error-dismiss'),
                  onPressed: onDismissFailure,
                  child: const Text('知道了'),
                ),
              ),
            ),
          ],
          if (state.isRefreshingList && state.items.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: tokens.space24 + tokens.space24,
              ),
              child: const Center(child: WenyouCircularProgressIndicator()),
            )
          else if (state.failure != null && state.items.isEmpty)
            _CenteredContent(
              child: WenyouRetryFailure(
                panel: true,
                icon: WenyouIconIds.statusOffline,
                title: '这个收藏夹加载失败',
                message: state.failure!.userMessage,
                failure: state.failure,
                retryKey: const Key('bookmark-selected-folder-retry'),
                onRetry: state.isBusy ? null : onRetryList,
                retryLabel: '重试',
              ),
            )
          else ...[
            if (state.failure != null) ...[
              _CenteredContent(
                child: WenyouRetryFailure(
                  inline: true,
                  message: state.failure!.userMessage,
                  failure: state.failure,
                  onRetry: state.isBusy ? null : onRetryList,
                  retryLabel: '重试',
                ),
              ),
              SizedBox(height: tokens.space12),
            ],
            if (state.items.isEmpty && !view.searching)
              _CenteredContent(
                child: WenyouPanel(
                  child: WenyouEmptyState(
                    icon: WenyouIconIds.actionBookmark,
                    title: '这个收藏夹还是空的',
                    message: '收藏主题时可以直接选择这个收藏夹。',
                  ),
                ),
              ),
          ],
        ],
        buildRow: (item) {
          final pending = state.pendingBookmarkId == item.bookmarkId;
          return _CenteredContent(
            child: _BookmarkThreadListItem(
              item: item,
              category: categoryCatalog.resolve(item.categorySlug),
              readFolderName: () => state.folderById(item.folderId)?.name,
              canMove: state.folders.isNotEmpty,
              pendingAction: pending ? state.pendingAction : null,
              disableActions: state.isBusy && !pending,
              onMove: () => onMove(item),
              onRemove: () => onRemove(item.bookmarkId),
            ),
          );
        },
        footer: _CenteredContent(
          child: WenyouPaginationFooter(
            hasMore: !view.managedPaging && state.hasMore,
            isLoading: !view.managedPaging && state.isLoadingMore,
            failure: state.loadMoreFailure,
            onLoadMore: state.isBusy ? null : onLoadMore,
            showEndLabel: false,
            loadMoreKey: const Key('bookmark-list-load-more'),
            retryKey: const Key('bookmark-list-load-more-retry'),
          ),
        ),
      ),
    );
  }
}

class _BookmarkThreadListItem extends StatelessWidget {
  const _BookmarkThreadListItem({
    required this.item,
    required this.category,
    required this.readFolderName,
    required this.canMove,
    required this.pendingAction,
    required this.disableActions,
    required this.onMove,
    required this.onRemove,
  });

  final BookmarkListItem item;
  final ThreadCategoryPresentation? category;
  final String? Function() readFolderName;
  final bool canMove;
  final BookmarkPendingAction? pendingAction;
  final bool disableActions;
  final VoidCallback onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isMoving = pendingAction == BookmarkPendingAction.move;
    final isRemoving = pendingAction == BookmarkPendingAction.remove;
    final onManage = disableActions || isMoving || isRemoving
        ? null
        : () => _manage(context);
    return BookmarkManageGestures(
      onManage: onManage,
      child: ThreadFeedCard(
        key: ValueKey('bookmark-thread-${item.threadId}'),
        thread: _threadModel(item),
        category: category,
        onTap: () => context.pushNamed(
          'thread-detail',
          pathParameters: {'threadId': item.threadId},
          extra: WenyouCardOrigin.capture(context),
        ),
        onTagTap: (tag) =>
            context.pushNamed('tag-threads', pathParameters: {'tagId': tag.id}),
        trailing: WenyouAsyncIconButton(
          key: ValueKey('bookmark-manage-${item.bookmarkId}'),
          label: '管理收藏',
          semanticLabel: '管理收藏：${item.title}',
          loadingLabel: isMoving
              ? '正在移动收藏：${item.title}'
              : '正在取消收藏：${item.title}',
          isLoading: isMoving || isRemoving,
          onPressed: onManage,
          icon: WenyouIconIds.actionMore,
        ),
      ),
    );
  }

  Future<void> _manage(BuildContext context) async {
    final action = await showWenyouBookmarkManageSheet(
      context: context,
      folderName: readFolderName(),
      canMove: canMove,
      moveUnavailableReason: '收藏夹加载失败，请刷新后重试',
      moveKey: ValueKey('bookmark-move-${item.bookmarkId}'),
      removeKey: ValueKey('bookmark-remove-${item.bookmarkId}'),
    );
    if (!context.mounted) return;
    switch (action) {
      case BookmarkManageAction.move:
        onMove();
      case BookmarkManageAction.remove:
        onRemove();
      case null:
        break;
    }
  }
}

ThreadFeedCardModel _threadModel(BookmarkListItem item) {
  return ThreadFeedCardModel(
    id: item.threadId,
    title: item.title,
    categorySlug: item.categorySlug,
    status: switch (item.status) {
      BookmarkedThreadStatus.recruiting => ThreadFeedStatus.recruiting,
      BookmarkedThreadStatus.closed => ThreadFeedStatus.closed,
      BookmarkedThreadStatus.finished => ThreadFeedStatus.finished,
      BookmarkedThreadStatus.unknown => ThreadFeedStatus.unknown,
    },
    isPinned: item.isPinned,
    isPrivate: item.isPrivate,
    isPublished: item.isPublished,
    ownerId: item.ownerId,
    ownerName: item.ownerName,
    ownerAvatarUrl: item.ownerAvatarUrl,
    ownerLevel: item.ownerLevel,
    createdAt: item.createdAt,
    lastActivityAt: item.lastActivityAt,
    preview: item.preview,
    tags: item.tags,
    coverImageUrls: item.coverImageUrls,
    coverMedia: item.coverMedia,
    memberCount: item.memberCount,
    playerCount: item.playerCount,
    postCount: item.postCount,
    tipTotal: item.tipTotal,
  );
}

class _CenteredContent extends StatelessWidget {
  const _CenteredContent({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return WenyouConstrainedWidth(child: child);
  }
}
