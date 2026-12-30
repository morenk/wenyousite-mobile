import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/application/home_reselect.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/home/application/home_feed_controller.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';
import 'package:wenyousite_mobile/features/home/presentation/home_feed_controls.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_widgets.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({this.announcement, this.onRefreshAnnouncement, super.key});

  final Widget? announcement;
  final VoidCallback? onRefreshAnnouncement;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_loadMoreNearEnd);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_loadMoreNearEnd)
      ..dispose();
    super.dispose();
  }

  int _returnEpoch = 0;

  Future<void> _backToTop() async {
    if (!_scrollController.hasClients || _scrollController.offset <= 0) return;
    final before = _scrollController.offset;
    final epoch = ++_returnEpoch;
    final position = _scrollController.position;
    final offerReturn = before > position.viewportDimension;
    final duration = wenyouMotionDuration(
      context,
      WenyouFoundationMotion.standard,
    );
    if (duration == Duration.zero || before > position.viewportDimension * 3) {
      _scrollController.jumpTo(0);
    } else {
      await _scrollController.animateTo(
        0,
        duration: duration,
        curve: Curves.easeOut,
      );
    }
    if (!mounted ||
        !offerReturn ||
        epoch != _returnEpoch ||
        !_scrollController.hasClients ||
        _scrollController.offset > 1 ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    showWenyouSnackBar(
      context,
      '已回到顶部',
      pacing: WenyouSnackBarPacing.extended,
      actionLabel: '回到刚才',
      onAction: () {
        if (!mounted ||
            epoch != _returnEpoch ||
            !_scrollController.hasClients) {
          return;
        }
        _scrollController.jumpTo(
          before.clamp(0.0, _scrollController.position.maxScrollExtent),
        );
      },
    );
  }

  void _loadMoreNearEnd() {
    if (!_scrollController.hasClients ||
        !wenyouShouldPrefetch(_scrollController.position)) {
      return;
    }
    ref.read(homeFeedControllerProvider.notifier).loadMore();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(homeReselectProvider, (_, _) => _backToTop());
    ref.listen(homeFeedControllerProvider.select((state) => state.query), (
      previous,
      next,
    ) {
      _returnEpoch++;
      // 仅更改分类、排序或状态时回顶，详情返回和普通刷新保留位置。
      if (_scrollController.hasClients && _scrollController.offset > 0) {
        _scrollController.jumpTo(0);
      }
    });
    final state = ref.watch(homeFeedControllerProvider);
    final hasFilters =
        state.categories.isNotEmpty || state.phase == HomeFeedPhase.ready;
    final controller = ref.read(homeFeedControllerProvider.notifier);
    return WenyouBrowseScaffold(
      label: '首页',
      header: Row(
        children: [
          const Expanded(child: HomeSearchHeader()),
          if (state.query.categorySlug != null ||
              state.query.status != HomeThreadStatusFilter.all ||
              state.query.sort != HomeFeedSort.recommended ||
              state.query.tagId != null)
            TextButton.icon(
              key: const Key('home-reset-filters'),
              onPressed: controller.clearFilters,
              icon: const WenyouIcon(WenyouIconIds.actionClearFilter, size: 18),
              label: const Text('重置'),
            ),
        ],
      ),
      body: Column(
        children: [
          if (hasFilters)
            _HomeCategoryTabs(
              categories: state.categories,
              selected: state.query.categorySlug,
              onSelected: (slug) => ref
                  .read(homeFeedControllerProvider.notifier)
                  .selectCategory(slug),
            ),
          Expanded(
            child: WenyouSwipeTabRegion<String?>(
              key: const Key('home-category-swipe'),
              values: [
                null,
                for (final category in state.categories) category.slug,
              ],
              selected: state.query.categorySlug,
              onSelected: (slug) => ref
                  .read(homeFeedControllerProvider.notifier)
                  .selectCategory(slug),
              child: WenyouRefreshIndicator(
                onRefresh: () {
                  widget.onRefreshAnnouncement?.call();
                  return ref
                      .read(homeFeedControllerProvider.notifier)
                      .refresh();
                },
                child: CustomScrollView(
                  key: const PageStorageKey('home-feed-scroll'),
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (hasFilters)
                      HomeFeedFilters(
                        query: state.query,
                        onSortSelected: controller.selectSort,
                        onStatusSelected: controller.selectStatus,
                      ),
                    if (widget.announcement case final announcement?)
                      SliverToBoxAdapter(child: announcement),
                    ..._buildSlivers(context, state),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSlivers(BuildContext context, HomeFeedState state) {
    if (state.phase == HomeFeedPhase.loading) {
      return [
        const SliverFillRemaining(
          hasScrollBody: false,
          child: _HomeCenteredState(child: _HomeLoadingState()),
        ),
      ];
    }
    if (state.phase == HomeFeedPhase.failed) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _HomeCenteredState(
            child: _HomeErrorState(
              failure: state.failure,
              onRetry: () =>
                  ref.read(homeFeedControllerProvider.notifier).loadInitial(),
            ),
          ),
        ),
      ];
    }

    return [
      if (state.categoryFailure case final failure?)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            child: WenyouRetryFailure(
              inline: true,
              failure: failure,
              retryLabel: '重试分类',
              onRetry: state.isRetryingCategories
                  ? null
                  : () => ref
                        .read(homeFeedControllerProvider.notifier)
                        .retryCategories(),
            ),
          ),
        ),
      if (state.transientFailure != null)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            child: _HomeTransientError(
              failure: state.transientFailure!,
              onRetry:
                  state.transientRetryAction == HomeFeedRetryAction.loadMore
                  ? () =>
                        ref.read(homeFeedControllerProvider.notifier).loadMore()
                  : () =>
                        ref.read(homeFeedControllerProvider.notifier).refresh(),
            ),
          ),
        ),
      if (state.items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _HomeCenteredState(
            topPadding: 12,
            child: WenyouEmptyState(
              icon: WenyouIconIds.contentThread,
              title: '暂无公开主题',
              action: OutlinedButton.icon(
                onPressed: () => ref
                    .read(homeFeedControllerProvider.notifier)
                    .clearFilters(),
                icon: const WenyouIcon(WenyouIconIds.actionClearFilter),
                label: const Text('查看全部主题'),
              ),
            ),
          ),
        )
      else
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final thread = state.items[index];
              return WenyouContentFrame(
                top: context.wenyouTokens.cardGap,
                child: Builder(
                  builder: (cardContext) => HomeThreadCard(
                    key: Key('home-thread-${thread.id}'),
                    thread: thread,
                    category: state.categoryFor(thread.categorySlug),
                    onTap: () => context.pushNamed(
                      'thread-detail',
                      pathParameters: {'threadId': thread.id},
                      extra: WenyouCardOrigin.capture(cardContext),
                    ),
                    onTagTap: (tag) => context.pushNamed(
                      'tag-threads',
                      pathParameters: {'tagId': tag.id},
                    ),
                    dense: true,
                  ),
                ),
              );
            },
            childCount: state.items.length,
            addAutomaticKeepAlives: false,
          ),
        ),
      if (state.items.isNotEmpty)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            bottom: context.wenyouTokens.space32,
            child: _HomeFeedFooter(
              state: state,
              onLoadMore: () =>
                  ref.read(homeFeedControllerProvider.notifier).loadMore(),
            ),
          ),
        ),
    ];
  }
}

