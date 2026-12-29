import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_level_badge.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_tag_link.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/features/thread_feed/presentation/thread_feed_cover.dart';
import 'package:wenyousite_mobile/features/thread_feed/thread_feed_models.dart';

const _threadAuthorAvatarSize = 32.0;

class ThreadFeedCard extends StatelessWidget {
  const ThreadFeedCard({
    required this.thread,
    required this.category,
    required this.onTap,
    this.onTagTap,
    this.trailing,
    this.dense = false,
    super.key,
  });

  final ThreadFeedCardModel thread;
  final ThreadCategoryPresentation? category;
  final VoidCallback onTap;
  final ValueChanged<ThreadFeedTag>? onTagTap;
  final Widget? trailing;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final inset = MediaQuery.sizeOf(context).width <= 400
        ? tokens.space12
        : tokens.space16;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: '打开主题：${thread.title}，作者 ${thread.ownerName}',
      onTap: onTap,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusCard),
          side: BorderSide(color: tokens.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: WenyouCardButton(
          onTap: onTap,
          excludeFromSemantics: true,
          child: Padding(
            key: Key('home-thread-card-${thread.id}'),
            padding: EdgeInsets.fromLTRB(
              inset,
              inset,
              inset,
              dense ? tokens.space4 : inset,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (trailing case final action?)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _title(context)),
                      SizedBox(width: tokens.space8),
                      action,
                    ],
                  )
                else
                  _title(context),
                SizedBox(height: dense ? tokens.space12 : tokens.space8),
                _ThreadHeader(thread: thread, category: category, dense: dense),
                if (thread.coverImageUrls.isNotEmpty ||
                    thread.coverMedia != null) ...[
                  SizedBox(height: dense ? tokens.space12 : tokens.space8),
                  ThreadFeedCover(
                    key: Key('home-thread-cover-${thread.id}'),
                    posterUrl: thread.coverMedia?.staticUrl,
                    animationUrl: thread.coverMedia?.animationUrl,
                    hasVerifiedDisplay: thread.coverMedia?.display != null,
                    previewVariants:
                        thread.coverMedia?.previewVariants ?? const [],
                  ),
                ],
                if (thread.preview != null) ...[
                  SizedBox(height: dense ? tokens.space12 : tokens.space8),
                  Text(
                    thread.preview!,
                    key: Key('home-thread-preview-${thread.id}'),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.wenyouCompactBody,
                  ),
                ],
                if (!dense) SizedBox(height: tokens.space8),
                SizedBox(
                  key: Key('home-thread-footer-${thread.id}'),
                  height: tokens.minimumTouchTarget,
                  child: _ThreadFooter(
                    thread: thread,
                    onTagTap: onTagTap,
                    dense: dense,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final style = Theme.of(context).textTheme.wenyouListTitle;
    final title = Text(
      thread.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final scaler = MediaQuery.textScalerOf(context);
    if (!dense && scaler.scale(16) <= 20) return title;
    return LayoutBuilder(
      builder: (context, constraints) {
        final em = scaler.scale(style.fontSize!);
        final width = constraints.maxWidth;
        // 只对估计有 1 至 3 字短尾的标题试排一次。混排实际能放一行或
        // 试排后会截断时保留原宽，不因均衡换行牺牲内容。
        final tail = thread.title.length * em - width;
        if (tail <= 0 || tail > 3 * em) return title;
        final limit = (thread.title.length * em * 2 / 3).ceilToDouble();
        if (limit >= width) return title;
        final painter = TextPainter(
          text: TextSpan(text: thread.title, style: style),
          textDirection: Directionality.of(context),
          locale: Localizations.maybeLocaleOf(context),
          textScaler: scaler,
          maxLines: 2,
        )..layout(maxWidth: limit);
        final fits =
            painter.maxIntrinsicWidth > width && !painter.didExceedMaxLines;
        painter.dispose();
        if (!fits) return title;
        return Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: limit),
            child: title,
          ),
        );
      },
    );
  }
}

typedef HomeThreadCard = ThreadFeedCard;

class _ThreadHeader extends StatelessWidget {
  const _ThreadHeader({
    required this.thread,
    required this.category,
    required this.dense,
  });

  final bool dense;
  final ThreadFeedCardModel thread;
  final ThreadCategoryPresentation? category;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Row(
      key: Key('home-thread-metadata-${thread.id}'),
      crossAxisAlignment: dense
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        _ThreadAuthorAvatar(
          threadId: thread.id,
          ownerName: thread.ownerName,
          avatarUrl: thread.ownerAvatarUrl,
        ),
        SizedBox(width: tokens.space8),
        Expanded(
          child: _ThreadMetadata(
            thread: thread,
            category: category,
            dense: dense,
          ),
        ),
      ],
    );
  }
}

