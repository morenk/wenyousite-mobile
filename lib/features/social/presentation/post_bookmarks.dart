import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/storage/interaction_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/bookmark_browser.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_page_failure_state.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/social/application/bookmark_notes.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmark_repository_ports.dart';
import 'package:wenyousite_mobile/features/social/application/post_bookmarks_controller.dart';
import 'package:wenyousite_mobile/features/social/domain/post_bookmark.dart';
import 'package:wenyousite_mobile/features/social/presentation/bookmark_note_field.dart';

VoidCallback? postBookmarkAction(
  BuildContext context,
  WidgetRef ref,
  String id, {
  required bool isReply,
}) {
  if (!ref.watch(postBookmarksEnabledProvider)) return null;
  final viewer = ref.watch(viewerScopeProvider);
  return () async {
    if (!context.mounted ||
        viewer != ref.read(viewerScopeProvider) ||
        !ref.read(postBookmarksEnabledProvider)) {
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      animationStyle: wenyouOverlayMotion(context),
      builder: (_) => _PostBookmarkDialog(
        id: id,
        viewer: viewer,
        target: isReply ? '回复' : '楼层',
      ),
    );
    if (!context.mounted ||
        saved == null ||
        viewer != ref.read(viewerScopeProvider)) {
      return;
    }
    showWenyouSnackBar(context, saved ? '已收藏，仅自己可见' : '已取消收藏');
  };
}

class _PostBookmarkDialog extends ConsumerStatefulWidget {
  const _PostBookmarkDialog({
    required this.id,
    required this.viewer,
    required this.target,
  });
  final String id;
  final ViewerScope viewer;
  final String target;

  @override
  ConsumerState<_PostBookmarkDialog> createState() =>
      _PostBookmarkDialogState();
}

class _PostBookmarkDialogState extends ConsumerState<_PostBookmarkDialog> {
  final _note = TextEditingController();
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool? _saved;
  bool _busy = false;
  ApiFailure? _failure;
  bool get _current =>
      mounted &&
      ref.read(viewerScopeProvider) == widget.viewer &&
      ref.read(postBookmarksEnabledProvider);

  @override
  void initState() {
    super.initState();
    if (_current) _check();
  }

