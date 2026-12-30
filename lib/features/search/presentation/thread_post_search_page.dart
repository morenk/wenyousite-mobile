import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';
import 'package:wenyousite_mobile/features/search/presentation/recent_searches.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_post_card.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_query_bar.dart';
import 'package:wenyousite_mobile/features/search/presentation/search_result_rows.dart';

class ThreadPostSearchPage extends ConsumerStatefulWidget {
  const ThreadPostSearchPage({required this.threadId, super.key});

  final String threadId;

  @override
  ConsumerState<ThreadPostSearchPage> createState() =>
      _ThreadPostSearchPageState();
}

class _ThreadPostSearchPageState extends ConsumerState<ThreadPostSearchPage> {
  late final TextEditingController _queryController;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: ref.read(threadPostSearchControllerProvider(widget.threadId)).query,
    );
  }

  @override
  void didUpdateWidget(covariant ThreadPostSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.threadId != widget.threadId) {
      _queryController.text = ref
          .read(threadPostSearchControllerProvider(widget.threadId))
          .query;
    }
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
      ref
          .read(threadPostSearchControllerProvider(widget.threadId).notifier)
          .clear();
      _focusNode.requestFocus();
      return;
    }
    if (term.runes.length >= 2) {
      unawaited(
        ref
            .read(searchHistoryProvider.notifier)
            .remember(term, threadId: widget.threadId),
      );
    }
    _focusNode.unfocus();
    await ref
        .read(threadPostSearchControllerProvider(widget.threadId).notifier)
        .submit(term);
  }

  @override
  Widget build(BuildContext context) {
    final provider = threadPostSearchControllerProvider(widget.threadId);
    final state = ref.watch(provider);
    ref.listen(sessionScopeProvider, (_, _) => _queryController.clear());
    ref.listen(provider.select((value) => value.query), (previous, next) {
      if (previous?.isNotEmpty == true && next.isEmpty) {
        _queryController.clear();
      }
    });
    return WenyouBrowseScaffold(
      label: '主题内搜索',
      header: SearchQueryBar(
        scope: '主题内搜索',
        hint: '搜正文与楼层',
        keyPrefix: 'thread-search',
        controller: _queryController,
        focusNode: _focusNode,
        onSubmitted: _submit,
        onClear: () => ref.read(provider.notifier).clear(),
      ),
      body: WenyouRefreshIndicator(
        onRefresh: state.isQueryValid
            ? () => ref.read(provider.notifier).retry()
            : () async {},
        child: ListView.custom(
          key: PageStorageKey(('thread-search', widget.threadId, state.query)),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding(context),
          childrenDelegate: _results(state),
        ),
      ),
    );
  }

  SliverChildDelegate _results(ThreadPostSearchState search) {
    final state = search.results;
    final provider = threadPostSearchControllerProvider(widget.threadId);
    if (search.isQueryValid &&
        state.phase == SearchSectionPhase.ready &&
        state.items.isNotEmpty) {
      return searchResultRows(
        items: state.items,
        buildCard: (item) => WenyouConstrainedWidth(
          child: SearchPostCard(
            item: item,
            query: search.query,
            withinThread: true,
          ),
        ),
        footer: WenyouPaginationFooter(
          hasMore: state.hasMore,
          isLoading: state.isLoadingMore,
          failure: state.failure,
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          loadMoreKey: const Key('thread-search-load-more'),
        ),
      );
    }
    return SliverChildListDelegate([
      if (!search.hasQuery)
        RecentSearches(threadId: widget.threadId, onSelected: _submit)
      else if (!search.isQueryValid)
        WenyouPanel(
          child: WenyouEmptyState(
            icon: WenyouIconIds.editorHeading,
            title: '主题内搜索至少需要 2 个字符',
            action: TextButton(
              onPressed: _focusNode.requestFocus,
              child: const Text('补充关键词'),
            ),
          ),
        )
      else
        switch (state.phase) {
          SearchSectionPhase.idle || SearchSectionPhase.loading => WenyouPanel(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox.square(
                  dimension: 20,
                  child: WenyouCircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: context.wenyouTokens.space12),
                const Flexible(child: Text('正在搜索当前主题…')),
              ],
            ),
          ),
          SearchSectionPhase.failed => _ThreadSearchError(
            failure: state.failure,
            onRetry: () => ref.read(provider.notifier).retry(),
          ),
          SearchSectionPhase.ready => WenyouPanel(
            child: WenyouEmptyState(
              icon: WenyouIconIds.statusNoResults,
              title: '当前主题没有匹配内容',
              action: TextButton(
                onPressed: () {
                  _queryController.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: _queryController.text.length,
                  );
                  _focusNode.requestFocus();
                },
                child: const Text('更换关键词'),
              ),
            ),
          ),
        },
    ]);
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

class _ThreadSearchError extends StatelessWidget {
  const _ThreadSearchError({required this.failure, required this.onRetry});

  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouRetryFailure(
      panel: true,
      icon: WenyouIconIds.statusOffline,
      title: '主题内搜索失败',
      message: failure?.userMessage ?? '请检查网络后重试。',
      failure: failure,
      retryKey: const Key('thread-search-retry'),
      onRetry: onRetry,
      retryLabel: '重试',
    );
  }
}
