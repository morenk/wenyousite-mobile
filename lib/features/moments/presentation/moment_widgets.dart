import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/content_image_viewer_page.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_author_header.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_cached_image.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_image_viewer_page.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_interaction_toggle.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/media/reading_gallery.dart';
import 'package:wenyousite_mobile/features/moments/domain/moment_models.dart';
import 'package:wenyousite_mobile/features/moments/presentation/moment_playback_image.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/stickers/domain/sticker_models.dart';

class MomentCardTile extends StatelessWidget {
  const MomentCardTile({
    required this.moment,
    this.searchQuery,
    required this.onTap,
    this.onAuthorTap,
    this.onLike,
    this.onBookmark,
    this.pendingAction,
    super.key,
  });

  final String? searchQuery;
  final MomentCard moment;
  final VoidCallback onTap;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLike;
  final VoidCallback? onBookmark;
  final MomentInteractionAction? pendingAction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return WenyouPanel(
      padding: EdgeInsets.zero,
      contentCard: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WenyouCardButton(
            key: Key('moment-open-${moment.id}'),
            onTap: onTap,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(tokens.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(tokens.radiusCard),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: moment.coverType == MomentCoverType.image
                        ? MomentCoverImage(media: moment.coverMedia!)
                        : MomentTextCover(
                            theme: moment.textCoverTheme,
                            title: moment.title,
                            searchQuery: searchQuery,
                          ),
                  ),
                ),
                if (moment.coverType == MomentCoverType.image ||
                    moment.contentExcerpt.isNotEmpty)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      tokens.space16,
                      tokens.space16,
                      tokens.space16,
                      tokens.space12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (moment.coverType == MomentCoverType.image)
                          wenyouSearchText(
                            moment.title,
                            query: searchQuery,
                            maxLines: 2,
                            style: Theme.of(context).textTheme.wenyouListTitle,
                          ),
                        if (moment.contentExcerpt.isNotEmpty) ...[
                          if (moment.coverType == MomentCoverType.image)
                            SizedBox(height: tokens.space8),
                          wenyouSearchText(
                            moment.contentExcerpt,
                            query: searchQuery,
                            maxLines: 3,
                            style: Theme.of(
                              context,
                            ).textTheme.wenyouCompactBody,
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.space12,
              0,
              tokens.space8,
              tokens.space8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: MomentAuthorLine(
                    author: moment.author,
                    createdAt: moment.createdAt,
                    onTap: onAuthorTap,
                  ),
                ),
                _MomentCountAction(
                  key: Key('moment-like-${moment.id}'),
                  icon: moment.viewerLiked
                      ? WenyouIconIds.actionLike
                      : WenyouIconIds.actionLike,
                  label: formatWenyouCompactCount(moment.likeCount),
                  semanticValue: '${moment.likeCount}',
                  selected: moment.viewerLiked,
                  kind: WenyouInteractionKind.like,
                  pending: pendingAction == MomentInteractionAction.like,
                  onPressed: pendingAction == null ? onLike : null,
                  interactive: onLike != null,
                  tooltip: moment.viewerLiked ? '取消点赞' : '点赞',
                ),
                _MomentCountAction(
                  icon: WenyouIconIds.metricComments,
                  label: formatWenyouCompactCount(moment.commentCount),
                  semanticValue: '${moment.commentCount}',
                  onPressed: onTap,
                  tooltip: '查看评论',
                ),
                WenyouInteractionToggle(
                  key: Key('moment-bookmark-${moment.id}'),
                  kind: WenyouInteractionKind.bookmark,
                  selected: moment.viewerBookmarked,
                  pending: pendingAction == MomentInteractionAction.bookmark,
                  onPressed: pendingAction == null ? onBookmark : null,
                  interactive: onBookmark != null,
                  semanticLabel: moment.viewerBookmarked ? '取消收藏' : '收藏',
                  padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class MomentTextCover extends StatelessWidget {
  const MomentTextCover({
    required this.theme,
    required this.title,
    this.searchQuery,
    super.key,
  });
  final String? searchQuery;

  final MomentTextCoverTheme theme;
  final String title;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final (background, foreground) = switch (theme) {
      MomentTextCoverTheme.rose => (
        tokens.accentedBackground,
        tokens.onAccentedBackground,
      ),
      MomentTextCoverTheme.lilac => (tokens.infoSoft, tokens.info),
      MomentTextCoverTheme.mint => (tokens.successSoft, tokens.success),
      MomentTextCoverTheme.amber => (tokens.warningSoft, tokens.warning),
    };
    final style = Theme.of(
      context,
    ).textTheme.wenyouPageTitle.copyWith(color: foreground);
    final em = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final lineHeight = (em * (style.height ?? 1)).ceilToDouble();
    return ColoredBox(
      color: background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 文字封面沿用图片比例。先让出留白，再按完整行数省略，避免放大字号后只画出半行。
          final defaultInset = ((constraints.maxWidth - 3 * em) / 2)
              .clamp(tokens.space4, tokens.space24)
              .toDouble();
          final vertical =
              constraints.maxHeight >= 3 * lineHeight + 2 * tokens.space24
              ? tokens.space24
              : tokens.space8;
          final lines = constraints.hasBoundedHeight
              ? ((constraints.maxHeight - 2 * vertical) / lineHeight)
                    .floor()
                    .clamp(1, 3)
              : 3;
          // 纯文字卡片按照实际字宽均衡短标题的两三行，避免独字悬空。保留手动换行、搜索高亮与字号缩放。
          var horizontal = defaultInset;
          var titleStyle = style;
          if (title.isNotEmpty && !title.contains('\n') && lines > 1) {
            final available = constraints.maxWidth - 2 * defaultInset;
            final direction = Directionality.of(context);
            final scale = MediaQuery.textScalerOf(context);
            final textWidth = TextPainter.computeWidth(
              text: TextSpan(text: title, style: style),
              textDirection: direction,
              textScaler: scale,
            );
            if (textWidth > available * lines && scale.scale(16) <= 20) {
              titleStyle = Theme.of(
                context,
              ).textTheme.wenyouListTitle.copyWith(color: foreground);
            }
            final painter = TextPainter(
              text: TextSpan(text: title, style: titleStyle),
              textDirection: direction,
              textScaler: scale,
              maxLines: lines,
            )..layout(maxWidth: available);
            final metrics = painter.computeLineMetrics();
            if (!painter.didExceedMaxLines &&
                metrics.length > 1 &&
                metrics.last.width < metrics.first.width * .67) {
              final count = metrics.length;
              final target =
                  metrics.fold<double>(0, (sum, line) => sum + line.width) /
                  count;
              for (
                var width = target.ceilToDouble();
                width < available;
                width += em / 3
              ) {
                painter.layout(maxWidth: width);
                if (!painter.didExceedMaxLines &&
                    painter.computeLineMetrics().length == count) {
                  horizontal = (constraints.maxWidth - width) / 2;
                  break;
                }
              }
            }
            painter.dispose();
          }
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontal,
              vertical: vertical,
            ),
            child: Center(
              child: wenyouSearchText(
                title,
                query: searchQuery,
                maxLines: lines,
                textAlign: TextAlign.center,
                style: titleStyle,
              ),
            ),
          );
        },
      ),
    );
  }
}