class _ThreadContextLine extends ConsumerWidget {
  const _ThreadContextLine({required this.thread, required this.category});

  final ThreadFeedCardModel thread;
  final ThreadCategoryPresentation? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final personal = _viewerLabels(thread, ref);
    final labels = <String>[
      ?category?.label,
      thread.status.label,
      if (!thread.isPublished) '草稿',
      if (thread.isPrivate) '私密',
      if (thread.isPinned) '置顶',
      ...personal,
    ];
    return Text(
      labels.join('·'),
      key: Key('home-thread-context-${thread.id}'),
      maxLines: personal.isNotEmpty ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.wenyouCaption.copyWith(
        color: thread.status == ThreadFeedStatus.recruiting
            ? tokens.brandForeground
            : tokens.mutedText,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}

List<String> _viewerLabels(ThreadFeedCardModel thread, WidgetRef ref) {
  if ((!thread.isParticipating && !thread.isSubscribed) ||
      ref.watch(viewerScopeProvider).session.accountId == null) {
    return const [];
  }
  return [if (thread.isParticipating) '已参与', if (thread.isSubscribed) '已订阅'];
}

class _HomeStatusLine extends ConsumerWidget {
  const _HomeStatusLine({required this.thread, required this.category});

  final ThreadFeedCardModel thread;
  final ThreadCategoryPresentation? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.wenyouTokens;
    final personal = _viewerLabels(thread, ref);
    final caption = Theme.of(context).textTheme.wenyouCaption;
    final emphasis = caption.copyWith(
      color: tokens.brandForeground,
      fontWeight: FontWeight.w600,
    );
    final largeText =
        MediaQuery.textScalerOf(context).scale(caption.fontSize!) >
        caption.fontSize! * 1.5;
    final separator = TextSpan(text: largeText ? '·' : '  ·  ');
    if (personal.isNotEmpty) {
      return Wrap(
        key: Key('home-thread-context-${thread.id}'),
        spacing: tokens.space8,
        runSpacing: tokens.space4,
        children: [
          if (category?.label case final label?)
            Text(label, style: caption.copyWith(color: tokens.mutedText)),
          Text(
            thread.status.label,
            style: thread.status == ThreadFeedStatus.recruiting
                ? emphasis
                : caption.copyWith(color: tokens.mutedText),
          ),
          for (final label in personal) Text(label, style: emphasis),
          if (thread.isPinned) Text('置顶', style: emphasis),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                if (category?.label case final label?) ...[
                  TextSpan(text: label),
                  separator,
                ],
                TextSpan(
                  text: thread.status.label,
                  style: thread.status == ThreadFeedStatus.recruiting
                      ? emphasis
                      : null,
                ),
              ],
            ),
            key: Key('home-thread-context-${thread.id}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: caption.copyWith(color: tokens.mutedText),
          ),
        ),
        if (thread.isPinned) ...[
          SizedBox(width: tokens.space4),
          Text('置顶', style: emphasis),
        ],
      ],
    );
  }
}

class _ThreadMetadata extends StatelessWidget {
  const _ThreadMetadata({
    required this.thread,
    required this.category,
    required this.dense,
  });

  final bool dense;

  final ThreadFeedCardModel thread;
  final ThreadCategoryPresentation? category;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          key: Key('home-thread-identity-${thread.id}'),
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final style = Theme.of(
                    context,
                  ).textTheme.wenyouCaptionEmphasis;
                  final name = Text(
                    thread.ownerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  );
                  // 时间按实际长度占位。超大字号下剩余宽度不足以并排放下昵称和等级时改为上下排列。
                  final em = MediaQuery.textScalerOf(
                    context,
                  ).scale(style.fontSize!);
                  if (constraints.maxWidth < em * 4.5) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        name,
                        WenyouLevelBadge(
                          level: thread.ownerLevel,
                          compact: true,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Flexible(child: name),
                      SizedBox(width: tokens.space4),
                      WenyouLevelBadge(level: thread.ownerLevel),
                    ],
                  );
                },
              ),
            ),
            SizedBox(width: tokens.space12),
            WenyouTimeText(
              key: Key('home-thread-time-${thread.id}'),
              value: thread.activityAt,
              semanticsPrefix: '最近活跃时间：',
              maxLines: 1,
              style: Theme.of(context).textTheme.wenyouUtilityCaption.copyWith(
                color: tokens.mutedText,
              ),
            ),
          ],
        ),
        SizedBox(height: tokens.space4),
        // 草稿与私密状态继续使用紧凑排列，避免额外装饰挤掉可见范围。
        if (dense && thread.isPublished && !thread.isPrivate)
          _HomeStatusLine(thread: thread, category: category)
        else
          _ThreadContextLine(thread: thread, category: category),
      ],
    );
  }
}

