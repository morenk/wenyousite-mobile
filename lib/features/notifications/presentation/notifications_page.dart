import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_capabilities.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_page_failure_state.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_unread_indicator.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_filters.dart';
import 'package:wenyousite_mobile/features/notifications/domain/notification_models.dart';
import 'package:wenyousite_mobile/features/notifications/presentation/notification_copy.dart';
import 'package:wenyousite_mobile/features/notifications/presentation/notification_navigation.dart';

class NotificationFilterMenu extends ConsumerWidget {
  const NotificationFilterMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationListControllerProvider);
    final notifier = ref.read(notificationListControllerProvider.notifier);
    final supportsUnread = ref.watch(
      appCapabilitiesProvider.select((value) => value.readingAndMessages),
    );
    final unread = state.filter.unreadOnly;
    return WenyouDropdownFilter<NotificationFilter>(
      key: const Key('notification-filter-menu'),
      optionKeyPrefix: 'notification-filter',
      tooltip: unread ? '筛选通知，${state.filter.label}仅未读' : '筛选通知',
      highlighted: unread,
      selectedLabel: unread ? '未读' : null,
      appearance: WenyouDropdownFilterAppearance.quiet,
      options: [
        if (supportsUnread || unread)
          WenyouFilterOption(
            value: state.filter.withUnreadOnly(!unread),
            label: unread ? '包含已读' : '仅看未读',
            keyValue: 'unread-only',
          ),
        for (final filter in NotificationFilters.values)
          WenyouFilterOption(
            value: filter.withUnreadOnly(unread),
            label: filter.label,
            keyValue: filter.id,
          ),
      ],
      selected: state.filter,
      enabled: !state.isBusy,
      onSelected: notifier.selectFilter,
    );
  }
}

class NotificationSection extends ConsumerStatefulWidget {
  const NotificationSection({this.active = true, super.key});

  final bool active;

  @override
  ConsumerState<NotificationSection> createState() =>
      _NotificationSectionState();
}

class _NotificationSectionState extends ConsumerState<NotificationSection> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _isVisibleAtTop() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        widget.active &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        TickerMode.getValuesNotifier(context).value.enabled &&
        ModalRoute.isCurrentOf(context) != false &&
        _scroll.hasClients &&
        _scroll.position.hasContentDimensions &&
        !_scroll.position.isScrollingNotifier.value &&
        _scroll.position.pixels == _scroll.position.minScrollExtent;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationListControllerProvider);
    final notifier = ref.read(notificationListControllerProvider.notifier);
    // 复用前台角标轮询。删除回滚、已读扣减和失败结果不能触发列表刷新。
    ref.listen(notificationUnreadControllerProvider, (previous, next) {
      if (previous == null ||
          !previous.isLoading ||
          next.isLoading ||
          next.failure != null) {
        return;
      }
      unawaited(
        notifier.refreshAfterUnreadPoll(
          previous.count,
          next.count,
          () => !previous.isReconciling && _isVisibleAtTop(),
        ),
      );
    });
    return switch (state.phase) {
      NotificationListPhase.loading => const Padding(
        padding: EdgeInsets.all(12),
        child: WenyouListSkeleton(label: '正在加载通知'),
      ),
      NotificationListPhase.failed => _NotificationListFailure(
        state: state,
        onRetry: notifier.load,
      ),
      NotificationListPhase.ready => _ReadyNotificationList(
        state: state,
        scrollController: _scroll,
        onRefresh: () async {
          await Future.wait([
            notifier.refresh(),
            ref.read(notificationUnreadControllerProvider.notifier).refresh(),
          ]);
        },
        onLoadMore: notifier.loadMore,
        onOpen: (item, origin) =>
            _openNotification(context, notifier, item, origin),
        onRead: (id) => unawaited(notifier.markRead(id)),
        onRemove: (id) => _confirmRemove(context, notifier, id),
        onDismissFailure: notifier.clearActionFailure,
      ),
    };
  }

  void _openNotification(
    BuildContext context,
    NotificationListController notifier,
    NotificationListItem item,
    WenyouCardOrigin? origin,
  ) {
    if (!item.isRead) unawaited(notifier.markRead(item.id));
    final deletedHint = item.target.deletedHint;
    if (deletedHint != null) {
      showWenyouSnackBar(
        context,
        deletedHint,
        pacing: WenyouSnackBarPacing.extended,
      );
      return;
    }
    final location = notificationTargetLocation(item.target);
    if (location != null) unawaited(context.push(location, extra: origin));
  }

  Future<void> _confirmRemove(
    BuildContext context,
    NotificationListController notifier,
    String id,
  ) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '删除这条通知？',
      message: '删除后无法恢复。',
      confirmLabel: '删除',
      confirmKey: const Key('notification-remove-confirm'),
      tone: WenyouConfirmationTone.destructive,
    );
    if (!confirmed ||
        !context.mounted ||
        !mounted ||
        !widget.active ||
        !identical(
          notifier,
          ref.read(notificationListControllerProvider.notifier),
        )) {
      return;
    }
    final succeeded = await notifier.remove(id);
    if (!context.mounted || !succeeded) return;
    showWenyouSnackBar(context, '通知已删除。', tone: WenyouSnackBarTone.success);
  }
}

