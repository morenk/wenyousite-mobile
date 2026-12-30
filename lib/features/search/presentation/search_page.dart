import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_widgets.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
import 'package:wenyousite_mobile/features/search/presentation/recent_searches.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_post_card.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_query_bar.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_result_rows.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_catalog.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_widgets.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final TextEditingController _queryController;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: ref.read(searchControllerProvider).query,
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit([String? recent]) async {
    if (recent != null) _queryController.text = recent;
    final term = _queryController.text.trim();
    if (term.isEmpty) {
      _queryController.clear();
      ref.read(searchControllerProvider.notifier).clear();
      _focusNode.requestFocus();
      return;
    }
    _focusNode.unfocus();
    final tab = ref.read(searchControllerProvider).activeTab;
    if (term.runes.length >= 2 ||
        tab == SearchResultTab.threads ||
        tab == SearchResultTab.users) {
      unawaited(ref.read(searchHistoryProvider.notifier).remember(term));
    }
    await ref.read(searchControllerProvider.notifier).submit(term);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchControllerProvider);
    ref.listen(sessionScopeProvider, (_, _) => _queryController.clear());
    ref.listen(searchControllerProvider.select((value) => value.query), (
      previous,
      next,
    ) {
      if (previous?.isNotEmpty == true && next.isEmpty) {
        _queryController.clear();
      }
    });
    return WenyouBrowseScaffold(
      label: '全站搜索',
      header: SearchQueryBar(
        scope: '全站搜索',
        hint: switch (state.activeTab) {
          SearchResultTab.posts => '搜正文与楼层',
          SearchResultTab.threads => '搜主题标题',
          SearchResultTab.moments => '搜动态',
          SearchResultTab.users => '搜用户名',
          SearchResultTab.overview => '搜全站',
        },
        keyPrefix: 'search',
        autofocus: true,
        controller: _queryController,
        focusNode: _focusNode,
        onSubmitted: _submit,
        onClear: () => ref.read(searchControllerProvider.notifier).clear(),
      ),
      body: Column(
        children: [
          WenyouConstrainedWidth(child: _SearchTabs(state: state)),
          Expanded(
            child: WenyouRefreshIndicator(
              onRefresh: state.hasQuery
                  ? () => Future.wait([
                      ref
                          .read(searchControllerProvider.notifier)
                          .refreshActive(),
                      ref
                          .read(
                            threadCategoryCatalogControllerProvider.notifier,
                          )
                          .refresh(),
                    ])
                  : () async {},
              child: ListView.custom(
                key: PageStorageKey((
                  'search-results-scroll',
                  state.query,
                  state.activeTab,
                )),
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: _pagePadding(context),
                childrenDelegate: state.hasQuery
                    ? _searchResults(state, ref)
                    : _singleResult(RecentSearches(onSelected: _submit)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  EdgeInsets _pagePadding(BuildContext context) {
    final tokens = context.wenyouTokens;
    final horizontal = wenyouHorizontalPagePadding(context);
    return EdgeInsets.fromLTRB(
      horizontal,
      tokens.cardGap,
      horizontal,
      tokens.space32,
    );
  }
}

class _SearchTabs extends ConsumerWidget {
  const _SearchTabs({required this.state});

  final SearchState state;
  static const _visibleTabs = [
    SearchResultTab.moments,
    SearchResultTab.threads,
    SearchResultTab.posts,
    SearchResultTab.users,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WenyouContentTabs<SearchResultTab>(
      key: const Key('search-tabs'),
      keyPrefix: 'search-tab',
      semanticsLabel: '搜索结果栏目',
      placement: WenyouTabPlacement.embedded,
      options: [
        for (final tab in _visibleTabs)
          WenyouFilterOption(
            value: tab,
            label: tab.label,
            semanticsLabel: tab == SearchResultTab.posts ? '正文与楼层' : null,
            keyValue: tab.name,
          ),
      ],
      selected: state.activeTab,
      onSelected: (tab) =>
          ref.read(searchControllerProvider.notifier).selectTab(tab),
    );
  }
}

SliverChildDelegate _singleResult(Widget child) =>
    SliverChildListDelegate([WenyouConstrainedWidth(child: child)]);

SliverChildDelegate _searchResults(SearchState state, WidgetRef ref) {
  if ((state.activeTab == SearchResultTab.moments ||
          state.activeTab == SearchResultTab.posts) &&
      !state.isContentQueryValid) {
    return _singleResult(
      WenyouPanel(
        child: WenyouEmptyState(
          icon: WenyouIconIds.editorHeading,
          title: '${state.activeTab.label}搜索至少需要 2 个字符',
          action: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final tab in [
                SearchResultTab.threads,
                SearchResultTab.users,
              ])
                TextButton(
                  onPressed: () => ref
                      .read(searchControllerProvider.notifier)
                      .selectTab(tab),
                  child: Text('搜${tab.label}'),
                ),
            ],
          ),
        ),
      ),
    );
  }
  return switch (state.activeTab) {
    SearchResultTab.overview => _singleResult(
      _OverviewSectionBody(state: state.overview),
    ),
    SearchResultTab.moments => _section(
      ref,
      state.moments,
      emptyTitle: '没有匹配的动态',
      buildCard: (item) => _MomentResultCard(item: item, query: state.query),
      footer: WenyouPaginationFooter(
        hasMore: state.moments.hasMore,
        isLoading: state.moments.isLoadingMore,
        failure: state.moments.failure,
        onLoadMore: () =>
            ref.read(searchControllerProvider.notifier).loadMoreMoments(),
        loadMoreKey: const Key('search-moments-load-more'),
      ),
    ),
    SearchResultTab.threads => _section(
      ref,
      state.threads,
      emptyTitle: '没有匹配的主题',
      buildCard: (item) => _ThreadResultCard(item: item, query: state.query),
      footer: WenyouPaginationFooter(
        hasMore: state.threads.hasMore,
        isLoading: state.threads.isLoadingMore,
        failure: state.threads.failure,
        onLoadMore: () =>
            ref.read(searchControllerProvider.notifier).loadMoreThreads(),
        loadMoreKey: const Key('search-threads-load-more'),
      ),
    ),
    SearchResultTab.users => _section(
      ref,
      state.users,
      emptyTitle: '没有匹配的用户',
      buildCard: (item) => _UserResultCard(item: item, query: state.query),
    ),
    SearchResultTab.posts => _section(
      ref,
      state.posts,
      emptyTitle: '没有匹配的正文',
      buildCard: (item) => SearchPostCard(item: item, query: state.query),
      footer: WenyouPaginationFooter(
        hasMore: state.posts.hasMore,
        isLoading: state.posts.isLoadingMore,
        failure: state.posts.failure,
        onLoadMore: () =>
            ref.read(searchControllerProvider.notifier).loadMorePosts(),
        loadMoreKey: const Key('search-posts-load-more'),
      ),
    ),
  };
}

SliverChildDelegate _section<T>(
  WidgetRef ref,
  SearchSectionState<T> state, {
  required String emptyTitle,
  required Widget Function(T) buildCard,
  Widget? footer,
}) {
  return switch (state.phase) {
    SearchSectionPhase.idle ||
    SearchSectionPhase.loading => _singleResult(const _SearchLoadingState()),
    SearchSectionPhase.failed => _singleResult(
      _SearchErrorState(
        failure: state.failure,
        onRetry: () => _retrySearchAndCategories(ref),
      ),
    ),
    SearchSectionPhase.ready when state.items.isEmpty => _singleResult(
      WenyouPanel(
        child: WenyouEmptyState(
          icon: WenyouIconIds.statusNoResults,
          title: emptyTitle,
          action: const _OtherSections(),
        ),
      ),
    ),
    SearchSectionPhase.ready => searchResultRows(
      items: state.items,
      buildCard: (item) => WenyouConstrainedWidth(child: buildCard(item)),
      footer: footer == null ? null : WenyouConstrainedWidth(child: footer),
    ),
  };
}

class _OtherSections extends ConsumerWidget {
  const _OtherSections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(searchControllerProvider);
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        for (final tab in _SearchTabs._visibleTabs)
          if (tab != state.activeTab &&
              (state.isContentQueryValid ||
                  tab == SearchResultTab.threads ||
                  tab == SearchResultTab.users))
            TextButton(
              key: ValueKey('search-empty-${tab.name}'),
              onPressed: () =>
                  ref.read(searchControllerProvider.notifier).selectTab(tab),
              child: Text('搜${tab.label}'),
            ),
      ],
    );
  }
}

