import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/cursor_page_request.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/request_epoch.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/paging.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/home/application/home_repository_ports.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';

enum HomeFeedPhase { loading, ready, failed }

enum HomeFeedRetryAction { refresh, loadMore }

const _unset = Object();

class HomeFeedState {
  const HomeFeedState({
    this.phase = HomeFeedPhase.loading,
    this.categorySnapshot,
    this.isRetryingCategories = false,
    this.categoryFailure,
    this.items = const [],
    this.query = const HomeFeedQuery(),
    this.cursor,
    this.hasMore = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.failure,
    this.transientFailure,
    this.transientRetryAction = HomeFeedRetryAction.refresh,
  });

  final HomeFeedPhase phase;
  final List<ThreadCategory>? categorySnapshot;
  List<ThreadCategory> get categories => categorySnapshot ?? const [];
  final bool isRetryingCategories;
  final ApiFailure? categoryFailure;
  final List<ThreadFeedCardModel> items;
  final HomeFeedQuery query;
  final String? cursor;
  final bool hasMore;
  final bool isRefreshing;
  final bool isLoadingMore;
  final ApiFailure? failure;
  final ApiFailure? transientFailure;
  final HomeFeedRetryAction transientRetryAction;

  ThreadCategoryPresentation? categoryFor(String? slug) {
    // 未读到目录时不伪造历史分类。失败只在重试入口提示一次。
    if (categorySnapshot == null && slug?.trim().isNotEmpty == true) {
      return null;
    }
    return resolveThreadCategoryPresentation(slug, categories: categories);
  }

  HomeFeedState copyWith({
    HomeFeedPhase? phase,
    List<ThreadCategory>? categories,
    bool? isRetryingCategories,
    Object? categoryFailure = _unset,
    List<ThreadFeedCardModel>? items,
    HomeFeedQuery? query,
    Object? cursor = _unset,
    bool? hasMore,
    bool? isRefreshing,
    bool? isLoadingMore,
    Object? failure = _unset,
    Object? transientFailure = _unset,
    HomeFeedRetryAction? transientRetryAction,
  }) {
    return HomeFeedState(
      phase: phase ?? this.phase,
      categorySnapshot: categories ?? categorySnapshot,
      isRetryingCategories: isRetryingCategories ?? this.isRetryingCategories,
      categoryFailure: identical(categoryFailure, _unset)
          ? this.categoryFailure
          : categoryFailure as ApiFailure?,
      items: items ?? this.items,
      query: query ?? this.query,
      cursor: identical(cursor, _unset) ? this.cursor : cursor as String?,
      hasMore: hasMore ?? this.hasMore,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      failure: identical(failure, _unset)
          ? this.failure
          : failure as ApiFailure?,
      transientFailure: identical(transientFailure, _unset)
          ? this.transientFailure
          : transientFailure as ApiFailure?,
      transientRetryAction: transientRetryAction ?? this.transientRetryAction,
    );
  }
}

class HomeFeedController extends StateNotifier<HomeFeedState> {
  HomeFeedController(this._repository, {bool autoStart = true})
    : super(const HomeFeedState()) {
    if (autoStart) unawaited(loadInitial());
  }

  final HomeRepository _repository;
  final _requestEpoch = RequestEpoch();
  final _categoryEpoch = RequestEpoch();

  Future<void> loadInitial() => _loadHome(refresh: false);

  Future<void> refresh() => _loadHome(refresh: true);

  Future<void> _loadHome({required bool refresh}) async {
    // 两个结果独立显示，刷新手势等两者都结束。切换筛选不应丢弃在途目录。
    await Future.wait([
      _loadCategories(refresh: refresh),
      _loadFirstPage(refresh: refresh),
    ]);
  }

  Future<void> retryCategories() async {
    if (state.categoryFailure == null || state.isRetryingCategories) return;
    await _loadCategories(refresh: true);
  }

  Future<void> _loadCategories({required bool refresh}) async {
    final epoch = _categoryEpoch.begin();
    if (state.categoryFailure != null) {
      state = state.copyWith(isRetryingCategories: true);
    }
    try {
      final categories = await _repository.fetchCategories(refresh: refresh);
      if (!mounted || !_categoryEpoch.isCurrent(epoch)) return;
      state = state.copyWith(
        categories: categories,
        isRetryingCategories: false,
        categoryFailure: null,
      );
    } on Object catch (error) {
      if (!mounted || !_categoryEpoch.isCurrent(epoch)) return;
      state = state.copyWith(
        isRetryingCategories: false,
        categoryFailure: _asFailure(error, '分类加载失败，请重试。'),
      );
    }
  }

