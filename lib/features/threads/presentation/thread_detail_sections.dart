import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/thread_font_preference.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_content_action_menu.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_reply_card.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_markdown.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_overflow_content.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_transient_target_frame.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/editor/editor.dart';
import 'package:wenyousite_mobile/features/media/reading_gallery.dart';
import 'package:wenyousite_mobile/features/posts/discussion.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/reports/domain/report_models.dart';
import 'package:wenyousite_mobile/features/reports/presentation/report_widgets.dart';
import 'package:wenyousite_mobile/features/stickers/presentation/sticker_widgets.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_widgets.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_dice_presentation.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_post_author_line.dart';

class ThreadDetailLoadingState extends StatelessWidget {
  const ThreadDetailLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: const WenyouContentFrame(
        top: 16,
        child: WenyouDetailSkeleton(label: '正在加载主题正文和楼层'),
      ),
    );
  }
}

class ThreadDetailFatalState extends StatelessWidget {
  const ThreadDetailFatalState({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final ApiFailure? failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final notFound = failure?.httpStatus == 404;
    return Align(
      alignment: Alignment.topCenter,
      child: WenyouContentFrame(
        top: 16,
        child: WenyouPanel(
          child: WenyouEmptyState(
            icon: notFound
                ? WenyouIconIds.actionHide
                : WenyouIconIds.statusOffline,
            title: notFound ? '这个主题暂时不可见' : '主题详情加载失败',
            message: notFound
                ? '它可能已经删除、设为私密，或当前账号没有访问权限。'
                : (failure?.userMessage ?? '请检查网络后重试。'),
            detail: wenyouFailureDetail(failure),
            action: notFound
                ? null
                : OutlinedButton.icon(
                    key: const Key('thread-detail-retry'),
                    onPressed: onRetry,
                    icon: const WenyouIcon(WenyouIconIds.actionRefresh),
                    label: const Text('重试'),
                  ),
          ),
        ),
      ),
    );
  }
}

class ThreadDetailTransientFailure extends StatelessWidget {
  const ThreadDetailTransientFailure({
    required this.failure,
    required this.onRetry,
    super.key,
  });

  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouStatusBanner(
      tone: WenyouStatusTone.error,
      message: failure.userMessage,
      detail: wenyouFailureDetail(failure),
      action: TextButton.icon(
        key: const Key('thread-detail-transient-retry'),
        onPressed: onRetry,
        icon: const WenyouIcon(WenyouIconIds.actionRefresh, size: 18),
        label: const Text('重试'),
      ),
    );
  }
}

class ThreadSubthreadBody extends ConsumerWidget {
  const ThreadSubthreadBody(
    this.detail,
    this.subthread, {
    required this.onEdit,
    this.pending = false,
    this.diagnosticMarkdownKey,
    this.galleryOrder = ReadingGalleryOrder.oldest,
    this.galleryAuthorId,
    super.key,
  });

