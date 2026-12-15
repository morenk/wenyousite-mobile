import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_tag_link.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_subthread_navigator.dart';

class ThreadDetailOverview extends StatelessWidget {
  const ThreadDetailOverview({
    required this.detail,
    required this.onTagPressed,
    super.key,
  });

  final ThreadDetailModel detail;
  final ValueChanged<ThreadTagModel> onTagPressed;

  // 只有两段都能完整呈现时才在标题分隔符处断行，不修改原始标题。
  Widget _title(BuildContext context, double available) {
    final theme = Theme.of(context).textTheme;
    final style = theme.wenyouDetailTitle.copyWith(fontWeight: FontWeight.w600);
    final title = detail.title;
    Widget plain() => Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(text: detail.title, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 2,
    )..layout(maxWidth: available);
    try {
      final full = painter.maxIntrinsicWidth;
      if (full <= available || painter.didExceedMaxLines) return plain();
      final separator = title.indexOf('：');
      if (separator > 0 && separator < title.length ~/ 2) {
        final prefix = title.substring(0, separator + 1);
        final rest = title.substring(separator + 1).trimLeft();
        final heading = TextSpan(
          style: style,
          children: [
            TextSpan(
              text: '$prefix\n',
              style: theme.wenyouSubsectionTitle.copyWith(
                color: context.wenyouTokens.brandForeground,
              ),
            ),
            TextSpan(text: rest),
          ],
        );
        painter.text = heading;
        painter.layout(maxWidth: available);
        if (!painter.didExceedMaxLines && rest.isNotEmpty) {
          return Text.rich(
            heading,
            semanticsLabel: title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          );
        }
        painter.text = TextSpan(text: title, style: style);
      }
      final balanced = (full / 2 + scaler.scale(style.fontSize!) / 2)
          .ceilToDouble();
      if (balanced >= available) return plain();
      painter.layout(maxWidth: balanced);
      if (painter.didExceedMaxLines) return plain();
      return ConstrainedBox(
        constraints: BoxConstraints(maxWidth: balanced),
        child: plain(),
      );
    } finally {
      painter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Column(
      key: const Key('thread-detail-overview'),
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: tokens.space4),
          child: Semantics(
            header: true,
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _title(context, constraints.maxWidth),
            ),
          ),
        ),
        if (detail.tags.isNotEmpty) ...[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: tokens.space4),
            child: Semantics(
              container: true,
              label: '主题标签',
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: const Key('thread-detail-tags'),
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (
                          var index = 0;
                          index < detail.tags.length;
                          index++
                        ) ...[
                          if (index > 0) SizedBox(width: tokens.space4),
                          WenyouTagLink(
                            key: Key(
                              'thread-detail-tag-${detail.tags[index].id}',
                            ),
                            name: detail.tags[index].name,
                            onPressed: () => onTagPressed(detail.tags[index]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ThreadDetailSubthreadHeaderSliver extends StatelessWidget {
  const ThreadDetailSubthreadHeaderSliver({
    required this.subthreads,
    required this.selectedSubthreadId,
    required this.onSelected,
    required this.scrollCoordinator,
    this.threadTitle,
    super.key,
  });

  final String? threadTitle;
  final List<ThreadSubthreadModel> subthreads;
  final String? selectedSubthreadId;
  final Future<void> Function(String) onSelected;
  final ThreadDetailSubthreadScrollCoordinator scrollCoordinator;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    if (subthreads.isEmpty || selectedSubthreadId == null) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: tokens.space12),
          child: Divider(height: 1, color: tokens.border),
        ),
      );
    }

    final pinned = subthreads.length > 1;
    final compact =
        !pinned && subthreads.single.title.trim() == threadTitle?.trim();
    final navigatorExtent = _navigatorExtent(context, tokens, compact);
    final padding = compact ? 0.0 : tokens.space4;
    final maxExtent = navigatorExtent + padding * 2;
    final minExtent = pinned ? navigatorExtent : maxExtent;
    return SliverPersistentHeader(
      pinned: pinned,
      delegate: _ThreadSubthreadHeaderDelegate(
        minExtent: minExtent,
        maxExtent: maxExtent,
        maxPadding: padding,
        minPadding: pinned ? 0 : padding,
        background: tokens.background,
        headerKey: scrollCoordinator.headerKey,
        child: Semantics(
          container: true,
          label: pinned ? '子贴切换' : null,
          child: ThreadSubthreadNavigator(
            compact: compact,
            subthreads: subthreads,
            selectedSubthreadId: selectedSubthreadId!,
            onSelected: (id) =>
                scrollCoordinator.selectSubthread(() => onSelected(id)),
          ),
        ),
      ),
    );
  }