class _OverviewSectionBody extends ConsumerWidget {
  const _OverviewSectionBody({required this.state});

  final SearchSectionState<SearchOverviewResult> state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (state.phase) {
      SearchSectionPhase.idle ||
      SearchSectionPhase.loading => const _SearchLoadingState(),
      SearchSectionPhase.failed => _SearchErrorState(
        failure: state.failure,
        onRetry: () => _retrySearchAndCategories(ref),
      ),
      SearchSectionPhase.ready
          when state.items.isEmpty || state.items.single.isEmpty =>
        const WenyouPanel(
          child: WenyouEmptyState(
            icon: WenyouIconIds.statusNoResults,
            title: '没有综合匹配结果',
          ),
        ),
      SearchSectionPhase.ready => _OverviewResults(result: state.items.single),
    };
  }
}

class _OverviewResults extends ConsumerWidget {
  const _OverviewResults({required this.result});

  final SearchOverviewResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final state = ref.watch(searchControllerProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.threads.isNotEmpty)
          _OverviewGroup(
            title: '主题',
            total: result.threads.length,
            onAll: () => ref
                .read(searchControllerProvider.notifier)
                .selectTab(SearchResultTab.threads),
            children: [
              for (final item in result.threads.take(2))
                _ThreadResultCard(item: item, query: state.query),
            ],
          ),
        if (result.threads.isNotEmpty && result.users.isNotEmpty)
          SizedBox(height: tokens.space20),
        if (result.users.isNotEmpty)
          _OverviewGroup(
            title: '用户',
            total: result.users.length,
            onAll: () => ref
                .read(searchControllerProvider.notifier)
                .selectTab(SearchResultTab.users),
            children: [
              for (final item in result.users.take(2))
                _UserResultCard(item: item, query: state.query),
            ],
          ),
        if ((result.threads.isNotEmpty || result.users.isNotEmpty) &&
            result.posts.isNotEmpty)
          SizedBox(height: tokens.space20),
        if (result.posts.isNotEmpty)
          _OverviewGroup(
            title: '正文',
            total: result.posts.length,
            onAll: () => ref
                .read(searchControllerProvider.notifier)
                .selectTab(SearchResultTab.posts),
            children: [
              for (final item in result.posts.take(2))
                SearchPostCard(item: item, query: state.query),
            ],
          ),
      ],
    );
  }
}