  final ThreadDetailModel detail;
  final ThreadSubthreadModel subthread;
  final bool pending;
  final GlobalKey? diagnosticMarkdownKey;
  final ReadingGalleryOrder galleryOrder;
  final String? galleryAuthorId;
  final ValueChanged<PostComposerTarget> onEdit;
  bool get canManage => detail.canManageThread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final body = subthread.body;
    Widget buildContent(VoidCallback? openActions) => Padding(
      padding: EdgeInsets.symmetric(horizontal: tokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (body?.author case final author?) ...[
            ThreadPostAuthorLine(author: author, compact: true),
            SizedBox(height: tokens.space8),
          ],
          if (body == null || body.markdown.trim().isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    '这个子贴还没有正文。',
                    style: Theme.of(context).textTheme.wenyouCompactBody
                        .copyWith(color: tokens.mutedText),
                  ),
                ),
                if (canManage)
                  TextButton.icon(
                    key: Key('thread-body-add-${subthread.id}'),
                    onPressed: pending
                        ? null
                        : () =>
                              onEdit(threadDetailBodyTarget(detail, subthread)),
                    icon: const WenyouIcon(WenyouIconIds.actionAdd),
                    label: const Text('添加正文'),
                  ),
              ],
            )
          else if (body.postId == null)
            WenyouMarkdown(
              enableTextFonts: true,
              key: Key('thread-body-${subthread.id}'),
              bodyFontSize: ref.watch(threadBodyFontSizeProvider),
              data: body.markdown,
              mediaDisplays: body.mediaDisplays,
              mediaAudios: body.mediaAudios,
              mentionLabels: body.mentionLabels,
              diceLabels: threadDiceLabels(body.diceRolls),
              diceSemantics: threadDiceSemantics(body.diceRolls),
              diceDetails: threadDiceDetails(body.diceRolls),
              enablePlainTextFastPath: false,
              diagnosticRenderKey: diagnosticMarkdownKey,
              onInternalLink: (uri) => _showInternalLinkNotice(context, uri),
              onLongPressNonText: openActions,
            )
          else
            StickerPostMarkdown(
              enableTextFonts: true,
              key: Key('thread-body-${subthread.id}'),
              bodyFontSize: ref.watch(threadBodyFontSizeProvider),
              postId: body.postId!,
              postVersion: body.version ?? 1,
              galleryTarget: ReadingGalleryTarget(
                scope: ReadingGalleryScope.subthread,
                scopeId: subthread.id,
                order: galleryOrder,
                authorId: galleryAuthorId,
              ),
              data: body.markdown,
              mediaDisplays: body.mediaDisplays,
              mediaAudios: body.mediaAudios,
              mentionLabels: body.mentionLabels,
              diceLabels: threadDiceLabels(body.diceRolls),
              diceSemantics: threadDiceSemantics(body.diceRolls),
              diceDetails: threadDiceDetails(body.diceRolls),
              enablePlainTextFastPath: false,
              diagnosticRenderKey: diagnosticMarkdownKey,
              onInternalLink: (uri) => _showInternalLinkNotice(context, uri),
              onLongPressNonText: openActions,
            ),
        ],
      ),
    );
    if (body == null || body.markdown.trim().isEmpty) {
      return Semantics(
        container: true,
        label: '当前子贴暂无正文',
        child: buildContent(null),
      );
    }
    return PostCardActionMenu(
      canCopyText: true,
      canEdit: canManage,
      canDelete: false,
      canReport: false,
      pending: pending,
      semanticLabel: '子贴正文操作',
      actionKeyPrefix: 'thread-body-action-${subthread.id}',
      onSelected: (action) {
        switch (action) {
          case PostCardAction.copyText:
            unawaited(
              copyPostCardContent(
                context,
                '正文已复制。',
                write: () => ref.read(readerMarkdownClipboardWriterProvider)(
                  markdown: body.markdown,
                  diceLabels: threadDiceLabels(body.diceRolls),
                  mentionLabels: body.mentionLabels,
                  scope: ref.read(sessionScopeProvider),
                ),
              ),
            );
          case PostCardAction.copyLink:
            unawaited(copyPostCardLink(context, _publicBodyLink(), '正文链接已复制。'));
          case PostCardAction.edit:
            onEdit(threadDetailBodyTarget(detail, subthread));
          case PostCardAction.togglePin ||
              PostCardAction.delete ||
              PostCardAction.report:
            break;
        }
      },
      anchorBuilder: (context, handle) => Semantics(
        key: Key('thread-body-container-${subthread.id}'),
        container: true,
        label: '当前子贴正文',
        hint: canManage ? '长按文字选择，长按其他区域打开正文操作，可编辑正文' : '长按文字选择，长按其他区域打开正文操作',
        onLongPress: handle.open,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onLongPress: handle.open,
          child: buildContent(handle.open),
        ),
      ),
    );
  }

  String _publicBodyLink() => Uri.parse('https://wenyou.site')
      .replace(
        pathSegments: ['threads', detail.id],
        queryParameters: {'subthread': subthread.id},
      )
      .toString();
}

class ThreadTargetPostStatus extends StatelessWidget {
  const ThreadTargetPostStatus({
    required this.targetState,
    required this.expectedThreadId,
    required this.availableSubthreadIds,
    required this.onRetry,
    super.key,
  });