class _HomeCenteredState extends StatelessWidget {
  const _HomeCenteredState({required this.child, this.topPadding = 16});

  final Widget child;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: WenyouContentFrame(
        top: topPadding,
        bottom: context.wenyouTokens.space32,
        child: child,
      ),
    );
  }
}

class _HomeLoadingState extends StatelessWidget {
  const _HomeLoadingState();

  @override
  Widget build(BuildContext context) {
    return const WenyouListSkeleton(
      label: '正在加载推荐主题',
      itemCount: 2,
      contentCards: true,
    );
  }
}

class _HomeErrorState extends StatelessWidget {
  const _HomeErrorState({required this.failure, required this.onRetry});

  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouRetryFailure(
      panel: true,
      icon: WenyouIconIds.statusOffline,
      title: '主题列表加载失败',
      message: failure?.userMessage ?? '请检查网络后重试。',
      failure: failure,
      retryKey: const Key('home-retry'),
      onRetry: onRetry,
      retryLabel: '重试',
    );
  }
}

class _HomeTransientError extends StatelessWidget {
  const _HomeTransientError({required this.failure, required this.onRetry});

  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouRetryFailure(inline: true, failure: failure, onRetry: onRetry);
  }
}

class _HomeCategoryTabs extends StatelessWidget {
  const _HomeCategoryTabs({
    required this.categories,
    required this.selected,
    required this.onSelected,
  });

  final List<ThreadCategory> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    const allCategories = '__all_categories__';
    final categoryLabels = <String, String>{
      allCategories: '全部',
      for (final category in categories) category.slug: category.name,
    };
    return WenyouContentTabs<String>(
      key: const Key('home-category-menu'),
      keyPrefix: 'home-category',
      semanticsLabel: '主题分类',
      placement: WenyouTabPlacement.page,
      options: [
        for (final entry in categoryLabels.entries)
          WenyouFilterOption(
            value: entry.key,
            label: entry.value,
            keyValue: entry.key,
          ),
      ],
      selected: selected ?? allCategories,
      onSelected: (value) => onSelected(value == allCategories ? null : value),
    );
  }
}

class _HomeFeedFooter extends StatelessWidget {
  const _HomeFeedFooter({required this.state, required this.onLoadMore});

  final HomeFeedState state;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    return WenyouPaginationFooter(
      hasMore: state.hasMore,
      isLoading: state.isLoadingMore,
      onLoadMore: onLoadMore,
      loadMoreLabel: '加载更多主题',
      loadingLabel: '正在加载更多主题',
      endLabel: '已经看到全部公开主题',
      loadMoreKey: const Key('home-load-more'),
    );
  }
}