  Future<void> _check() async {
    if (!_current || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      final value = await ref
          .read(postBookmarkRepositoryProvider)
          .status(widget.id);
      if (_current) setState(() => _saved = value);
    } on Object catch (error) {
      if (_current) {
        setState(
          () => _failure = mapApplicationFailure(error, '收藏状态加载失败，请重试。'),
        );
      }
    } finally {
      if (_current) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_current || _busy || _saved == null) return;
    final target = !_saved!;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final user = widget.viewer.session.accountId;
    final notes = user == null ? null : ref.read(bookmarkNotesProvider);
    final noteText = target ? _note.text : '';
    try {
      await ref
          .read(postBookmarkRepositoryProvider)
          .setSaved(widget.id, saved: target);
      final noteSaved = await _saveNote(notes, user, widget.id, noteText);
      if (!mounted || !_current) return;
      ref.invalidate(postBookmarksControllerProvider);
      if (!noteSaved) {
        showWenyouSnackBar(
          context,
          target ? '已收藏，备注未保存。请在收藏夹中补填。' : '已取消收藏，未能清除本机备注。',
          tone: WenyouSnackBarTone.error,
        );
        Navigator.of(context).pop();
        return;
      }
      unawaited(InteractionFeedback.device.pulse());
      Navigator.of(context).pop(target);
    } on Object catch (error) {
      if (!_current) return;
      setState(() {
        _busy = false;
        _saved = null;
        _failure = mapApplicationFailure(error, '收藏操作失败，请重新查看。');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(viewerScopeProvider) != widget.viewer ||
        !ref.watch(postBookmarksEnabledProvider)) {
      return WenyouNoticeDialog(
        title: '已退出收藏操作',
        content: const Text('请重新打开。'),
        onClose: () => Navigator.of(context).pop(),
      );
    }
    final failure = _failure;
    final unavailable = failure != null && isPostUnavailable(failure);
    final remove = _saved == true;
    return WenyouPendingConfirmationDialog(
      title: remove ? '取消收藏这条${widget.target}？' : '收藏${widget.target}',
      message: failure != null
          ? _bookmarkFailureText(failure)
          : _saved == null
          ? '正在查看收藏状态'
          : remove
          ? '将从我的收藏移除。'
          : '仅自己可见。',
      confirmLabel: _saved == null
          ? '重新查看'
          : remove
          ? '取消收藏'
          : '收藏',
      feedback: _saved == false && widget.viewer.session.accountId != null
          ? BookmarkNoteField(controller: _note, enabled: !_busy)
          : null,
      confirmKey: const Key('post-bookmark-confirm'),
      onConfirm: unavailable || _busy
          ? null
          : _saved == null
          ? _check
          : _submit,
      pending: _busy && _saved != null,
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}

// 本机写入失败不能重放已成功的服务端收藏。
Future<bool> _saveNote(
  BookmarkNotes? notes,
  String? user,
  String id,
  String text,
) async {
  if (notes == null || user == null) return true;
  try {
    await notes.set((accountId: user, postId: id), text);
    return true;
  } on Object {
    return false;
  }
}

String _bookmarkFailureText(ApiFailure failure) {
  final message = switch (failure) {
    _ when isPostUnavailable(failure) => '这条内容已不可查看。',
    ApiFailure(diagnosticCode: 'post_bookmarks_invalid_write') =>
      '收藏操作失败，请重新查看。',
    ApiFailure(reason: FailureReason.contractViolation) => '收藏状态加载失败，请重试。',
    _ => null,
  };
  return UserFacingFailure.fromApi(failure, message: message).message;
}

class PostBookmarksView extends ConsumerWidget {
  const PostBookmarksView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(postBookmarksEnabledProvider)) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(postBookmarksControllerProvider);
    final notifier = ref.read(postBookmarksControllerProvider.notifier);
    final page = state.page;
    if (page == null) {
      return state.failure == null
          ? const WenyouListSkeleton(label: '正在加载楼层收藏')
          : WenyouPageFailureState(
              title: '楼层收藏加载失败',
              failure: state.failure,
              onRetry: notifier.load,
            );
    }
    final viewer = ref.watch(viewerScopeProvider);
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    return BookmarkBrowser<PostBookmark>(
      key: ValueKey(viewer),
      items: page.items,
      title: (item) => item.threadTitle,
      searchText: (item) =>
          [item.threadTitle, item.locationLabel, item.preview].join(' '),
      hasMore: page.hasMore,
      busy: state.busy,
      failed: state.failure != null,
      loadMore: () => notifier.load(more: true),
      builder: (visible, view) {
        final count =
            visible.length + (view.searching ? 0 : state.unavailable.length);
        return WenyouRefreshIndicator(
          onRefresh: notifier.load,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(tokens.space12),
            itemCount: count + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  children: [
                    if (state.failure != null && !state.more)
                      WenyouRetryFailure(
                        message: '楼层收藏刷新失败',
                        failure: state.failure!,
                        onRetry: notifier.load,
                        inline: true,
                      ),
                    if (!view.searching && count == 0 && !page.hasMore)
                      const WenyouEmptyState(
                        icon: WenyouIconIds.actionBookmark,
                        title: '暂无楼层收藏',
                      ),
                  ],
                );
              }
              if (index > count) {
                return WenyouLoadMoreControl(
                  hasMore: !view.managedPaging && page.hasMore,
                  isLoading: !view.managedPaging && state.more && state.loading,
                  onLoadMore: state.busy
                      ? null
                      : () => notifier.load(more: true),
                  failure: state.more ? state.failure : null,
                  loadMoreKey: const Key('post-bookmarks-more'),
                );
              }
              final item = index <= visible.length ? visible[index - 1] : null;
              final id =
                  item?.postId ??
                  state.unavailable.elementAt(index - visible.length - 1);
              return WenyouConstrainedWidth(
                child: Card(
                  margin: EdgeInsets.only(bottom: tokens.cardGap),
                  key: ValueKey('post-bookmark-$id'),
                  child: ListTile(
                    onTap: item == null || state.busy
                        ? null
                        : () => _open(context, ref, item),
                    title: Text(
                      item?.threadTitle ?? '内容已不可查看',
                      style: text.wenyouCompactTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: item == null
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.locationLabel,
                                style: text.wenyouCaption.copyWith(
                                  color: tokens.mutedText,
                                ),
                              ),
                              if (item.preview.isNotEmpty)
                                Text(
                                  item.preview,
                                  style: text.wenyouCompactBody,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              BookmarkNoteLink(id: id, enabled: !state.busy),
                            ],
                          ),
                    trailing: WenyouAsyncIconButton(
                      key: ValueKey('post-bookmark-remove-$id'),
                      label: '取消收藏',
                      filled: true,
                      icon: WenyouIconIds.actionBookmark,
                      isLoading: state.pending == id,
                      onPressed: state.busy
                          ? null
                          : () => _remove(context, ref, id),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    PostBookmark item,
  ) async {
    final viewer = ref.read(viewerScopeProvider);
    try {
      final saved = await ref
          .read(postBookmarksControllerProvider.notifier)
          .checkBeforeOpen(item.postId);
      if (!context.mounted || ref.read(viewerScopeProvider) != viewer) return;
      if (!saved) {
        showWenyouSnackBar(context, '此收藏已移除');
        return;
      }
      await context.push(
        AppRouteLocations.postTarget(
          item.threadId,
          item.postId,
          parentPostId: item.parentPostId,
        ),
      );
    } on ApiFailure catch (error) {
      if (context.mounted && viewer == ref.read(viewerScopeProvider)) {
        showWenyouSnackBar(context, _bookmarkFailureText(error));
      }
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, String id) async {
    final viewer = ref.read(viewerScopeProvider);
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '取消这条收藏？',
      confirmLabel: '取消收藏',
      cancelLabel: '保留',
      confirmKey: const Key('post-bookmark-remove-confirm'),
    );
    if (!confirmed ||
        !context.mounted ||
        viewer != ref.read(viewerScopeProvider)) {
      return;
    }
    try {
      final user = viewer.session.accountId;
      final notes = user == null ? null : ref.read(bookmarkNotesProvider);
      final removed = await ref
          .read(postBookmarksControllerProvider.notifier)
          .remove(id);
      if (!removed) return;
      final cleared = await _saveNote(notes, user, id, '');
      if (context.mounted && viewer == ref.read(viewerScopeProvider)) {
        if (!cleared) {
          showWenyouSnackBar(
            context,
            '已取消收藏，未能清除本机备注。',
            tone: WenyouSnackBarTone.error,
          );
        } else {
          unawaited(InteractionFeedback.device.pulse());
          showWenyouSnackBar(
            context,
            '已取消收藏',
            pacing: WenyouSnackBarPacing.quick,
          );
        }
      }
    } on ApiFailure catch (error) {
      if (context.mounted && viewer == ref.read(viewerScopeProvider)) {
        showWenyouSnackBar(context, _bookmarkFailureText(error));
      }
    }
  }
}