  final AsyncValue<ThreadPostTargetModel> targetState;
  final String expectedThreadId;
  final Set<String> availableSubthreadIds;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return targetState.when(
      loading: () => const WenyouStatusBanner(message: '正在加载楼层…'),
      error: (error, _) {
        final failure = error is ApiFailure ? error : null;
        final unavailable = failure?.httpStatus == 404;
        return WenyouStatusBanner(
          tone: unavailable ? WenyouStatusTone.neutral : WenyouStatusTone.error,
          message: unavailable
              ? '目标内容已不可见'
              : (failure?.userMessage ?? '目标内容定位失败，请重试。'),
          detail: unavailable ? null : wenyouFailureDetail(failure),
          action: unavailable
              ? null
              : TextButton.icon(
                  key: const Key('thread-target-retry'),
                  onPressed: onRetry,
                  icon: const WenyouIcon(WenyouIconIds.actionRefresh, size: 18),
                  label: const Text('重试定位'),
                ),
        );
      },
      data: (target) {
        if (target.threadId != expectedThreadId) {
          return WenyouStatusBanner(
            tone: WenyouStatusTone.error,
            message: '目标内容不属于当前主题',
            detail: '请返回搜索结果后重新打开。',
            action: TextButton.icon(
              onPressed: onRetry,
              icon: const WenyouIcon(WenyouIconIds.actionRefresh, size: 18),
              label: const Text('重新确认'),
            ),
          );
        }
        if (!availableSubthreadIds.contains(target.subthreadId)) {
          return WenyouStatusBanner(
            tone: WenyouStatusTone.error,
            message: '目标内容所属子贴暂时不可见',
            detail: '请返回搜索结果后重新打开，或稍后重试。',
            action: TextButton.icon(
              onPressed: onRetry,
              icon: const WenyouIcon(WenyouIconIds.actionRefresh, size: 18),
              label: const Text('重新确认'),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

class ThreadFloorsLoadingState extends StatelessWidget {
  const ThreadFloorsLoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return WenyouPanel(
      padding: EdgeInsets.all(tokens.space16),
      child: Row(
        children: [
          const SizedBox.square(
            dimension: 20,
            child: WenyouCircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: tokens.space12),
          const Expanded(child: Text('正在加载这个子贴的楼层…')),
        ],
      ),
    );
  }
}

class ThreadFloorCard extends ConsumerWidget {
  const ThreadFloorCard({
    required this.threadId,
    required this.floor,
    required this.canEdit,
    required this.canDelete,
    required this.canPin,
    required this.pending,
    required this.onReply,
    required this.onReplyToReply,
    this.onFilterAuthor,
    this.onOriginal,
    required this.onDiscussion,
    required this.onEdit,
    required this.onDelete,
    required this.onTogglePin,
    this.reportReturnTo,
    this.isFocused = false,
    this.targetFrameKey,
    this.galleryTarget,
    super.key,
  });

  final String threadId;
  final ReadingGalleryTarget? galleryTarget;
  final ThreadFloorModel floor;
  final bool isFocused;
  final GlobalKey? targetFrameKey;
  final bool canEdit;
  final bool canDelete;
  final bool canPin;
  final bool pending;
  final VoidCallback onReply;
  final ValueChanged<ThreadReplyModel> onReplyToReply;
  final ValueChanged<String>? onFilterAuthor;
  final ValueChanged<String>? onOriginal;
  final VoidCallback onDiscussion;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onTogglePin;
  final String? reportReturnTo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    return PostCardActionMenu(
      canCopyText: !floor.isDeleted,
      onBookmark: floor.isDeleted
          ? null
          : ref
                .watch(postBookmarkActionBuilderProvider)
                ?.call(context, ref, floor.id, isReply: false),
      canEdit: !floor.isDeleted && canEdit,
      canDelete: !floor.isDeleted && canDelete,
      canPin: !floor.isDeleted && canPin,
      isPinned: floor.isPinned,
      canReport: !floor.isDeleted && reportReturnTo != null,
      pending: pending,
      semanticLabel: '楼层操作',
      actionKeyPrefix: 'thread-floor-action-${floor.id}',
      onSelected: (action) => _handleAction(action, context, ref),
      anchorBuilder: (context, handle) => Semantics(
        key: Key('thread-floor-card-${floor.id}'),
        container: true,
        button: !pending && !floor.isDeleted,
        label: floor.floorNumber == null
            ? '回复楼层'
            : '回复第 ${floor.floorNumber} 楼',
        hint: '点击回复，长按文字选择，长按其他区域打开楼层操作',
        onTap: pending || floor.isDeleted ? null : onReply,
        onLongPress: handle.open,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: pending || floor.isDeleted ? null : onReply,
          onLongPress: handle.open,
          child: WenyouTransientTargetFrame(
            key: targetFrameKey,
            targetId: isFocused ? floor.id : null,
            announcement: '已定位到目标楼层',
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: tokens.space4,
                vertical: tokens.space12,
              ),
              decoration: const BoxDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ThreadPostAuthorLine(
                    key: Key('thread-floor-author-${floor.id}'),
                    author: floor.author,
                    time: floor.createdAt,
                    editedAt: floor.editedAt,
                    compact: true,
                    avatarKey: Key('thread-floor-author-avatar-${floor.id}'),
                    onFilter:
                        pending || floor.isDeleted || onFilterAuthor == null
                        ? null
                        : () => onFilterAuthor!(floor.author.id),
                    metadata: [
                      if (floor.isPinned)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const WenyouIcon(
                              WenyouIconIds.statusPinned,
                              size: 14,
                            ),
                            SizedBox(width: tokens.space4),
                            Text(
                              '置顶',
                              key: Key('thread-floor-pinned-${floor.id}'),
                            ),
                          ],
                        ),
                    ],
                    trailing: Text(
                      floor.floorNumber == null
                          ? '楼层'
                          : '#${floor.floorNumber}',
                      key: Key('thread-floor-number-${floor.id}'),
                    ),
                  ),
                  SizedBox(height: tokens.space8),
                  if (floor.isDeleted)
                    Text(
                      '该楼层已删除。',
                      style: Theme.of(context).textTheme.wenyouCompactBody
                          .copyWith(color: tokens.mutedText),
                    )
                  else
                    StickerPostMarkdown(
                      enableTextFonts: true,
                      postId: floor.id,
                      bodyFontSize: ref.watch(threadBodyFontSizeProvider),
                      postVersion: floor.version,
                      galleryTarget: galleryTarget,
                      data: floor.body.markdown,
                      mediaDisplays: floor.body.mediaDisplays,
                      mediaAudios: floor.body.mediaAudios,
                      mentionLabels: floor.body.mentionLabels,
                      diceLabels: threadDiceLabels(floor.body.diceRolls),
                      diceSemantics: threadDiceSemantics(floor.body.diceRolls),
                      diceDetails: threadDiceDetails(floor.body.diceRolls),
                      onInternalLink: (uri) =>
                          _showInternalLinkNotice(context, uri),
                      onTapText: pending ? null : onReply,
                      onLongPressNonText: handle.open,
                    ),
                  if (floor.replyCount > 0) ...[
                    SizedBox(height: tokens.space8),
                    _FloorInlineReplyPreview(
                      floorId: floor.id,
                      replies: floor.replies,
                      replyCount: floor.replyCount,
                      pending: pending,
                      onReply: onReplyToReply,
                      onFilterAuthor: onFilterAuthor,
                      onOriginal: onOriginal,
                      onDiscussion: onDiscussion,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleAction(
    PostCardAction action,
    BuildContext context,
    WidgetRef ref,
  ) async {
    switch (action) {
      case PostCardAction.copyText:
        await copyPostCardContent(
          context,
          '内容已复制',
          write: () => ref.read(readerMarkdownClipboardWriterProvider)(
            markdown: floor.body.markdown,
            diceLabels: threadDiceLabels(floor.body.diceRolls),
            mentionLabels: floor.body.mentionLabels,
            scope: ref.read(sessionScopeProvider),
          ),
        );
      case PostCardAction.copyLink:
        await copyPostCardLink(context, _publicLink(), '楼层链接已复制');
      case PostCardAction.togglePin:
        onTogglePin();
      case PostCardAction.edit:
        onEdit();
      case PostCardAction.delete:
        onDelete();
      case PostCardAction.report:
        if (reportReturnTo == null) return;
        await showWenyouReportFlow(
          context: context,
          ref: ref,
          target: ReportTarget.post(floor.id),
          targetLabel: '这个楼层',
          returnTo: reportReturnTo!,
        );
    }
  }

  String _publicLink() => Uri.parse(
    'https://wenyou.site',
  ).resolve('/threads/$threadId?post=${floor.id}').toString();
}

class _FloorInlineReplyPreview extends StatelessWidget {
  const _FloorInlineReplyPreview({
    required this.onFilterAuthor,
    required this.onOriginal,
    required this.floorId,
    required this.replies,
    required this.replyCount,
    required this.pending,
    required this.onReply,
    required this.onDiscussion,
  });

  static const _previewLimit = 3;

  final String floorId;
  final List<ThreadReplyModel> replies;
  final ValueChanged<String>? onFilterAuthor;
  final ValueChanged<String>? onOriginal;
  final int replyCount;
  final bool pending;
  final ValueChanged<ThreadReplyModel> onReply;
  final VoidCallback onDiscussion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final visibleReplies = replies.take(_previewLimit).toList(growable: false);
    final replyCards = <Widget>[
      for (var index = 0; index < visibleReplies.length; index++) ...[
        _FloorInlineReplyCard(
          floorId: floorId,
          reply: visibleReplies[index],
          onFilterAuthor: onFilterAuthor,
          onOriginal: onOriginal,
          enabled: !pending && !visibleReplies[index].isDeleted,
          onReply: () => onReply(visibleReplies[index]),
        ),
      ],
    ];
    return WenyouDiscussionReplyGroup(
      key: Key('thread-floor-reply-preview-$floorId'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...replyCards,
          if (replyCards.isNotEmpty) SizedBox(height: tokens.space4),
          Align(
            alignment: Alignment.centerLeft,
            child: WenyouOverflowAction(
              key: Key('thread-floor-reply-preview-expand-$floorId'),
              label: '展开楼中楼（$replyCount 条）',
              icon: WenyouIconIds.navigationNext,
              backgroundColor: tokens.panel,
              appearance: WenyouOverflowActionAppearance.quiet,
              onPressed: pending ? null : onDiscussion,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloorInlineReplyCard extends ConsumerWidget {
  const _FloorInlineReplyCard({
    required this.onFilterAuthor,
    required this.onOriginal,
    required this.floorId,
    required this.reply,
    required this.enabled,
    required this.onReply,
  });

  final String floorId;
  final ThreadReplyModel reply;
  final ValueChanged<String>? onFilterAuthor;
  final ValueChanged<String>? onOriginal;
  final bool enabled;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final bookmark = reply.isDeleted
        ? null
        : ref
              .watch(postBookmarkActionBuilderProvider)
              ?.call(context, ref, reply.id, isReply: true);
    final author = ThreadPostAuthorLine(
      author: reply.author,
      time: reply.createdAt,
      editedAt: reply.editedAt,
      compact: true,
      avatarKey: Key('thread-floor-reply-author-avatar-${reply.id}'),
      onFilter: !enabled || onFilterAuthor == null
          ? null
          : () => onFilterAuthor!(reply.author.id),
    );
    return WenyouDiscussionReplyCard(
      key: Key('thread-floor-reply-$floorId-${reply.id}'),
      semanticsLabel: '${reply.author.displayName} 的楼中楼回复',
      enabled: enabled,
      onTap: onReply,
      onLongPress: bookmark,
      tapHint: bookmark == null ? '点击回复这条回复' : '点击回复，长按收藏这条回复',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (enabled &&
              reply.replyToUsername != null &&
              reply.replyToPostId != null &&
              onOriginal != null)
            ReplyAuthorRow(
              header: author,
              name: reply.replyToUsername!,
              number: reply.replyNumber,
              onPressed: () => onOriginal!(reply.replyToPostId!),
            )
          else ...[
            author,
            if (reply.replyToUsername case final username?) ...[
              SizedBox(height: tokens.space4),
              ReplyReference(name: username),
            ],
          ],
          SizedBox(height: tokens.space8),
          if (reply.isDeleted)
            Text(
              '该回复已删除。',
              style: Theme.of(
                context,
              ).textTheme.wenyouCompactBody.copyWith(color: tokens.mutedText),
            )
          else
            StickerPostMarkdown(
              postId: reply.id,
              enableTextFonts: false,
              postVersion: reply.version,
              galleryTarget: ReadingGalleryTarget(
                scope: ReadingGalleryScope.postReplies,
                scopeId: floorId,
              ),
              data: reply.body.markdown,
              mediaDisplays: reply.body.mediaDisplays,
              mediaAudios: reply.body.mediaAudios,
              mentionLabels: reply.body.mentionLabels,
              diceLabels: threadDiceLabels(reply.body.diceRolls),
              diceSemantics: threadDiceSemantics(reply.body.diceRolls),
              diceDetails: threadDiceDetails(reply.body.diceRolls),
              onInternalLink: (uri) => _showInternalLinkNotice(context, uri),
              onTapText: enabled ? onReply : null,
              onLongPressNonText: bookmark,
              bodyFontSize: ref.watch(threadBodyFontSizeProvider),
              bodyHeight: 1.8,
            ),
        ],
      ),
    );
  }
}

class ThreadFloorsFooter extends StatelessWidget {
  const ThreadFloorsFooter({
    required this.state,
    required this.onLoadMore,
    super.key,
  });

  final ThreadDetailState state;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    if (state.isLoadingFloors || state.floors.isEmpty) {
      return const SizedBox.shrink();
    }
    final paginationFailure =
        state.retryAction == ThreadDetailRetryAction.loadMore
        ? state.transientFailure
        : null;
    if (state.hasMore &&
        state.transientFailure != null &&
        paginationFailure == null) {
      return const SizedBox.shrink();
    }
    return WenyouPaginationFooter(
      key: state.hasMore && paginationFailure == null
          ? const Key('thread-floors-loading-more')
          : null,
      hasMore: state.hasMore,
      isLoading: state.hasMore && paginationFailure == null,
      failure: paginationFailure,
      onLoadMore: onLoadMore,
      retryKey: const Key('thread-detail-transient-retry'),
      loadingLabel: '正在加载楼层',
      endLabel: '已经读完这个子贴的全部楼层',
    );
  }
}

PostComposerTarget threadDetailBodyTarget(
  ThreadDetailModel detail,
  ThreadSubthreadModel subthread,
) {
  final body = subthread.body;
  return (
    kind: PostComposerKind.upsertBody,
    threadId: detail.id,
    subthreadId: subthread.id,
    postId: body?.postId,
    parentPostId: null,
    replyToPostId: null,
    version: body?.version,
    initialContent: body?.markdown ?? '',
    label: body == null ? '添加子贴正文' : '编辑子贴正文',
  );
}

ReplyDestination? threadReplyDestination(
  PostComposerTarget target,
  List<ThreadFloorModel> floors,
) {
  if (target.kind != PostComposerKind.createReply) return null;
  final floor = floors
      .where((item) => item.id == target.parentPostId)
      .firstOrNull;
  if (floor == null || floor.isDeleted) return null;
  if (target.replyToPostId == floor.id) {
    return (
      floor: floor.floorNumber,
      reply: null,
      name: floor.author.displayName,
      avatarUrl: floor.author.displayAvatarUrl,
    );
  }
  final reply = floor.replies
      .where((r) => r.id == target.replyToPostId)
      .firstOrNull;
  if (reply == null || reply.isDeleted) return null;
  return (
    floor: floor.floorNumber,
    reply: reply.replyNumber,
    name: reply.author.displayName,
    avatarUrl: reply.author.displayAvatarUrl,
  );
}

PostComposerTarget threadDetailReplyFloorTarget(
  ThreadDetailModel detail,
  ThreadSubthreadModel subthread,
  ThreadFloorModel floor,
) {
  return (
    kind: PostComposerKind.createReply,
    threadId: detail.id,
    subthreadId: subthread.id,
    postId: null,
    parentPostId: floor.id,
    replyToPostId: floor.id,
    version: null,
    initialContent: '',
    label: '回复 @${floor.author.displayName}',
  );
}

PostComposerTarget threadDetailReplyInlineTarget(
  ThreadDetailModel detail,
  ThreadSubthreadModel subthread,
  ThreadFloorModel floor,
  ThreadReplyModel reply,
) {
  return (
    kind: PostComposerKind.createReply,
    threadId: detail.id,
    subthreadId: subthread.id,
    postId: null,
    parentPostId: floor.id,
    replyToPostId: reply.id,
    version: null,
    initialContent: '',
    label: '回复 @${reply.author.displayName}',
  );
}

PostComposerTarget threadDetailFloorTarget(
  ThreadDetailModel detail,
  ThreadSubthreadModel subthread,
) {
  return (
    kind: PostComposerKind.createFloor,
    threadId: detail.id,
    subthreadId: subthread.id,
    postId: null,
    parentPostId: null,
    replyToPostId: null,
    version: null,
    initialContent: '',
    label: '发表楼层',
  );
}

PostComposerTarget threadDetailEditFloorTarget(
  ThreadDetailModel detail,
  ThreadSubthreadModel subthread,
  ThreadFloorModel floor,
) {
  return (
    kind: PostComposerKind.editPost,
    threadId: detail.id,
    subthreadId: subthread.id,
    postId: floor.id,
    parentPostId: null,
    replyToPostId: null,
    version: floor.version,
    initialContent: floor.body.markdown,
    label: '编辑 #${floor.floorNumber ?? '-'} 楼',
  );
}

void _showInternalLinkNotice(BuildContext context, Uri uri) {
  openThreadReadingLink(context, uri);
}
