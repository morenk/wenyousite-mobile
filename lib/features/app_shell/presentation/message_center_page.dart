import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_messages_page.dart';
import 'package:wenyousite_mobile/features/notifications/application/notification_controllers.dart';
import 'package:wenyousite_mobile/features/notifications/presentation/notifications_page.dart';

abstract final class MessageCenterSections {
  static final String notifications =
      WenyouNavigationContract.messageSections[0];
  static final String directMessages =
      WenyouNavigationContract.messageSections[1];
}

class MessageCenterPage extends ConsumerStatefulWidget {
  const MessageCenterPage({this.requestedSection, super.key});

  final String? requestedSection;

  @override
  ConsumerState<MessageCenterPage> createState() => _MessageCenterPageState();
}

class _MessageCenterPageState extends ConsumerState<MessageCenterPage> {
  var _canonicalizationScheduled = false;
  final _visitedSections = <String>{};

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    if (!session.isAuthenticated) return const _MessageCenterLoginPrompt();

    final messagesEnabled = ref.watch(directMessagesEnabledProvider);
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

    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouBrowsePageBackground(context),
        title: const Text('消息'),
        actions: [
          if (selected == MessageCenterSections.notifications &&
              notificationUnread > 0 &&
              notificationState?.phase == NotificationListPhase.ready)
            WenyouAsyncButton(
              key: const Key('notification-mark-all-read'),
              label: '全部已读',
              isLoading:
                  notificationState!.pendingAction ==
                  NotificationPendingAction.markAllRead,
              onPressed: notificationState.isBusy
                  ? null
                  : _markAllNotificationsRead,
              icon: WenyouIconIds.actionMarkRead,
              variant: WenyouAsyncButtonVariant.text,
            ),
        ],
      ),
      body: Column(
        children: [
          if (messagesEnabled)
            _MessageSectionBar(
              selected: selected,
              notificationUnread: notificationUnread,
              directUnread: directUnread,
              onSelected: _replaceSection,
            ),
          Expanded(
            child: WenyouSwipeTabRegion<String>(
              key: const Key('message-section-swipe'),
              values: messagesEnabled
                  ? [
                      MessageCenterSections.notifications,
                      MessageCenterSections.directMessages,
                    ]
                  : [MessageCenterSections.notifications],
              selected: selected,
              onSelected: _replaceSection,
              child: IndexedStack(
                index: selected == MessageCenterSections.directMessages ? 1 : 0,
                children: [
                  _visitedSections.contains(MessageCenterSections.notifications)
                      ? NotificationSection(
                          active:
                              selected == MessageCenterSections.notifications,
                        )
                      : const SizedBox.expand(),
                  messagesEnabled &&
                          _visitedSections.contains(
                            MessageCenterSections.directMessages,
                          )
                      ? DirectMessagesPage(
                          embedded: true,
                          active:
                              selected == MessageCenterSections.directMessages,
                        )
                      : const SizedBox.expand(),
                ],
              ),
            ),
          ),
        ],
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
    final succeeded = await ref
        .read(notificationListControllerProvider.notifier)
        .markAllRead();
    if (!mounted || !succeeded) return;
    showWenyouSnackBar(context, '已全部标记为已读。', tone: WenyouSnackBarTone.success);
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
      placement: WenyouTabPlacement.page,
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
    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouBrowsePageBackground(context),
        title: const Text('消息'),
      ),
      body: WenyouPageBody(
        maxWidth: 600,
        child: WenyouPanel(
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
    );
  }
}

String _labelWithCount(String label, int count) {
  if (count <= 0) return label;
  return '$label ${count > 99 ? '99+' : count}';
}
