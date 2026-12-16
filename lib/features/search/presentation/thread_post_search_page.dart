import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/search/application/search_controller.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';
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
  void dispose() {
    _queryController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    _focusNode.unfocus();
    await ref
        .read(threadPostSearchControllerProvider(widget.threadId).notifier)
        .submit(_queryController.text);
  }

  @override
  Widget build(BuildContext context) {
    final provider = threadPostSearchControllerProvider(widget.threadId);
    final state = ref.watch(provider);
    ref.listen(provider.select((value) => value.query), (previous, next) {
      if (previous?.isNotEmpty == true && next.isEmpty) {
        _queryController.clear();
      }
    });
    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouBrowsePageBackground(context),
        title: const Text('主题内搜索'),
      ),
      body: WenyouRefreshIndicator(
        onRefresh: state.isQueryValid
            ? () => ref.read(provider.notifier).retry()
            : () async {},
        child: ListView.custom(
          key: PageStorageKey('thread-search-${widget.threadId}'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding(context),
          childrenDelegate: _results(state),
        ),
      ),
    );
  }

  Widget _form() {
    final tokens = context.wenyouTokens;
    return Padding(
      padding: EdgeInsets.only(bottom: tokens.space16),
      child: Semantics(
        container: true,
        label: '搜索当前主题的楼层内容',
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('thread-search-query-input'),
                controller: _queryController,
                focusNode: _focusNode,
                maxLength: 100,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: '主题内关键词',
                  hintText: '搜索全部子贴的楼层内容',
                  prefixIcon: WenyouIcon(WenyouIconIds.actionSearch),
                  counterText: '',
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            SizedBox(width: tokens.space8),
            SizedBox(
              height: tokens.minimumTouchTarget,
              child: FilledButton(
                key: const Key('thread-search-submit'),
                onPressed: _submit,
                child: const Text('搜索'),
              ),
            ),
          ],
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
        header: _form(),
        buildCard: (item) => _ThreadSearchResultCard(item: item),
        footer: WenyouPaginationFooter(
          hasMore: state.hasMore,
          isLoading: state.isLoadingMore,
          failure: state.failure,
          onLoadMore: () => ref.read(provider.notifier).loadMore(),
          loadMoreLabel: '加载更多结果',
          retryLabel: '重试加载更多',
          loadMoreKey: const Key('thread-search-load-more'),
        ),
      );
    }
    return SliverChildListDelegate([
      _form(),
      if (!search.hasQuery)
        const WenyouPanel(
          child: WenyouEmptyState(
            icon: WenyouIconIds.actionSearch,
            title: '输入关键词搜索当前主题',
          ),
        )
      else if (!search.isQueryValid)
        const WenyouPanel(
          child: WenyouEmptyState(
            icon: WenyouIconIds.editorHeading,
            title: '主题内搜索至少需要 2 个字符',
            message: '请补充一个字符后重新搜索。',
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
                const Text('正在搜索当前主题…'),
              ],
            ),
          ),
          SearchSectionPhase.failed => _ThreadSearchError(
            failure: state.failure,
            onRetry: () => ref.read(provider.notifier).retry(),
          ),
          SearchSectionPhase.ready => const WenyouPanel(
            child: WenyouEmptyState(
              icon: WenyouIconIds.statusNoResults,
              title: '当前主题没有匹配内容',
              message: '可以换个关键词后重新搜索。',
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
      tokens.space16,
      horizontal,
      tokens.space32,
    );
  }
}

class _ThreadSearchResultCard extends StatelessWidget {
  const _ThreadSearchResultCard({required this.item});

  final SearchPostResult item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Semantics(
      button: true,
      label: '打开当前主题中的匹配正文',
      child: WenyouPanel(
        key: Key('thread-search-result-${item.id}'),
        contentCard: true,
        onTap: () => context.push(
          AppRouteLocations.postTarget(
            item.threadId,
            item.id,
            parentPostId: item.parentPostId,
          ),
        ),
        padding: EdgeInsets.all(tokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.preview.isEmpty ? '该内容没有可显示的文字预览' : item.preview,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.wenyouCompactBody,
            ),
            SizedBox(height: tokens.space12),
            Text(
              '${item.authorLabel} · '
              '${item.floorNumber == null ? '楼中楼' : '#${item.floorNumber}'}',
              style: Theme.of(context).textTheme.wenyouCaption,
            ),
            SizedBox(height: tokens.space4),
            Text(
              item.subthreadTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.wenyouCaption,
            ),
          ],
        ),
      ),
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
