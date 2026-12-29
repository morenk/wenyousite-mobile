import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_browse_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_retained_tabs.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_messages_page.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/presentation/notifications_page.dart';

abstract final class MessageCenterSections {
  static final String notifications =
      WenyouNavigationContract.messageSections[0];
  static final String directMessages =
      WenyouNavigationContract.messageSections[1];
}

/// 底栏首次点入时的临时意图，不写入深链，不跨登录会话复用。
class MessageRequestEntry {
  const MessageRequestEntry(this.generation);
  final int generation;
}

class MessageCenterPage extends ConsumerWidget {
  const MessageCenterPage({
    this.requestedSection,
    this.requestEntry,
    super.key,
  });

  final String? requestedSection;
  final MessageRequestEntry? requestEntry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (!session.isAuthenticated) return const _MessageCenterLoginPrompt();
    final enabled = ref.watch(directMessagesEnabledProvider);
    // 只有同一会话、相同可见栏目的切换才保留私聊筛选和已访问列表。
    return _MessageCenter(
      key: ValueKey((session.generation, enabled)),
      requestedSection: requestedSection,
      startOnRequests: requestEntry?.generation == session.generation,
      messagesEnabled: enabled,
    );
  }
}

class _MessageCenter extends ConsumerStatefulWidget {
  const _MessageCenter({
    required this.requestedSection,
    required this.startOnRequests,
    required this.messagesEnabled,
    super.key,
  });

  final String? requestedSection;
  final bool messagesEnabled;
  final bool startOnRequests;

  @override
  ConsumerState<_MessageCenter> createState() => _MessageCenterState();
}

class _MessageCenterState extends ConsumerState<_MessageCenter> {
  var _canonicalizationScheduled = false;
  var _confirmingRead = false;
  final _visitedSections = <String>{};
  late var _directView = widget.startOnRequests
      ? DirectConversationView.requests
      : DirectConversationView.inbox;

  @override
  void didUpdateWidget(covariant _MessageCenter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startOnRequests && !oldWidget.startOnRequests) {
      _directView = DirectConversationView.requests;
    }
  }

  @override
  Widget build(BuildContext context) {
    final messagesEnabled = widget.messagesEnabled;
    final selected = _selectedSection(messagesEnabled);
    _visitedSections.add(selected);
    _canonicalizeIfNeeded(selected);

    final notificationUnread = ref.watch(
      notificationUnreadControllerProvider.select((state) => state.count),
    );
    final directUnread = messagesEnabled
        ? ref.watch(
            directUnreadControllerProvider.select(
              (state) => state.counts.total,
            ),
          )
        : 0;
    final notificationState = selected == MessageCenterSections.notifications
        ? ref.watch(notificationListControllerProvider)
        : null;

    final markingRead =
        notificationState?.pendingAction ==
        NotificationPendingAction.markAllRead;
    final showMarkRead =
        (notificationUnread > 0 || markingRead) &&
        notificationState?.phase == NotificationListPhase.ready;
    return WenyouBrowseScaffold(
      label: '消息',
      header: _MessageToolbar(
        tabs: messagesEnabled
            ? _MessageSectionBar(
                selected: selected,
                notificationUnread: notificationUnread,
                directUnread: directUnread,
                onSelected: _replaceSection,
              )
            : null,
        menu: selected == MessageCenterSections.directMessages
            ? DirectMessageViewMenu(
                selected: _directView,
                onSelected: (view) => setState(() => _directView = view),
              )
            : const NotificationFilterMenu(),
        showMarkRead: showMarkRead,
        markingRead: markingRead,
        onMarkRead: notificationState?.isBusy == false
            ? _markAllNotificationsRead
            : null,
      ),
      body: WenyouSwipeTabRegion<String>(
        key: const Key('message-section-swipe'),
        values: messagesEnabled
            ? [
                MessageCenterSections.notifications,
                MessageCenterSections.directMessages,
              ]
            : [MessageCenterSections.notifications],
        selected: selected,
        onSelected: _replaceSection,
        child: WenyouRetainedTabs(
          index: selected == MessageCenterSections.directMessages ? 1 : 0,
          children: [
            _visitedSections.contains(MessageCenterSections.notifications)
                ? NotificationSection(
                    active: selected == MessageCenterSections.notifications,
                  )
                : const SizedBox.expand(),
            messagesEnabled &&
                    _visitedSections.contains(
                      MessageCenterSections.directMessages,
                    )
                ? DirectMessagesSection(
                    view: _directView,
                    active: selected == MessageCenterSections.directMessages,
                  )
                : const SizedBox.expand(),
          ],
        ),
      ),
    );
  }

  String _selectedSection(bool messagesEnabled) {
    if (messagesEnabled &&
        widget.requestedSection == MessageCenterSections.directMessages) {
      return MessageCenterSections.directMessages;
    }
    return MessageCenterSections.notifications;
  }

  void _canonicalizeIfNeeded(String selected) {
    final requested = widget.requestedSection;
    final isCanonical =
        (requested == null &&
            selected == MessageCenterSections.notifications) ||
        requested == selected;
    if (isCanonical || _canonicalizationScheduled) return;
    _canonicalizationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _canonicalizationScheduled = false;
      if (!mounted) return;
      context.replace(AppRouteLocations.messageCenter());
    });
  }

  void _replaceSection(String section) {
    if (!_visitedSections.contains(section)) {
      setState(() => _visitedSections.add(section));
    }
    context.replace(
      AppRouteLocations.messageCenter(
        section: section == MessageCenterSections.notifications
            ? null
            : section,
      ),
    );
  }

  Future<void> _markAllNotificationsRead() async {
    if (_confirmingRead) return;
    final notifier = ref.read(notificationListControllerProvider.notifier);
    _confirmingRead = true;
    try {
      final confirmed = await showWenyouConfirmationDialog(
        context: context,
        title: '所有通知标为已读？',
        message: '含所有分组，不影响私聊和消息请求。',
        confirmLabel: '全部已读',
        confirmKey: const Key('notification-mark-all-confirm'),
      );
      if (!confirmed ||
          !mounted ||
          !identical(
            notifier,
            ref.read(notificationListControllerProvider.notifier),
          ) ||
          _selectedSection(widget.messagesEnabled) !=
              MessageCenterSections.notifications ||
          ref.read(notificationUnreadControllerProvider).count == 0) {
        return;
      }
    } finally {
      _confirmingRead = false;
    }
    final succeeded = await notifier.markAllRead();
    if (!mounted || !succeeded) return;
    showWenyouSnackBar(context, '所有通知已标为已读。', tone: WenyouSnackBarTone.success);
  }
}

