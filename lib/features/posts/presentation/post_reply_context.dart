import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';
import 'package:wenyousite_mobile/features/media/reading_gallery.dart';
import 'package:wenyousite_mobile/features/posts/application/post_repository_ports.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/posts/presentation/post_reading_body.dart';

/// 仅本次打开可见。回复目标不进入草稿键、重试载荷或发表身份选择。
typedef ReplyDestination = ({
  int? floor,
  int? reply,
  String name,
  String? avatarUrl,
});

ReplyDestination? discussionReplyDestination(
  PostComposerTarget target,
  PostItem? root,
  List<PostItem> replies,
) {
  if (target.kind != PostComposerKind.createReply ||
      root == null ||
      root.id != target.parentPostId ||
      root.threadId != target.threadId ||
      root.subthreadId != target.subthreadId ||
      root.isDeleted) {
    return null;
  }
  final item = root.id == target.replyToPostId
      ? root
      : replies
            .where(
              (r) => r.id == target.replyToPostId && r.parentPostId == root.id,
            )
            .firstOrNull;
  if (item == null || item.isDeleted) return null;
  return (
    floor: root.floorNumber,
    reply: item.replyNumber,
    name: item.author.displayName,
    avatarUrl: item.author.displayAvatarUrl,
  );
}

class PostReplyContext extends InheritedWidget {
  const PostReplyContext({
    required this.destination,
    required this.viewer,
    required super.child,
    super.key,
  });
  final ReplyDestination? destination;
  final ViewerScope viewer;

  static PostReplyContext? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PostReplyContext>();

  @override
  bool updateShouldNotify(PostReplyContext oldWidget) =>
      oldWidget.destination != destination || oldWidget.viewer != viewer;
}

class ReplyTargetTitle extends ConsumerWidget {
  const ReplyTargetTitle({
    required this.target,
    required this.destination,
    required this.focusNode,
    super.key,
  });
  final PostComposerTarget target;
  final ReplyDestination destination;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final typography = Theme.of(context).textTheme;
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;
    final viewer = PostReplyContext.of(context)!.viewer;
    if (ref.watch(viewerScopeProvider) != viewer) {
      return const Text('回复');
    }
    final label = [
      if (destination.floor case final floor?) '#$floor 楼',
      if (destination.reply case final reply?) '回复 #$reply',
    ].join(' · ');
    return TextFieldTapRegion(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
        child: Row(
          children: [
            // 放大文字时优先给回复目标、楼号和查看原文留足空间。
            if (!large) ...[
              ExcludeSemantics(
                child: WenyouAvatar(
                  username: destination.name,
                  avatarUrl: destination.avatarUrl,
                  size: 28,
                ),
              ),
              SizedBox(width: tokens.space8),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    target.label,
                    maxLines: large ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: typography.wenyouCompactTitle,
                  ),
                  if (label.isNotEmpty)
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.wenyouUtilityCaption.copyWith(
                        color: tokens.mutedText,
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(width: tokens.space4),
            OutlinedButton(
              key: const Key('post-reply-target'),
              onPressed: () async {
                final restoreFocus = focusNode.hasFocus;
                await showWenyouSheet<void>(
                  context: context,
                  builder: (context) =>
                      _OriginalPost(target: target, viewer: viewer),
                );
                if (context.mounted &&
                    restoreFocus &&
                    ref.read(viewerScopeProvider) == viewer &&
                    focusNode.canRequestFocus) {
                  focusNode.requestFocus();
                }
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: tokens.accentedBackground,
                foregroundColor: tokens.onAccentedBackground,
                side: BorderSide(
                  color: tokens.brandForeground.withValues(alpha: .45),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(tokens.radiusControl),
                ),
                padding: EdgeInsets.symmetric(horizontal: tokens.space8),
                minimumSize: Size(tokens.minimumTouchTarget, tokens.space32),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: large
                      ? MediaQuery.textScalerOf(context).scale(14) * 2 +
                            tokens.space4
                      : double.infinity,
                ),
                child: const Text('查看原文', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OriginalPost extends ConsumerStatefulWidget {
  const _OriginalPost({required this.target, required this.viewer});
  final PostComposerTarget target;
  final ViewerScope viewer;
  @override
  ConsumerState<_OriginalPost> createState() => _OriginalPostState();
}

class _OriginalPostState extends ConsumerState<_OriginalPost> {
  late Future<PostItem?> _request = _load();

  Future<PostItem?> _load() async {
    final target = widget.target;
    final id = target.replyToPostId;
    final parent = target.parentPostId;
    if (id == null || parent == null) return null;
    try {
      final post = await ref.read(postRepositoryProvider).fetchPost(id);
      if (post.id != id ||
          post.threadId != target.threadId ||
          post.subthreadId != target.subthreadId ||
          post.isDeleted ||
          post.isBody ||
          post.parentPostId != (id == parent ? null : parent)) {
        return null;
      }
      return post;
    } on ApiFailure catch (error) {
      if (const {401, 403, 404, 410}.contains(error.httpStatus) ||
          const {
            FailureReason.notFound,
            FailureReason.permissionDenied,
            FailureReason.sessionInvalid,
            FailureReason.unauthenticated,
          }.contains(error.reason)) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed = ref.watch(viewerScopeProvider) == widget.viewer;
    return WenyouSheetBody(
      title: '原文',
      slivers: [
        SliverToBoxAdapter(
          child: !allowed
              ? const Text('原文已不可见')
              : FutureBuilder<PostItem?>(
                  future: _request,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const WenyouLinearProgressIndicator();
                    }
                    if (snapshot.hasError) {
                      return TextButton(
                        onPressed: () {
                          final request = _load();
                          setState(() {
                            _request = request;
                          });
                        },
                        child: const Text('加载失败，重试'),
                      );
                    }
                    final post = snapshot.data;
                    if (post == null) return const Text('原文已不可见');
                    return PostReadingBody(
                      post: post,
                      enableTextFonts: true,
                      galleryTarget: ReadingGalleryTarget(
                        scope: post.parentPostId == null
                            ? ReadingGalleryScope.subthread
                            : ReadingGalleryScope.postReplies,
                        scopeId: post.parentPostId ?? post.subthreadId,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