  Future<void> selectCategory(String? slug) async {
    if (state.query.categorySlug == slug) return;
    state = state.copyWith(
      query: HomeFeedQuery(
        categorySlug: slug,
        tagId: state.query.tagId,
        sort: state.query.sort,
        status: state.query.status,
      ),
    );
    await _loadFirstPage();
  }

  Future<void> selectSort(HomeFeedSort sort) async {
    if (state.query.sort == sort) return;
    state = state.copyWith(
      query: HomeFeedQuery(
        categorySlug: state.query.categorySlug,
        tagId: state.query.tagId,
        sort: sort,
        status: state.query.status,
      ),
    );
    await _loadFirstPage();
  }

  Future<void> selectStatus(HomeThreadStatusFilter status) async {
    if (state.query.status == status) return;
    state = state.copyWith(
      query: HomeFeedQuery(
        categorySlug: state.query.categorySlug,
        tagId: state.query.tagId,
        sort: state.query.sort,
        status: status,
      ),
    );
    await _loadFirstPage();
  }

  Future<void> clearFilters() async {
    final alreadyClear =
        state.query.categorySlug == null &&
        state.query.sort == HomeFeedSort.recommended &&
        state.query.status == HomeThreadStatusFilter.all;
    if (alreadyClear) {
      await refresh();
      return;
    }
    state = state.copyWith(query: const HomeFeedQuery());
    await _loadFirstPage();
  }

  Future<void> loadMore() async {
    if (state.phase != HomeFeedPhase.ready ||
        state.isLoadingMore ||
        state.isRefreshing ||
        !state.hasMore) {
      return;
    }
    final epoch = _requestEpoch.current;
    final query = state.query;
    state = state.copyWith(isLoadingMore: true, transientFailure: null);
    await loadCursorPage(
      fetch: () => _repository.fetchThreads(query: query, cursor: state.cursor),
      isCurrent: () => mounted && _requestEpoch.isCurrent(epoch),
      onPage: (page) {
        final appended = mergeUniqueBy(
          state.items,
          page.items,
          keyOf: (item) => item.id,
        );
        state = state.copyWith(
          items: appended,
          cursor: page.cursor,
          hasMore: page.hasMore,
          isLoadingMore: false,
        );
      },
      onInvalidCursor: () async {
        await _loadFirstPage();
      },
      mapFailure: (error) => _asFailure(error, '加载更多主题失败，请重试。'),
      onFailure: (failure) {
        state = state.copyWith(
          isLoadingMore: false,
          transientFailure: failure,
          transientRetryAction: HomeFeedRetryAction.loadMore,
        );
      },
    );
  }

  Future<void> _loadFirstPage({bool refresh = false}) async {
    final epoch = _requestEpoch.begin();
    state = refresh
        ? state.copyWith(
            isRefreshing: true,
            isLoadingMore: false,
            transientFailure: null,
          )
        : state.copyWith(
            phase: HomeFeedPhase.loading,
            items: const [],
            cursor: null,
            hasMore: false,
            isRefreshing: false,
            isLoadingMore: false,
            failure: null,
            transientFailure: null,
          );
    try {
      final page = await _repository.fetchThreads(query: state.query);
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return;
      state = state.copyWith(
        phase: HomeFeedPhase.ready,
        isRefreshing: false,
        failure: null,
        items: page.items,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    } on Object catch (error) {
      if (!mounted || !_requestEpoch.isCurrent(epoch)) return;
      final failure = _asFailure(
        error,
        refresh ? '刷新主题列表失败，请稍后重试。' : '主题列表加载失败，请稍后重试。',
      );
      state = state.items.isEmpty
          ? state.copyWith(
              phase: HomeFeedPhase.failed,
              isRefreshing: false,
              failure: failure,
            )
          : state.copyWith(
              isRefreshing: false,
              transientFailure: failure,
              transientRetryAction: HomeFeedRetryAction.refresh,
            );
    }
  }

  ApiFailure _asFailure(Object error, String message) {
    return mapApplicationFailure(error, message);
  }
}

final homeFeedControllerProvider =
    StateNotifierProvider<HomeFeedController, HomeFeedState>((ref) {
      ref.watch(viewerScopeProvider);
      final controller = HomeFeedController(ref.watch(homeRepositoryProvider));
      return controller;
    }, dependencies: [viewerScopeProvider, homeRepositoryProvider]);
