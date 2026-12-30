import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/domain/post_bookmark.dart';

class PostBookmarksState {
  const PostBookmarksState({
    this.page,
    this.unavailable = const {},
    this.loading = false,
    this.more = false,
    this.pending,
    this.failure,
  });

  final CursorPage<PostBookmark>? page;
  final Set<String> unavailable;
  final bool loading;
  final bool more;
  final String? pending;
  final ApiFailure? failure;
  bool get busy => loading || pending != null;
}

class PostBookmarksController extends AutoDisposeNotifier<PostBookmarksState> {
  int _epoch = 0;

  @override
  PostBookmarksState build() {
    ref.watch(viewerScopeProvider);
    final enabled = ref.watch(postBookmarksEnabledProvider);
    final epoch = ++_epoch;
    ref.onDispose(() => ++_epoch);
    if (enabled) {
      scheduleMicrotask(() {
        if (_epoch == epoch) unawaited(load());
      });
    }
    return const PostBookmarksState();
  }

  Future<void> load({bool more = false}) async {
    final before = state;
    final previous = before.page;
    if (before.busy ||
        !ref.read(postBookmarksEnabledProvider) ||
        (more && previous?.hasMore != true)) {
      return;
    }
    final epoch = ++_epoch;
    state = PostBookmarksState(
      page: previous,
      unavailable: before.unavailable,
      loading: true,
      more: more,
    );
    try {
      final next = await ref
          .read(postBookmarkRepositoryProvider)
          .fetchPage(cursor: more ? previous!.cursor : null);
      if (_epoch != epoch) return;
      state = PostBookmarksState(
        page: more ? previous!.append(next, idOf: (item) => item.postId) : next,
        unavailable: more ? before.unavailable : const {},
      );
    } on Object catch (error) {
      if (_epoch != epoch) return;
      final failure = mapApplicationFailure(error, '楼层收藏加载失败，请重试。');
      if (more && failure.isInvalidCursor) {
        state = const PostBookmarksState();
        await load();
        return;
      }
      state = PostBookmarksState(
        page: isPostUnavailable(failure) ? null : previous,
        unavailable: before.unavailable,
        more: more,
        failure: failure,
      );
    }
  }

  Future<bool> checkBeforeOpen(String id) async {
    if (state.busy || !ref.read(postBookmarksEnabledProvider)) return false;
    final before = state;
    final epoch = ++_epoch;
    state = PostBookmarksState(
      page: before.page,
      unavailable: before.unavailable,
      pending: id,
    );
    try {
      final saved = await ref.read(postBookmarkRepositoryProvider).status(id);
      if (epoch != _epoch) return false;
      state = saved ? before : _without(before, id);
      return saved;
    } on Object catch (error) {
      if (epoch != _epoch) return false;
      final failure = mapApplicationFailure(error, '收藏状态加载失败，请重试。');
      // 只保留可供本人取消的 ID，旧标题和预览不得继续展示。
      state = isPostUnavailable(failure)
          ? _without(before, id, hidden: true)
          : before;
      throw failure;
    }
  }

  Future<bool> remove(String id) async {
    if (state.busy || !ref.read(postBookmarksEnabledProvider)) return false;
    final before = state;
    final epoch = ++_epoch;
    state = PostBookmarksState(
      page: before.page,
      unavailable: before.unavailable,
      pending: id,
    );
    try {
      await ref.read(postBookmarkRepositoryProvider).setSaved(id, saved: false);
      if (epoch != _epoch) return false;
      state = _without(before, id);
      return true;
    } on Object catch (error) {
      if (epoch != _epoch) return false;
      final failure = mapApplicationFailure(error, '取消收藏失败，请重试。');
      state = isPostUnavailable(failure)
          ? _without(before, id, hidden: true)
          : before;
      throw failure;
    }
  }

  PostBookmarksState _without(
    PostBookmarksState before,
    String id, {
    bool hidden = false,
  }) {
    final page = before.page!;
    return PostBookmarksState(
      page: CursorPage(
        items: page.items
            .where((item) => item.postId != id)
            .toList(growable: false),
        hasMore: page.hasMore,
        cursor: page.cursor,
      ),
      unavailable: hidden
          ? {...before.unavailable, id}
          : ({...before.unavailable}..remove(id)),
    );
  }
}

bool isPostUnavailable(ApiFailure failure) =>
    failure.businessCode == 40403 ||
    failure.reason == FailureReason.permissionDenied ||
    failure.reason == FailureReason.notFound ||
    failure.httpStatus == 403 ||
    failure.httpStatus == 404;

final postBookmarksControllerProvider =
    NotifierProvider.autoDispose<PostBookmarksController, PostBookmarksState>(
      PostBookmarksController.new,
      dependencies: [
        viewerScopeProvider,
        postBookmarksEnabledProvider,
        postBookmarkRepositoryProvider,
      ],
    );