class MomentAuthorLine extends StatelessWidget {
  const MomentAuthorLine({
    required this.author,
    this.createdAt,
    this.onTap,
    this.avatarOnlyTap = false,
    this.avatarKey,
    super.key,
  });

  final MomentAuthor author;
  final DateTime? createdAt;
  final VoidCallback? onTap;
  final bool avatarOnlyTap;
  final Key? avatarKey;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final avatar = onTap != null && avatarOnlyTap
        ? WenyouAvatarButton(
            key: avatarKey,
            username: author.username,
            avatarUrl: author.avatarUrl,
            visualSize: 32,
            onTap: onTap!,
          )
        : MomentAvatar(key: avatarKey, author: author, size: 32);
    final content = WenyouAuthorHeader(
      avatar: avatar,
      name: author.username,
      level: author.level,
      metadata: [
        if (createdAt != null)
          WenyouTimeText(
            value: createdAt!,
            semanticsPrefix: '发布时间：',
            style: Theme.of(
              context,
            ).textTheme.wenyouUtilityCaption.copyWith(color: tokens.mutedText),
          ),
      ],
    );
    if (onTap == null || avatarOnlyTap) return content;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: tokens.space4),
          child: content,
        ),
      ),
    );
  }
}

class MomentAvatar extends StatelessWidget {
  const MomentAvatar({required this.author, this.size = 40, super.key});

  final MomentAuthor author;
  final double size;

  @override
  Widget build(BuildContext context) {
    return WenyouAvatar(
      username: author.username,
      avatarUrl: author.avatarUrl,
      size: size,
    );
  }
}

class MomentGallery extends ConsumerStatefulWidget {
  const MomentGallery({
    required this.momentId,
    required this.images,
    this.version = 1,
    this.coverMedia,
    super.key,
  });