  double _navigatorExtent(
    BuildContext context,
    WenyouThemeTokens tokens,
    bool compact,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: compact ? '目录' : '子贴\n子贴',
        style: Theme.of(
          context,
        ).textTheme.wenyouCaption.copyWith(fontWeight: FontWeight.w500),
      ),
      maxLines: 2,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final height = painter.height;
    painter.dispose();
    return math.max(tokens.minimumTouchTarget, height);
  }
}

class ThreadDetailSubthreadScrollCoordinator {
  final controller = ScrollController();
  final headerKey = GlobalKey();
  final bodyKey = GlobalKey();
  var _disposed = false;

  void selectSubthread(Future<void> Function() select) {
    final revealBody = _isHeaderPinned();
    unawaited(select());
    if (revealBody) _scheduleBodyReveal();
  }

  void dispose() {
    _disposed = true;
    controller.dispose();
  }

  bool _isHeaderPinned() {
    if (!controller.hasClients) return false;
    final headerBox = headerKey.currentContext?.findRenderObject();
    final scrollBox = controller.position.context.notificationContext
        ?.findRenderObject();
    if (headerBox is! RenderBox || scrollBox is! RenderBox) return false;
    final headerTop = headerBox.localToGlobal(Offset.zero).dy;
    final scrollTop = scrollBox.localToGlobal(Offset.zero).dy;
    return controller.offset > 0 && (headerTop - scrollTop).abs() <= 1;
  }

  void _scheduleBodyReveal([int attempt = 0]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !controller.hasClients) return;
      final body = bodyKey.currentContext?.findRenderObject();
      final header = headerKey.currentContext?.findRenderObject();
      final viewport = RenderAbstractViewport.maybeOf(body);
      if (body == null || header is! RenderBox || viewport == null) {
        if (attempt < 2) _scheduleBodyReveal(attempt + 1);
        return;
      }
      final position = controller.position;
      final bodyOffset = viewport.getOffsetToReveal(body, 0).offset;
      controller.jumpTo(
        (bodyOffset - header.size.height).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    });
  }
}

class _ThreadSubthreadHeaderDelegate extends SliverPersistentHeaderDelegate {
  _ThreadSubthreadHeaderDelegate({
    required this.minExtent,
    required this.maxExtent,
    required this.minPadding,
    required this.maxPadding,
    required this.background,
    required this.headerKey,
    required this.child,
  });

  @override
  final double minExtent;

  @override
  final double maxExtent;

  final double minPadding;
  final double maxPadding;
  final Color background;
  final GlobalKey headerKey;
  final Widget child;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = maxExtent - minExtent;
    final progress = range == 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final padding = maxPadding + (minPadding - maxPadding) * progress;
    return KeyedSubtree(
      key: headerKey,
      child: ColoredBox(
        key: const Key('thread-subthread-sticky-header'),
        color: background,
        child: WenyouContentFrame(top: padding, bottom: padding, child: child),
      ),
    );
  }

  @override
  bool shouldRebuild(_ThreadSubthreadHeaderDelegate oldDelegate) {
    return minExtent != oldDelegate.minExtent ||
        maxExtent != oldDelegate.maxExtent ||
        minPadding != oldDelegate.minPadding ||
        maxPadding != oldDelegate.maxPadding ||
        background != oldDelegate.background ||
        headerKey != oldDelegate.headerKey ||
        child != oldDelegate.child;
  }
}