class _OverviewGroup extends StatelessWidget {
  const _OverviewGroup({
    required this.title,
    required this.total,
    required this.onAll,
    required this.children,
  });

  final String title;
  final int total;
  final VoidCallback onAll;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WenyouSectionHeader(
          title: title,
          subtitle: '综合结果共 $total 条',
          trailing: TextButton(onPressed: onAll, child: const Text('查看全部')),
        ),
        SizedBox(height: tokens.space8),
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) SizedBox(height: tokens.cardGap),
          children[index],
        ],
      ],
    );
  }
}

class _MomentResultCard extends StatelessWidget {
  const _MomentResultCard({required this.item, required this.query});
  final String query;

  final MomentCard item;

  @override
  Widget build(BuildContext context) {
    return MomentCardTile(
      moment: item,
      searchQuery: query,
      onTap: () => context.pushNamed(
        'moment-detail',
        pathParameters: {'momentId': item.id},
        extra: WenyouCardOrigin.capture(context),
      ),
      onAuthorTap: () => context.pushNamed(
        'user-profile',
        pathParameters: {'userId': item.author.id},
      ),
    );
  }
}

Future<void> _retrySearchAndCategories(WidgetRef ref) async {
  await Future.wait([
    ref.read(searchControllerProvider.notifier).retryActive(),
    ref.read(threadCategoryCatalogControllerProvider.notifier).refresh(),
  ]);
}

class _ThreadResultCard extends ConsumerWidget {
  const _ThreadResultCard({required this.item, required this.query});
  final String query;

  final SearchThreadResult item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref
        .watch(threadCategoryCatalogControllerProvider)
        .resolve(item.categorySlug);
    return HomeThreadCard(
      key: Key('search-thread-${item.id}'),
      thread: item,
      searchQuery: query,
      category: category,
      onTap: () => context.pushNamed(
        'thread-detail',
        pathParameters: {'threadId': item.id},
        extra: WenyouCardOrigin.capture(context),
      ),
      onTagTap: (tag) =>
          context.pushNamed('tag-threads', pathParameters: {'tagId': tag.id}),
    );
  }
}

class _UserResultCard extends StatelessWidget {
  const _UserResultCard({required this.item, required this.query});
  final String query;

  final SearchUserResult item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Semantics(
      button: true,
      label: '打开用户 ${item.username}',
      child: WenyouPanel(
        key: Key('search-user-${item.id}'),
        contentCard: true,
        onTap: () => context.pushNamed(
          'user-profile',
          pathParameters: {'userId': item.id},
          extra: WenyouCardOrigin.capture(context),
        ),
        padding: EdgeInsets.all(tokens.space16),
        child: Row(
          children: [
            _SearchAvatar(url: item.avatarUrl, name: item.username),
            SizedBox(width: tokens.space12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  wenyouSearchText(
                    item.username,
                    query: query,
                    style: Theme.of(context).textTheme.wenyouRowTitle,
                  ),
                  if (item.bio != null) ...[
                    SizedBox(height: tokens.space4),
                    Text(
                      item.bio!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.wenyouCaption,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: tokens.space8),
            const WenyouIcon(WenyouIconIds.navigationNext),
          ],
        ),
      ),
    );
  }
}

class _SearchAvatar extends StatelessWidget {
  const _SearchAvatar({required this.url, required this.name});

  final String? url;
  final String name;

  @override
  Widget build(BuildContext context) {
    return WenyouAvatar(
      username: name,
      avatarUrl: url,
      size: context.wenyouTokens.minimumTouchTarget,
    );
  }
}

class _SearchLoadingState extends StatelessWidget {
  const _SearchLoadingState();

  @override
  Widget build(BuildContext context) {
    return const WenyouListSkeleton(
      label: '正在搜索',
      itemCount: 2,
      contentCards: true,
    );
  }
}

class _SearchErrorState extends StatelessWidget {
  const _SearchErrorState({required this.failure, required this.onRetry});

  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouRetryFailure(
      panel: true,
      icon: WenyouIconIds.statusOffline,
      title: '搜索失败',
      message: failure?.userMessage ?? '请检查网络后重试。',
      failure: failure,
      retryKey: const Key('search-retry'),
      onRetry: onRetry,
      retryLabel: '重试',
    );
  }
}
