import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_page_failure_state.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_unread_indicator.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_widgets.dart';

class DirectMessagesPage extends ConsumerStatefulWidget {
  const DirectMessagesPage({this.active = true, super.key});

  final bool active;

  @override
  ConsumerState<DirectMessagesPage> createState() => _DirectMessagesPageState();
}

class _DirectMessagesPageState extends ConsumerState<DirectMessagesPage> {
  var _view = DirectConversationView.inbox;

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(directMessagesEnabledProvider)) {
      return const _DirectMessagesUnavailablePage();
    }
    return WenyouBrowseScaffold(
      label: '私聊',
      header: Row(
        children: [
          Text('私聊', style: Theme.of(context).textTheme.wenyouSectionTitle),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: DirectMessageViewMenu(
                selected: _view,
                onSelected: (view) => setState(() => _view = view),
              ),
            ),
          ),
        ],
      ),
      body: DirectMessagesSection(view: _view, active: widget.active),
    );
  }
}

class DirectMessagesSection extends ConsumerStatefulWidget {
  const DirectMessagesSection({
    required this.view,
    required this.active,
    super.key,
  });

  final DirectConversationView view;
  final bool active;

  @override
  ConsumerState<DirectMessagesSection> createState() =>
      _DirectMessagesSectionState();
}

class _DirectMessagesSectionState extends ConsumerState<DirectMessagesSection> {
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
  void didUpdateWidget(covariant DirectMessagesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active || !widget.active) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.active) return;
      final provider = directConversationListControllerProvider(widget.view);
      unawaited(
        ref
            .read(provider.notifier)
            .refreshOnReturn(
              pairedUnread: ref.read(directUnreadControllerProvider),
            ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = directConversationListControllerProvider(widget.view);
    final state = ref.watch(provider);
    ref.listen<DirectUnreadState>(directUnreadControllerProvider, (
      previous,
      next,
    ) {
      if (!widget.active ||
          previous == null ||
          !previous.isLoading ||
          next.isLoading ||
          next.failure != null) {
        return;
      }
      unawaited(
        ref
            .read(provider.notifier)
            .refreshAfterUnread(previous, isVisibleAtTop: _isVisibleAtTop),
      );
    });
    final notifier = ref.read(provider.notifier);
    return switch (state.phase) {
      DirectConversationListPhase.loading => const Padding(
        padding: EdgeInsets.all(12),
        child: WenyouListSkeleton(label: '正在加载私聊会话'),
      ),
      DirectConversationListPhase.failed => _DirectListFailure(
        state: state,
        onRetry: notifier.load,
      ),
      DirectConversationListPhase.ready => _DirectConversationList(
        state: state,
        scroll: _scroll,
        onRefresh: () => _refreshListAndBadge(notifier),
        onOpen: (conversation, origin) =>
            _openConversation(context, notifier, conversation, origin),
        onLoadMore: notifier.loadMore,
      ),
    };
  }

  Future<void> _openConversation(
    BuildContext context,
    DirectConversationListController notifier,
    DirectConversation conversation,
    WenyouCardOrigin? origin,
  ) async {
    await context.pushNamed(
      'direct-conversation',
      pathParameters: {'conversationId': conversation.id},
      extra: origin,
    );
    if (!context.mounted) return;
    final provider = directConversationListControllerProvider(widget.view);
    if (identical(ref.read(provider.notifier), notifier)) {
      await _refreshListAndBadge(notifier, returning: true);
    }
  }

  Future<void> _refreshListAndBadge(
    DirectConversationListController notifier, {
    bool returning = false,
  }) async {
    final badge = ref.read(directUnreadControllerProvider.notifier).refresh();
    final paired = ref.read(directUnreadControllerProvider);
    await Future.wait([
      returning
          ? notifier.refreshOnReturn(pairedUnread: paired)
          : notifier.refresh(pairedUnread: paired),
      badge,
    ]);
  }
}