class _ThreadAuthorAvatar extends StatelessWidget {
  const _ThreadAuthorAvatar({
    required this.threadId,
    required this.ownerName,
    required this.avatarUrl,
  });

  final String threadId;
  final String ownerName;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return WenyouAvatar(
      key: Key('home-thread-author-avatar-$threadId'),
      username: ownerName,
      avatarUrl: avatarUrl,
      size: _threadAuthorAvatarSize,
    );
  }
}

class _ThreadFooter extends StatelessWidget {
  const _ThreadFooter({
    required this.thread,
    required this.onTagTap,
    required this.dense,
  });

  final bool dense;
  final ThreadFeedCardModel thread;
  final ValueChanged<ThreadFeedTag>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Row(
      children: [
        if (thread.playerCount case final playerCount?) ...[
          _ThreadStat(
            icon: WenyouIconIds.metricPlayers,
            value: playerCount,
            label: '玩家',
          ),
          SizedBox(width: tokens.space12),
        ],
        _ThreadStat(
          icon: WenyouIconIds.metricReplies,
          value: thread.postCount,
          label: '回复',
        ),
        if (thread.tipTotal != '0') ...[
          SizedBox(width: tokens.space12),
          _ThreadTipStat(value: thread.tipTotal),
        ],
        if (thread.tags.isNotEmpty) ...[
          SizedBox(width: tokens.space8),
          Expanded(
            child: _ThreadTagSummary(
              threadId: thread.id,
              tags: thread.tags,
              dense: dense,
              onTagTap: onTagTap,
            ),
          ),
        ],
      ],
    );
  }
}

class _ThreadTagSummary extends StatelessWidget {
  const _ThreadTagSummary({
    required this.threadId,
    required this.tags,
    required this.dense,
    required this.onTagTap,
  });

  final String threadId;
  final List<ThreadFeedTag> tags;
  final bool dense;
  final ValueChanged<ThreadFeedTag>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final visibleLimit = _visibleLimit(context, constraints.maxWidth);
        final visibleTags = tags.take(visibleLimit).toList(growable: false);
        final hiddenCount = tags.length - visibleTags.length;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var index = 0; index < visibleTags.length; index++) ...[
              if (index > 0) SizedBox(width: tokens.space4),
              // 首页按内容宽度排版，只有首项可能因单个标签过长而需要省略。
              Flexible(
                flex: dense && index > 0 ? 0 : 1,
                child: WenyouTagLink(
                  key: Key(
                    'home-thread-tag-$threadId-${visibleTags[index].id}',
                  ),
                  name: visibleTags[index].name,
                  onPressed: onTagTap == null
                      ? null
                      : () => onTagTap!(visibleTags[index]),
                ),
              ),
            ],
            if (hiddenCount > 0) ...[
              SizedBox(width: tokens.space4),
              Text(
                '+$hiddenCount',
                key: Key('home-thread-tags-more-$threadId'),
                maxLines: 1,
                style: Theme.of(
                  context,
                ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
              ),
            ],
          ],
        );
      },
    );
  }

  int _visibleLimit(BuildContext context, double maxWidth) {
    final tokens = context.wenyouTokens;
    final maximum = tags.length < 3 ? tags.length : 3;
    for (var visible = maximum; visible >= 1; visible--) {
      final hiddenCount = tags.length - visible;
      var requiredWidth = 0.0;
      for (var index = 0; index < visible; index++) {
        if (index > 0) requiredWidth += tokens.space4;
        requiredWidth += WenyouTagLink.preferredWidth(
          context,
          tags[index].name,
          interactive: onTagTap != null,
        );
      }
      if (hiddenCount > 0) {
        requiredWidth += tokens.space4;
        final painter = TextPainter(
          text: TextSpan(
            text: '+$hiddenCount',
            style: Theme.of(
              context,
            ).textTheme.wenyouUtilityCaption.copyWith(color: tokens.mutedText),
          ),
          maxLines: 1,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        requiredWidth += painter.width;
      }
      if (requiredWidth <= maxWidth) return visible;
    }
    return 1;
  }
}

class _ThreadStat extends StatelessWidget {
  const _ThreadStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final String icon;
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Semantics(
      label: '$value $label',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WenyouIcon(icon, size: 16, color: tokens.mutedText),
          SizedBox(width: tokens.space4),
          Text(
            formatWenyouCompactCount(value),
            style: Theme.of(
              context,
            ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
          ),
        ],
      ),
    );
  }
}

class _ThreadTipStat extends StatelessWidget {
  const _ThreadTipStat({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Semantics(
      label: '$value L 加油',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WenyouIcon(
            WenyouIconIds.metricTips,
            size: 16,
            color: tokens.brandForeground,
          ),
          SizedBox(width: tokens.space4),
          Text(
            value,
            style: Theme.of(context).textTheme.wenyouCaption.copyWith(
              color: tokens.brandForeground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