class _MessageToolbar extends StatelessWidget {
  const _MessageToolbar({
    required this.tabs,
    required this.menu,
    required this.showMarkRead,
    required this.markingRead,
    required this.onMarkRead,
  });

  final Widget? tabs;
  final Widget menu;
  final bool showMarkRead;
  final bool markingRead;
  final VoidCallback? onMarkRead;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    const actionKey = Key('notification-mark-all-read');
    const label = '全部已读';
    final actions = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(child: menu),
        if (showMarkRead)
          WenyouAsyncIconButton(
            key: actionKey,
            label: label,
            isLoading: markingRead,
            onPressed: onMarkRead,
            icon: WenyouIconIds.actionMarkRead,
          ),
      ],
    );
    final sections = tabs;
    if (sections == null) {
      return Row(
        children: [
          Text('消息', style: text.wenyouSectionTitle),
          Expanded(child: actions),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // 两个栏目的位置不随未读归零、私聊请求或列表忙态变化。
        final scaler = MediaQuery.textScalerOf(context);
        final tabWidth =
            TextPainter.computeWidth(
              text: TextSpan(
                text: '通知 99+',
                style: text.wenyouSubsectionTitle.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              textDirection: Directionality.of(context),
              textScaler: scaler,
            ) +
            tokens.space16;
        final actionWidth =
            tokens.minimumTouchTarget +
            tokens.space8 * 4 +
            tokens.space16 +
            scaler.scale(text.wenyouCaption.fontSize!) * 2;
        if (constraints.maxWidth < tabWidth * 2 + actionWidth) {
          return Column(
            children: [
              sections,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (showMarkRead) menu else Flexible(child: menu),
                  if (showMarkRead)
                    Flexible(
                      child: WenyouAsyncButton(
                        key: actionKey,
                        label: label,
                        isLoading: markingRead,
                        onPressed: onMarkRead,
                        variant: WenyouAsyncButtonVariant.text,
                        compact: true,
                        icon: WenyouIconIds.actionMarkRead,
                      ),
                    ),
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: sections),
            SizedBox(width: actionWidth, child: actions),
          ],
        );
      },
    );
  }
}

class _MessageSectionBar extends StatelessWidget {
  const _MessageSectionBar({
    required this.selected,
    required this.notificationUnread,
    required this.directUnread,
    required this.onSelected,
  });

  final String selected;
  final int notificationUnread;
  final int directUnread;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return WenyouContentTabs<String>(
      key: const Key('message-section-tabs'),
      keyPrefix: 'message-section',
      semanticsLabel: '消息栏目',
      placement: WenyouTabPlacement.toolbar,
      options: [
        WenyouFilterOption(
          value: MessageCenterSections.notifications,
          label: _labelWithCount('通知', notificationUnread),
        ),
        WenyouFilterOption(
          value: MessageCenterSections.directMessages,
          label: _labelWithCount(
            WenyouNavigationContract.labels['directMessages'] ?? '私聊',
            directUnread,
          ),
        ),
      ],
      selected: selected,
      onSelected: onSelected,
    );
  }
}

class _MessageCenterLoginPrompt extends StatelessWidget {
  const _MessageCenterLoginPrompt();

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final background = wenyouBrowsePageBackground(context);
    return Scaffold(
      backgroundColor: background,
      appBar: canPop
          ? AppBar(
              backgroundColor: background,
              toolbarHeight: context.wenyouTokens.minimumTouchTarget,
              title: const Text('消息'),
            )
          : null,
      body: Semantics(
        container: true,
        explicitChildNodes: true,
        namesRoute: !canPop,
        label: canPop ? null : '消息',
        child: SafeArea(
          child: WenyouContentFrame(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                vertical: context.wenyouTokens.space24,
              ),
              child: WenyouEmptyState(
                icon: WenyouIconIds.metricComments,
                title: '登录后查看消息',
                action: FilledButton.icon(
                  key: const Key('notification-login'),
                  onPressed: () => context.pushNamed(
                    'login',
                    queryParameters: const {'returnTo': '/notifications'},
                  ),
                  icon: const WenyouIcon(WenyouIconIds.actionLogin),
                  label: const Text('去登录'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _labelWithCount(String label, int count) {
  if (count <= 0) return label;
  return '$label ${count > 99 ? '99+' : count}';
}