class DirectMessageViewMenu extends ConsumerWidget {
  const DirectMessageViewMenu({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final DirectConversationView selected;
  final ValueChanged<DirectConversationView> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      directConversationListControllerProvider(
        selected,
      ).select((state) => !state.isLoadingMore && !state.isRefreshing),
    );
    final unread = ref.watch(
      directUnreadControllerProvider.select((state) => state.counts),
    );
    return WenyouDropdownFilter<DirectConversationView>(
      key: const Key('direct-message-view-menu'),
      optionKeyPrefix: 'direct-message-view',
      tooltip: '切换私聊列表',
      appearance: WenyouDropdownFilterAppearance.quiet,
      enabled: enabled,
      selectedLabel: unread.pendingRequests > 0
          ? selected == DirectConversationView.requests
                ? '请求 ${unread.pendingRequests}'
                : '${selected.label} · 请求 ${unread.pendingRequests}'
          : selected.label,
      options: [
        for (final view in DirectConversationView.values)
          WenyouFilterOption(
            value: view,
            keyValue: view.name,
            label:
                view == DirectConversationView.requests &&
                    unread.pendingRequests > 0
                ? '${view.label} ${unread.pendingRequests}'
                : view.label,
          ),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class _DirectConversationList extends StatelessWidget {
  const _DirectConversationList({
    required this.state,
    required this.scroll,
    required this.onRefresh,
    required this.onOpen,
    required this.onLoadMore,
  });

  final DirectConversationListState state;
  final ScrollController scroll;
  final Future<void> Function() onRefresh;
  final void Function(DirectConversation, WenyouCardOrigin?) onOpen;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final retryRefresh = state.refreshFailure == null
        ? null
        : WenyouRetryFailure(
            inline: true,
            failure: state.refreshFailure,
            retryKey: const Key('direct-messages-refresh-retry'),
            onRetry: state.isLoadingMore ? null : onRefresh,
          );
    if (state.items.isEmpty) {
      return WenyouRefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          controller: scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: _pagePadding(context),
          children: [
            ?retryRefresh,
            WenyouEmptyState(
              icon: state.view == DirectConversationView.archived
                  ? WenyouIconIds.statusArchived
                  : state.view == DirectConversationView.requests
                  ? WenyouIconIds.actionMarkUnread
                  : WenyouIconIds.navigationMessages,
              title: switch (state.view) {
                DirectConversationView.inbox => '暂无私聊会话',
                DirectConversationView.requests => '暂无消息请求',
                DirectConversationView.archived => '暂无归档会话',
              },
            ),
          ],
        ),
      );
    }
    return WenyouRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        controller: scroll,
        addAutomaticKeepAlives: false,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: _pagePadding(context),
        itemCount: state.items.length + 1,
        separatorBuilder: (context, index) {
          final tokens = context.wenyouTokens;
          if (index == state.items.length - 1) {
            return SizedBox(height: tokens.space12);
          }
          return WenyouConstrainedWidth(
            child: ColoredBox(
              color: tokens.panel,
              child: Divider(
                height: 1,
                color: tokens.border,
                indent: tokens.space12,
                endIndent: tokens.space12,
              ),
            ),
          );
        },
        itemBuilder: (context, index) {
          if (index < state.items.length) {
            final item = state.items[index];
            final radius = Radius.circular(context.wenyouTokens.radiusCard);
            final card = WenyouConstrainedWidth(
              key: ValueKey(item.id),
              child: _DirectConversationCard(
                conversation: item,
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? radius : Radius.zero,
                  bottom: index == state.items.length - 1
                      ? radius
                      : Radius.zero,
                ),
                onTap: (origin) => onOpen(item, origin),
              ),
            );
            if (index == 0 && retryRefresh != null) {
              return Column(children: [retryRefresh, card]);
            }
            return card;
          }
          return WenyouPaginationFooter(
            hasMore: state.hasMore,
            isLoading: state.isLoadingMore,
            failure: state.loadMoreFailure,
            onLoadMore: state.isRefreshing ? null : onLoadMore,
            loadMoreKey: const Key('direct-messages-load-more'),
            retryKey: const Key('direct-messages-load-more-retry'),
            endLabel: '已经看到全部会话',
          );
        },
      ),
    );
  }
}