class _NotificationListFailure extends StatelessWidget {
  const _NotificationListFailure({required this.state, required this.onRetry});

  final NotificationListState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouPageFailureState(
      title: '通知列表加载失败',
      failure: state.failure,
      onRetry: onRetry,
      maxWidth: 600,
      retryKey: const Key('notification-list-retry'),
    );
  }
}

class _ReadyNotificationList extends StatelessWidget {
  const _ReadyNotificationList({
    required this.state,
    required this.scrollController,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onOpen,
    required this.onRead,
    required this.onRemove,
    required this.onDismissFailure,
  });

  final NotificationListState state;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;
  final void Function(NotificationListItem, WenyouCardOrigin?) onOpen;
  final ValueChanged<String> onRead;
  final Future<void> Function(String id) onRemove;
  final VoidCallback onDismissFailure;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final horizontal = wenyouHorizontalPagePadding(context);
    return WenyouRefreshIndicator(
      onRefresh: state.isBusy ? () async {} : onRefresh,
      child: CustomScrollView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              tokens.space8,
              horizontal,
              tokens.space32,
            ),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (state.actionFailure != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: tokens.space12),
                      child: WenyouConstrainedWidth(
                        child: WenyouFailureBanner(
                          failure: state.actionFailure!,
                          action: TextButton(
                            key: const Key('notification-action-error-dismiss'),
                            onPressed: onDismissFailure,
                            child: const Text('知道了'),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (state.items.isEmpty && !state.hasMore)
                  SliverToBoxAdapter(
                    child: WenyouConstrainedWidth(
                      child: WenyouEmptyState(
                        icon: WenyouIconIds.statusNotifications,
                        title: state.filter.unreadOnly
                            ? '暂无未读通知'
                            : state.filter == NotificationFilters.all
                            ? '暂无通知'
                            : '这个分类暂无通知',
                      ),
                    ),
                  )
                else
                  SliverList.separated(
                    itemCount: state.items.length,
                    separatorBuilder: (_, _) => WenyouConstrainedWidth(
                      child: ColoredBox(
                        color: tokens.panel,
                        child: Divider(
                          height: 1,
                          color: tokens.border,
                          indent: tokens.space12,
                          endIndent: tokens.space12,
                        ),
                      ),
                    ),
                    itemBuilder: (context, index) {
                      final item = state.items[index];
                      return WenyouConstrainedWidth(
                        key: ValueKey(item.id),
                        child: _NotificationCard(
                          item: item,
                          borderRadius: BorderRadius.vertical(
                            top: index == 0
                                ? Radius.circular(tokens.radiusCard)
                                : Radius.zero,
                            bottom: index == state.items.length - 1
                                ? Radius.circular(tokens.radiusCard)
                                : Radius.zero,
                          ),
                          isPending: state.pendingId == item.id,
                          actionsDisabled:
                              state.isBusy && state.pendingId != item.id,
                          onOpen: (origin) => onOpen(item, origin),
                          onRead: () => onRead(item.id),
                          onRemove: () => onRemove(item.id),
                        ),
                      );
                    },
                  ),
                if (state.items.isNotEmpty || state.hasMore)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.only(top: tokens.space12),
                      child: WenyouConstrainedWidth(
                        child: WenyouPaginationFooter(
                          hasMore: state.hasMore,
                          isLoading: state.isLoadingMore,
                          failure: state.loadMoreFailure,
                          onLoadMore: state.isBusy ? null : onLoadMore,
                          loadMoreKey: const Key('notification-load-more'),
                          retryKey: const Key('notification-load-more-retry'),
                          endLabel: '已经看到全部通知',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _openThreadLabel = '查看主题帖';

class _NotificationCard extends StatefulWidget {
  const _NotificationCard({
    required this.item,
    required this.borderRadius,
    required this.isPending,
    required this.actionsDisabled,
    required this.onOpen,
    required this.onRead,
    required this.onRemove,
  });

  final NotificationListItem item;
  final BorderRadius borderRadius;
  final bool isPending;
  final bool actionsDisabled;
  final ValueChanged<WenyouCardOrigin?> onOpen;
  final VoidCallback onRead;
  final VoidCallback onRemove;

  @override
  State<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<_NotificationCard> {
  bool _expanded = false;

  void _toggleExpansion() {
    setState(() => _expanded = !_expanded);
    if (!widget.item.isRead) widget.onRead();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final item = widget.item;
    final copy = formatNotificationCopy(item);
    final system = item.kind == NotificationKind.system && !copy.isStructured;
    final standalone =
        item.kind == NotificationKind.system && !item.target.canOpen;
    final opensThread =
        item.kind == NotificationKind.system &&
        item.target.kind == NotificationTargetKind.thread &&
        item.target.canOpen;
    // 窄屏大字优先保留通知正文和操作，真实发送者的头像不折叠。
    final narrow =
        MediaQuery.sizeOf(context).width < 380 &&
        MediaQuery.textScalerOf(context).scale(16) > 20;
    final hideDecoration =
        item.kind == NotificationKind.system && item.actor == null && narrow;
    final leadingSpace = narrow && !hideDecoration
        ? tokens.space8
        : tokens.space12;
    return Semantics(
      button: true,
      hint: opensThread ? _openThreadLabel : null,
      label: [
        '${item.isRead ? '已读' : '未读'}通知：${copy.plainText}',
        ?item.target.deletedHint,
      ].join('\n'),
      child: Material(
        key: ValueKey('notification-${item.id}'),
        color: tokens.panel,
        borderRadius: widget.borderRadius,
        clipBehavior: Clip.antiAlias,
        child: WenyouCardButton(
          onTap: widget.actionsDisabled
              ? null
              : standalone
              ? _toggleExpansion
              : () => widget.onOpen(
                  WenyouCardOrigin.capture(
                    context,
                    corners: widget.borderRadius,
                  ),
                ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              leadingSpace,
              tokens.space12,
              tokens.space4,
              system ? tokens.space4 : tokens.space12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!hideDecoration) ...[
                  _NotificationLeading(item: item),
                  SizedBox(width: leadingSpace),
                ],
                Expanded(
                  child: _NotificationBody(
                    item: item,
                    copy: copy,
                    expanded: _expanded,
                    opensThread: opensThread,
                    onToggle: widget.actionsDisabled ? null : _toggleExpansion,
                  ),
                ),
                if (!item.isRead)
                  Padding(
                    padding: EdgeInsets.only(top: tokens.space8),
                    child: WenyouUnreadDot(
                      key: ValueKey('notification-unread-${item.id}'),
                    ),
                  ),
                WenyouSelectionMenu<String>(
                  key: ValueKey('notification-more-${item.id}'),
                  tooltip: '更多通知操作',
                  enabled: !widget.isPending && !widget.actionsDisabled,
                  selected: null,
                  optionKeyPrefix: 'notification-remove',
                  options: [
                    WenyouFilterOption(
                      value: item.id,
                      label: '删除通知',
                      keyValue: item.id,
                    ),
                  ],
                  optionLeadingBuilder: (context, _) => WenyouIcon(
                    WenyouIconIds.actionDelete,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  onSelected: (id) {
                    if (!widget.isPending &&
                        !widget.actionsDisabled &&
                        id == item.id) {
                      widget.onRemove();
                    }
                  },
                  anchorBuilder: (context, open) => SizedBox.square(
                    dimension: tokens.minimumTouchTarget,
                    child: Center(
                      child: WenyouIcon(
                        WenyouIconIds.actionMore,
                        color: open ? tokens.brandForeground : tokens.mutedText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationBody extends StatelessWidget {
  const _NotificationBody({
    required this.item,
    required this.copy,
    required this.expanded,
    required this.opensThread,
    required this.onToggle,
  });

  final NotificationListItem item;
  final NotificationCopy copy;
  final bool expanded;
  final bool opensThread;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final bodyStyle = text.wenyouCompactBody;
    final system = item.kind == NotificationKind.system && !copy.isStructured;
    final titleStyle = text.wenyouRowTitle.copyWith(
      fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w700,
    );
    final fallbackStyle = bodyStyle.copyWith(
      fontWeight: item.isRead || copy.title != null
          ? FontWeight.w400
          : FontWeight.w600,
    );
    final bodyLines = copy.title == null ? 4 : 3;
    Widget content(bool canExpand) {
      final showAll = canExpand && expanded;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (copy.title case final title?) ...[
            ExcludeSemantics(
              child: Text(
                title,
                key: ValueKey('notification-title-${item.id}'),
                maxLines: showAll ? null : 2,
                overflow: showAll ? null : TextOverflow.ellipsis,
                style: titleStyle,
              ),
            ),
            if (copy.fallbackText.isNotEmpty) SizedBox(height: tokens.space4),
          ],
          if (copy.isStructured) ...[
            Text.rich(
              key: ValueKey('notification-copy-${item.id}'),
              TextSpan(
                style: bodyStyle,
                children: [
                  TextSpan(
                    text: copy.actorName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: ' ${copy.actionText}'),
                  if (copy.preview != null)
                    TextSpan(
                      text: '\n${copy.preview}',
                      style: bodyStyle.copyWith(color: tokens.mutedText),
                    ),
                ],
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ] else if (copy.fallbackText.isNotEmpty)
            ExcludeSemantics(
              child: Text(
                key: ValueKey('notification-copy-${item.id}'),
                copy.fallbackText,
                maxLines: showAll ? null : bodyLines,
                overflow: showAll ? null : TextOverflow.ellipsis,
                style: fallbackStyle,
              ),
            ),
          if (item.target.deletedHint != null) ...[
            SizedBox(height: tokens.space4),
            ExcludeSemantics(
              child: Text(
                item.target.deletedHint!,
                style: text.wenyouCaption.copyWith(
                  color: system
                      ? tokens.mutedText
                      : Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (item.payload?.rpIdentity case final identity?) ...[
            SizedBox(height: tokens.space4),
            Text(
              '帖内身份：${identity.nickname}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
            ),
          ],
          if (!canExpand) SizedBox(height: tokens.space4),
          _footer(context, canExpand: canExpand),
          // 展开按钮自带最小触控高度，避免再叠加一层行尾留白。
          if (system && !canExpand) SizedBox(height: tokens.space8),
        ],
      );
    }

    if (!system) return content(false);
    return LayoutBuilder(
      builder: (context, constraints) {
        bool overflows(String value, TextStyle style, int lines) {
          final painter = TextPainter(
            text: TextSpan(text: value, style: style),
            maxLines: lines,
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            locale: Localizations.maybeLocaleOf(context),
          )..layout(maxWidth: constraints.maxWidth);
          final result = painter.didExceedMaxLines;
          painter.dispose();
          return result;
        }

        final canExpand =
            (copy.title != null && overflows(copy.title!, titleStyle, 2)) ||
            overflows(copy.fallbackText, fallbackStyle, bodyLines);
        return AnimatedSize(
          duration: wenyouMotionDuration(context, WenyouFoundationMotion.fast),
          curve: wenyouStandardMotionCurve,
          alignment: Alignment.topLeft,
          child: content(canExpand),
        );
      },
    );
  }

  Widget _footer(BuildContext context, {required bool canExpand}) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: tokens.space8,
      children: [
        WenyouTimeText(
          value: item.createdAt,
          semanticsPrefix: '通知时间：',
          style: text.wenyouUtilityCaption.copyWith(color: tokens.mutedText),
        ),
        if (canExpand)
          TextButton(
            key: ValueKey('notification-expand-${item.id}'),
            style: TextButton.styleFrom(
              minimumSize: Size.square(tokens.minimumTouchTarget),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.symmetric(horizontal: tokens.space4),
              foregroundColor: tokens.focus,
              textStyle: text.wenyouCaptionEmphasis,
            ),
            onPressed: onToggle,
            child: Text(expanded ? '收起' : '展开'),
          ),
        if (opensThread)
          ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _openThreadLabel,
                    style: text.wenyouCaptionEmphasis.copyWith(
                      color: tokens.focus,
                    ),
                  ),
                ),
                WenyouIcon(
                  WenyouIconIds.navigationNext,
                  size: 14,
                  color: tokens.focus,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NotificationLeading extends StatelessWidget {
  const _NotificationLeading({required this.item});

  final NotificationListItem item;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final actor = item.actor;
    final notificationFallback = ColoredBox(
      color: tokens.softPanel,
      child: WenyouIcon(
        _kindIcon(item.kind),
        size: 21,
        color: item.isRead ? tokens.mutedText : tokens.focus,
      ),
    );
    if (actor == null) {
      return ClipOval(
        child: SizedBox.square(dimension: 40, child: notificationFallback),
      );
    }
    return WenyouAvatar(
      username: actor.username,
      avatarUrl: actor.avatarUrl,
      size: 40,
      fallbackBackgroundColor: tokens.softPanel,
      fallbackForegroundColor: item.isRead ? tokens.mutedText : tokens.focus,
    );
  }
}

String _kindIcon(NotificationKind kind) => switch (kind) {
  NotificationKind.reply => WenyouIconIds.metricComments,
  NotificationKind.mention => WenyouIconIds.actionMention,
  NotificationKind.newPost => WenyouIconIds.actionAddComment,
  NotificationKind.threadCreated => WenyouIconIds.contentThread,
  NotificationKind.follow => WenyouIconIds.actionFollow,
  NotificationKind.like => WenyouIconIds.actionLike,
  NotificationKind.tip => WenyouIconIds.actionTip,
  NotificationKind.levelUp => WenyouIconIds.statusTrending,
  NotificationKind.system => WenyouIconIds.contentAnnouncement,
  NotificationKind.unknown => WenyouIconIds.statusNotifications,
};