  final String momentId;
  final List<MomentMedia> images;
  final int version;
  final MomentMedia? coverMedia;

  @override
  ConsumerState<MomentGallery> createState() => _MomentGalleryState();
}

class _MomentGalleryState extends ConsumerState<MomentGallery> {
  static const _minimumAspectRatio = 3 / 4;
  static const _maximumAspectRatio = 16 / 10;
  static const _maximumStageHeight = 672.0;

  late final PageController _pageController;
  var _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didUpdateWidget(covariant MomentGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    String? currentImageId;
    if (_index < oldWidget.images.length) {
      currentImageId = oldWidget.images[_index].id;
    }
    final updatedIndex = currentImageId == null
        ? 0
        : widget.images.indexWhere((image) => image.id == currentImageId);
    final nextIndex = updatedIndex < 0 ? 0 : updatedIndex;
    if (_index == nextIndex) return;
    _index = nextIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pageController.hasClients) {
        _pageController.jumpToPage(_index);
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final stickersEnabled = ref.watch(stickersEnabledProvider);
    if (images.isEmpty) return const SizedBox.shrink();
    final tokens = context.wenyouTokens;
    final ratio =
        (widget.coverMedia?.aspectRatio ?? images.first.aspectRatio ?? 1)
            .clamp(_minimumAspectRatio, _maximumAspectRatio)
            .toDouble();
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = MediaQuery.sizeOf(context).height * 0.72;
        final maximumHeight = math.min(viewportHeight, _maximumStageHeight);
        final stageHeight = math.min(
          constraints.maxWidth / ratio,
          maximumHeight,
        );
        return Semantics(
          container: true,
          label: images.length == 1
              ? '动态图片，共 1 张'
              : '动态图片轮播，共 ${images.length} 张，左右滑动切换',
          child: SizedBox(
            key: const Key('moment-detail-gallery'),
            width: double.infinity,
            height: stageHeight,
            child: Material(
              color: tokens.softPanel,
              borderRadius: BorderRadius.circular(tokens.radiusCompact),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                button: true,
                label: '查看第 ${_index + 1} 张动态图片，共 ${images.length} 张',
                child: GestureDetector(
                  key: const Key('moment-detail-image'),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: () => openReadingImageGallery(
                    context,
                    target: ReadingGalleryTarget(
                      scope: ReadingGalleryScope.moment,
                      scopeId: widget.momentId,
                    ),
                    sourceId: widget.momentId,
                    version: widget.version,
                    imageIndex: _index,
                    url: images[_index].url,
                    display: images[_index].display,
                    onCollect: !stickersEnabled
                        ? null
                        : (image) => ref
                              .read(
                                stickerCollectionControllerProvider.notifier,
                              )
                              .importSourceForFeedback(
                                StickerMomentImageSource(
                                  momentId: image.sourceId,
                                  mediaId: image.mediaId!,
                                ),
                              ),
                    initialImages: [
                      for (var index = 0; index < images.length; index++)
                        ReadingGalleryImage(
                          id: images[index].id,
                          sourceId: widget.momentId,
                          sourceVersion: widget.version,
                          imageIndex: index,
                          imageCount: images.length,
                          url: images[index].url,
                          display: images[index].display,
                          mediaId: images[index].id,
                          animated: images[index].isAnimated,
                          previewUrls: images[index].playbackPreviewUrls,
                          momentId: widget.momentId,
                        ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        key: const Key('moment-detail-carousel'),
                        controller: _pageController,
                        physics: images.length == 1
                            ? const NeverScrollableScrollPhysics()
                            : const PageScrollPhysics(),
                        onPageChanged: (index) =>
                            setState(() => _index = index),
                        itemCount: images.length,
                        itemBuilder: (context, index) => _MomentGalleryPage(
                          image: images[index],
                          index: index,
                          imageCount: images.length,
                          allowPlayback: index == _index,
                        ),
                      ),
                      if (images.length > 1)
                        Positioned(
                          right: tokens.space8,
                          bottom: tokens.space8,
                          child: IgnorePointer(
                            child: Semantics(
                              liveRegion: true,
                              label: '第 ${_index + 1} 张，共 ${images.length} 张',
                              excludeSemantics: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: tokens.text.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(
                                    tokens.radiusPill,
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: tokens.space8,
                                    vertical: tokens.space4,
                                  ),
                                  child: Text(
                                    '${_index + 1} / ${images.length}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .wenyouUtilityCaption
                                        .copyWith(
                                          color: tokens.background,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MomentGalleryPage extends StatelessWidget {
  const _MomentGalleryPage({
    required this.image,
    required this.index,
    required this.imageCount,
    required this.allowPlayback,
  });

  final MomentMedia image;
  final int index;
  final int imageCount;
  final bool allowPlayback;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: Key('moment-image-$index'),
      image: true,
      label: '第 ${index + 1} 张动态图片，共 $imageCount 张',
      child: MomentPlaybackImage(
        key: Key('moment-content-image-$index'),
        previewUrls: image.playbackPreviewUrls,
        animationUrl: image.isAnimated ? image.playbackUrl : null,
        allowPlayback: allowPlayback,
        semanticLabel: '第 ${index + 1} 张图片',
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
      ),
    );
  }
}

Future<void> openMomentGallery(
  BuildContext context,
  List<MomentMedia> images,
  int initialIndex, {
  Future<String> Function(WenyouImageViewerItem item)? onAddToStickers,
}) {
  final bucket = PageStorage.maybeOf(context);
  Widget buildViewer(BuildContext context) => ContentImageViewerPage(
    items: [
      for (final image in images)
        WenyouImageViewerItem(
          id: image.id,
          url: image.url,
          display: image.display,
          fallbackUrls: (image.isAnimated ? <String>[] : image.contentUrls)
              .where((url) => url != image.url)
              .toList(growable: false),
          semanticLabel: '动态图片',
        ),
    ],
    initialIndex: initialIndex,
    imageBuilder: (context, index, current) {
      final image = images[index];
      return image.isAnimated
          ? MomentPlaybackImage(
              previewUrls: image.playbackPreviewUrls,
              animationUrl: image.playbackUrl,
              allowPlayback: current,
              foregroundColor: context.wenyouTokens.onImageViewerBackground,
              width: double.infinity,
              height: double.infinity,
            )
          : null;
    },
    closeKey: const Key('moment-gallery-close'),
    onAddToStickers: onAddToStickers,
  );
  return pushWenyouFullscreenPage<void>(
    context: context,
    builder: (context) => bucket == null
        ? buildViewer(context)
        : PageStorage(bucket: bucket, child: buildViewer(context)),
  );
}

class MomentCoverImage extends StatelessWidget {
  const MomentCoverImage({required this.media, super.key});

  final MomentMedia media;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final urls = media.staticFeedUrls;
    if (urls.isEmpty) {
      return ColoredBox(
        color: tokens.softPanel,
        child: const Center(
          child: WenyouIcon(WenyouIconIds.statusImageUnavailable),
        ),
      );
    }
    return WenyouCachedImage(
      imageUrl: urls.first,
      fallbackImageUrls: urls.skip(1).toList(growable: false),
      fit: BoxFit.cover,
      cacheWidth: 320,
      placeholder: (_, _) => ColoredBox(
        color: tokens.softPanel,
        child: const Center(
          child: WenyouCircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (_, _, _) => ColoredBox(
        color: tokens.softPanel,
        child: WenyouIcon(
          WenyouIconIds.statusImageUnavailable,
          color: tokens.mutedText,
        ),
      ),
    );
  }
}

class _MomentCountAction extends StatelessWidget {
  const _MomentCountAction({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.semanticValue,
    this.selected = false,
    this.kind,
    this.pending = false,
    this.onPressed,
    this.interactive = true,
    super.key,
  });

  final String icon;
  final String label;
  final String tooltip;
  final String? semanticValue;
  final bool selected;
  final WenyouInteractionKind? kind;
  final bool pending;
  final VoidCallback? onPressed;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    if (kind case final interactionKind?) {
      return WenyouInteractionToggle(
        kind: interactionKind,
        selected: selected,
        pending: pending,
        onPressed: onPressed,
        interactive: interactive,
        semanticLabel: '$tooltip，${semanticValue ?? label}',
        supporting: Text(
          label,
          style: Theme.of(context).textTheme.wenyouUtilityCaption,
        ),
      );
    }
    return Semantics(
      button: true,
      label: '$tooltip，${semanticValue ?? label}',
      child: TextButton.icon(
        onPressed: onPressed,
        icon: WenyouIcon(icon, size: 20, color: selected ? tokens.focus : null),
        label: Text(
          label,
          style: Theme.of(context).textTheme.wenyouUtilityLabel,
        ),
        style: TextButton.styleFrom(
          minimumSize: Size(
            tokens.minimumTouchTarget,
            tokens.minimumTouchTarget,
          ),
          padding: EdgeInsets.symmetric(horizontal: tokens.space8),
        ),
      ),
    );
  }
}