class _DirectConversationCard extends StatelessWidget {
  const _DirectConversationCard({
    required this.conversation,
    required this.borderRadius,
    required this.onTap,
  });

  final DirectConversation conversation;
  final BorderRadius borderRadius;
  final ValueChanged<WenyouCardOrigin?> onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final unread = conversation.unreadCount > 0;
    final previewStyle = Theme.of(context).textTheme.wenyouCaption.copyWith(
      color: unread ? tokens.text : tokens.mutedText,
      fontWeight: unread ? FontWeight.w600 : FontWeight.normal,
    );
    return Semantics(
      button: true,
      label:
          '打开与 ${conversation.otherUser.username} 的私聊'
          '${unread ? '，${conversation.unreadCount} 条未读' : ''}',
      child: Material(
        key: ValueKey('direct-conversation-${conversation.id}'),
        color: tokens.panel,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: WenyouCardButton(
          onTap: () =>
              onTap(WenyouCardOrigin.capture(context, corners: borderRadius)),
          child: Padding(
            padding: EdgeInsets.all(tokens.space12),
            child: Row(
              children: [
                DirectMessageAvatar(user: conversation.otherUser),
                SizedBox(width: tokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conversation.otherUser.username,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .wenyouCompactTitle
                                  .copyWith(
                                    fontWeight: unread
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                            ),
                          ),
                          if (conversation.lastMessageAt != null) ...[
                            SizedBox(width: tokens.space8),
                            WenyouTimeText(
                              value: conversation.lastMessageAt!,
                              semanticsPrefix: '最后消息时间：',
                              style: Theme.of(context)
                                  .textTheme
                                  .wenyouUtilityCaption
                                  .copyWith(color: tokens.mutedText),
                            ),
                          ],
                        ],
                      ),
                      SizedBox(height: tokens.space4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              key: ValueKey(
                                'direct-conversation-preview-${conversation.id}',
                              ),
                              conversation.lastMessage?.displayText ?? '暂无消息',
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: previewStyle,
                            ),
                          ),
                          if (conversation.unreadCount > 0) ...[
                            SizedBox(width: tokens.space8),
                            WenyouUnreadCountBadge(
                              key: ValueKey(
                                'direct-conversation-unread-${conversation.id}',
                              ),
                              count: conversation.unreadCount,
                            ),
                          ],
                        ],
                      ),
                    ],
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

class _DirectListFailure extends StatelessWidget {
  const _DirectListFailure({required this.state, required this.onRetry});

  final DirectConversationListState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouPageFailureState(
      title: '私聊会话加载失败',
      failure: state.failure,
      onRetry: onRetry,
      maxWidth: 600,
      retryKey: const Key('direct-messages-retry'),
    );
  }
}

class _DirectMessagesUnavailablePage extends StatelessWidget {
  const _DirectMessagesUnavailablePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouBrowsePageBackground(context),
        title: const Text('私聊'),
      ),
      body: const WenyouPageBody(
        maxWidth: 600,
        child: WenyouPanel(
          child: WenyouEmptyState(
            icon: WenyouIconIds.navigationMessages,
            title: '私聊功能当前未开放',
          ),
        ),
      ),
    );
  }
}

EdgeInsets _pagePadding(BuildContext context) {
  final tokens = context.wenyouTokens;
  final horizontal = wenyouHorizontalPagePadding(context);
  return EdgeInsets.fromLTRB(
    horizontal,
    tokens.space8,
    horizontal,
    tokens.space32,
  );
}
