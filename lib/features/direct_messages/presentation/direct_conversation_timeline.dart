import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_time_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_widgets.dart';

class DirectMessageTimeline extends StatefulWidget {
  const DirectMessageTimeline({
    required this.state,
    required this.now,
    required this.controller,
    required this.onLoadOlder,
    required this.onRecall,
    required this.onRetryMessage,
    required this.onAbandonFailedMessage,
    this.onReportMessage,
    this.onVisible,
    this.onVisibleQuote,
    this.onLocateQuote,
    this.onReply,
    this.onLoadNewer,
    super.key,
  });

  final DirectConversationState state;
  final DateTime now;
  final ScrollController controller;
  final VoidCallback onLoadOlder;
  final ValueChanged<DirectMessage> onRecall;
  final ValueChanged<String> onRetryMessage;
  final ValueChanged<String> onAbandonFailedMessage;
  final DirectMessageReportCallback? onReportMessage;
  final ValueChanged<String>? onVisible;
  final ValueChanged<String?>? onVisibleQuote;
  final Future<DirectQuoteLocation> Function(String replyId, String sourceId)?
  onLocateQuote;
  final ValueChanged<String>? onReply;
  final VoidCallback? onLoadNewer;

  @override
  State<DirectMessageTimeline> createState() => _DirectMessageTimelineState();
}

class _DirectMessageTimelineState extends State<DirectMessageTimeline> {
  static const _followThreshold = 96.0;

  var _isNearBottom = true;
  var _unseenIncomingCount = 0;
  static const _anchorKey = ValueKey('direct-message-unread-window');
  final _incoming = <String, GlobalKey>{};
  bool _awayFromAnchor = false;
  bool _readScheduled = false;
  String? _locating;
  String? _jumpAnchor;
  String? _highlight;
  Timer? _highlightTimer;
  Key _scrollKey = const PageStorageKey('direct-message-timeline');

  String? get _center => _jumpAnchor ?? state.unreadAnchor;

  Future<void> _locate(DirectMessage reply) async {
    final source = reply.replyTo;
    final locate = widget.onLocateQuote;
    if (source == null ||
        source.isRecalled ||
        reply.isRecalled ||
        _locating != null ||
        locate == null) {
      return;
    }
    setState(() => _locating = reply.id);
    final result = await locate(reply.id, source.id);
    if (!mounted) return;
    setState(() => _locating = null);
    // 先让撤回、切换身份和分页后的新状态抵达组件。
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;
    if (result != DirectQuoteLocation.found) {
      showWenyouSnackBar(context, switch (result) {
        DirectQuoteLocation.earlier => '消息较早，点引用继续查找。',
        DirectQuoteLocation.retry => '暂时无法定位，点引用重试。',
        _ => '原消息已不可用。',
      });
      return;
    }
    if (!state.messages.any(
          (item) => item.id == source.id && !item.isRecalled,
        ) ||
        !state.messages.any(
          (item) =>
              item.id == reply.id &&
              !item.isRecalled &&
              item.replyTo?.id == source.id &&
              item.replyTo?.isRecalled == false,
        )) {
      return;
    }
    _highlightTimer?.cancel();
    final target = _incoming[source.id]?.currentContext;
    setState(() {
      _highlight = source.id;
      if (target == null) {
        // 跨越惰性列表时直接用目标消息作为 Sliver 中心，不逐屏滚过未读内容。
        _jumpAnchor = source.id;
        _scrollKey = UniqueKey();
        _isNearBottom = false;
        _awayFromAnchor = state.unreadAnchor != source.id;
      }
    });
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(target, alignment: 0.5);
    }
    if (!mounted) return;
    _highlightTimer = Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _highlight = null);
    });
  }

  void _resetAnchor() {
    if (_jumpAnchor == null) {
      controller.jumpTo(0);
      return;
    }
    setState(() {
      _jumpAnchor = null;
      _scrollKey = UniqueKey();
      _awayFromAnchor = false;
      _isNearBottom = state.unreadAnchor == null;
    });
  }

  // Sliver 也构建屏幕外的缓存项，不能把 build 当作已读。
  void _scheduleVisibleRead() {
    if (_readScheduled || widget.onVisible == null) return;
    _readScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readScheduled = false;
      if (!mounted ||
          !controller.hasClients ||
          controller.position.isScrollingNotifier.value ||
          ModalRoute.isCurrentOf(context) == false ||
          !TickerMode.getValuesNotifier(context).value.enabled ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      final viewport = context.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;
      _incoming.removeWhere((_, key) => key.currentContext == null);
      String? visibleQuote;
      String? latest;
      for (final message in state.messages.reversed) {
        final box = _incoming[message.id]?.currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final y = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
        if (y >= viewport.size.height || y + box.size.height <= 0) continue;
        if (message.replyTo?.isRecalled == false) visibleQuote = message.id;
        if (latest == null &&
            message.senderId == state.conversation?.otherUser.id &&
            (y >= 0 && y + box.size.height <= viewport.size.height ||
                box.size.height > viewport.size.height &&
                    y <= 0 &&
                    y + box.size.height >= viewport.size.height)) {
          latest = message.id;
        }
      }
      widget.onVisibleQuote?.call(visibleQuote);
      if (latest != null) widget.onVisible?.call(latest);
    });
  }

  DirectConversationState get state => widget.state;
  ScrollController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.addListener(_handleScroll);
  }

  @override
  void didUpdateWidget(covariant DirectMessageTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_handleScroll);
      controller.addListener(_handleScroll);
    }
    _handleTimelineUpdate(oldWidget.state, state);
  }

  @override
  void dispose() {
    controller.removeListener(_handleScroll);
    _highlightTimer?.cancel();
    super.dispose();
  }

  void _handleScroll() {
    if (!controller.hasClients) return;
    _scheduleVisibleRead();
    final away =
        _center != null &&
        (_jumpAnchor != null && _jumpAnchor != state.unreadAnchor ||
            controller.offset.abs() > _followThreshold);
    final nearBottom = _isAtLatestEdge();
    if (away == _awayFromAnchor &&
        nearBottom == _isNearBottom &&
        (!nearBottom || _unseenIncomingCount == 0)) {
      return;
    }
    setState(() {
      _awayFromAnchor = away;
      _isNearBottom = nearBottom;
      if (nearBottom) _unseenIncomingCount = 0;
    });
  }

  void _handleTimelineUpdate(
    DirectConversationState previous,
    DirectConversationState current,
  ) {
    final before = previous.messages;
    final after = current.messages;
    if (after.isEmpty ||
        previous.newerAfter != null ||
        _sameMessageOrder(before, after)) {
      return;
    }
    if (before.isEmpty) {
      _scheduleJumpToBottom();
      return;
    }

    final previousFirstIndex = after.indexWhere(
      (message) => message.id == before.first.id,
    );
    final prepended = previousFirstIndex > 0 && after.last.id == before.last.id;
    if (prepended) {
      return;
    }

    final previousLastIndex = after.indexWhere(
      (message) => message.id == before.last.id,
    );
    if (previousLastIndex < 0) {
      final replacedOptimistic =
          before.last.clientRequestId != null &&
          after.any(
            (message) => message.clientRequestId == before.last.clientRequestId,
          );
      final nearBottomNow = controller.hasClients
          ? _isAtLatestEdge()
          : _isNearBottom;
      if (replacedOptimistic && nearBottomNow) _scheduleJumpToBottom();
      return;
    }
    if (previousLastIndex == after.length - 1) return;
    final appended = after.sublist(previousLastIndex + 1);
    final conversation = current.conversation;
    if (conversation == null) return;
    final hasOwnMessage = appended.any(
      (message) => message.isMine(conversation.otherUser.id),
    );
    final incomingCount = appended
        .where((message) => !message.isMine(conversation.otherUser.id))
        .length;
    final nearBottomNow = controller.hasClients
        ? _isAtLatestEdge()
        : _isNearBottom;
    if (nearBottomNow || hasOwnMessage) {
      _scheduleJumpToBottom();
      return;
    }
    if (incomingCount > 0) {
      setState(() => _unseenIncomingCount += incomingCount);
    }
  }

  bool _sameMessageOrder(
    List<DirectMessage> before,
    List<DirectMessage> after,
  ) {
    if (before.length != after.length) return false;
    for (var index = 0; index < before.length; index += 1) {
      if (before[index].id != after[index].id) return false;
    }
    return true;
  }

  void _scheduleJumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !controller.hasClients) return;
      _jumpToBottom();
      if (_unseenIncomingCount != 0 || !_isNearBottom) {
        setState(() {
          _unseenIncomingCount = 0;
          _isNearBottom = true;
        });
      }
    });
  }

  void _jumpToBottom() {
    if (!controller.hasClients) return;
    if (_jumpAnchor != null && state.unreadAnchor == null) {
      _resetAnchor();
      return;
    }
    controller.jumpTo(
      _center != null
          ? controller.position.maxScrollExtent
          : controller.position.minScrollExtent,
    );
  }

  bool _isAtLatestEdge() {
    final position = controller.position;
    if (_center != null) {
      return position.extentAfter <= _followThreshold;
    }
    return position.pixels - position.minScrollExtent <= _followThreshold;
  }

  bool _timeBreak(DirectMessage before, DirectMessage after) =>
      !DateUtils.isSameDay(
        before.createdAt.toLocal(),
        after.createdAt.toLocal(),
      ) ||
      after.createdAt.difference(before.createdAt) >=
          const Duration(minutes: 5);

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final conversation = state.conversation!;
    final headerCount = state.hasMore || state.transientFailure != null ? 1 : 0;
    if (state.messages.isEmpty && headerCount == 0) {
      return ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(tokens.space24),
        children: const [
          WenyouEmptyState(
            icon: WenyouIconIds.navigationMessages,
            title: '暂无可显示消息',
          ),
        ],
      );
    }
    Widget reverseItem(BuildContext context, int index) {
      if (index == state.messages.length && headerCount == 1) {
        return Padding(
          padding: EdgeInsets.only(bottom: tokens.space12),
          child: WenyouLoadMoreControl(
            hasMore: state.hasMore,
            isLoading: state.isLoadingOlder,
            failure: state.hasMore ? state.transientFailure : null,
            onLoadMore: widget.onLoadOlder,
            showEndLabel: false,
            loadMoreLabel: '查看更早消息',
            retryLabel: '重试加载',
            loadMoreKey: const Key('direct-conversation-load-older'),
            retryKey: const Key('direct-conversation-load-older-retry'),
          ),
        );
      }
      final messageIndex = state.messages.length - index - 1;
      final message = state.messages[messageIndex];
      final previous = messageIndex == 0
          ? null
          : state.messages[messageIndex - 1];
      final next = messageIndex == state.messages.length - 1
          ? null
          : state.messages[messageIndex + 1];
      final mine = message.isMine(conversation.otherUser.id);
      final canRecall =
          mine &&
          message.deliveryState == DirectMessageDeliveryState.sent &&
          !message.isRecalled &&
          widget.now.difference(message.createdAt.toLocal()) <=
              const Duration(minutes: 10);
      final showTime = previous == null || _timeBreak(previous, message);
      final groupEnds =
          next == null ||
          next.senderId != message.senderId ||
          next.id == state.unreadAnchor ||
          _timeBreak(message, next);
      final bottomSpacing = next == null
          ? tokens.space12
          : groupEnds
          ? tokens.space16
          : tokens.space8;
      return Padding(
        key: ValueKey('direct-message-item-${message.id}'),
        padding: EdgeInsets.only(bottom: bottomSpacing),
        child: Column(
          children: [
            if (message.id == state.unreadAnchor)
              Padding(
                padding: EdgeInsets.symmetric(vertical: tokens.space8),
                child: Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: tokens.space8),
                      child: Text(
                        '以下为未读消息',
                        style: Theme.of(context).textTheme.wenyouCaptionEmphasis
                            .copyWith(color: tokens.brandForeground),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
              ),
            if (showTime) ...[
              WenyouTimeText(
                value: message.createdAt,
                reference: widget.now,
                semanticsPrefix: '消息时间：',
                style: Theme.of(context).textTheme.wenyouUtilityCaption,
              ),
              SizedBox(height: tokens.space8),
            ],
            KeyedSubtree(
              key:
                  !message.isOptimistic &&
                      (widget.onVisible != null || widget.onLocateQuote != null)
                  ? _incoming.putIfAbsent(message.id, () => GlobalKey())
                  : null,
              child: DirectMessageBubble(
                key: ValueKey('direct-message-${message.id}'),
                message: message,
                highlighted: _highlight == message.id && !message.isRecalled,
                locating: _locating == message.id,
                onLocateQuote:
                    widget.onLocateQuote != null &&
                        !message.isOptimistic &&
                        message.replyTo?.isRecalled == false
                    ? () => _locate(message)
                    : null,
                mine: mine,
                hideIncomingRequestImage:
                    conversation.isIncomingRequest && !mine,
                canRecall: canRecall,
                isRecalling:
                    state.action == DirectConversationAction.recalling &&
                    state.actionTargetId == message.id,
                isGroupEnd: groupEnds,
                failure: state.sendFailures[message.id],
                pendingMedia: state.pendingMedia[message.id],
                onRetry: message.canRetryDelivery
                    ? () => widget.onRetryMessage(message.id)
                    : null,
                onAbandon: message.canRetryDelivery
                    ? () => widget.onAbandonFailedMessage(message.id)
                    : null,
                onRecall: () => widget.onRecall(message),
                onReply:
                    widget.onReply == null ||
                        message.isOptimistic ||
                        message.isRecalled
                    ? null
                    : () => widget.onReply?.call(message.id),
                onReport: widget.onReportMessage,
              ),
            ),
          ],
        ),
      );
    }

    final count = state.messages.length;
    final anchorIndex = _center == null
        ? -1
        : state.messages.indexWhere((message) => message.id == _center);
    final padding = EdgeInsets.symmetric(horizontal: tokens.space12);
    _scheduleVisibleRead();
    return Stack(
      children: [
        NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _scheduleVisibleRead();
            return false;
          },
          child: anchorIndex < 0
              ? ListView.builder(
                  key: _scrollKey,
                  controller: controller,
                  addAutomaticKeepAlives: false,
                  reverse: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    tokens.space12,
                    tokens.space12,
                    tokens.space12,
                    tokens.space24,
                  ),
                  itemCount: headerCount + count,
                  itemBuilder: reverseItem,
                )
              : CustomScrollView(
                  key: _scrollKey,
                  controller: controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  center: _anchorKey,
                  slivers: [
                    SliverPadding(
                      padding: padding,
                      sliver: SliverList.builder(
                        addAutomaticKeepAlives: false,
                        itemCount: anchorIndex + headerCount,
                        itemBuilder: (context, index) =>
                            reverseItem(context, count - anchorIndex + index),
                      ),
                    ),
                    SliverPadding(
                      key: _anchorKey,
                      padding: padding,
                      sliver: SliverList.builder(
                        addAutomaticKeepAlives: false,
                        itemCount: count - anchorIndex,
                        itemBuilder: (context, index) => reverseItem(
                          context,
                          count - anchorIndex - 1 - index,
                        ),
                      ),
                    ),
                    if (state.newerAfter != null)
                      SliverToBoxAdapter(
                        child: WenyouLoadMoreControl(
                          hasMore: true,
                          isLoading: state.loadingNewer,
                          onLoadMore: widget.onLoadNewer,
                          loadMoreLabel: '查看更新消息',
                          loadMoreKey: const Key(
                            'direct-conversation-load-newer',
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(child: SizedBox(height: tokens.space24)),
                  ],
                ),
        ),
        if (_awayFromAnchor && anchorIndex >= 0 && state.unreadAnchor != null)
          Positioned(
            top: tokens.space4,
            right: tokens.space12,
            child: FilledButton.tonal(
              key: const Key('direct-conversation-back-unread'),
              onPressed: _resetAnchor,
              child: const Text('回到首条未读'),
            ),
          ),
        if (_unseenIncomingCount > 0 ||
            _jumpAnchor != null && state.unreadAnchor == null && !_isNearBottom)
          Positioned(
            right: tokens.space12,
            bottom: tokens.space8,
            child: FilledButton.tonalIcon(
              key: const Key('direct-conversation-new-messages'),
              onPressed: _jumpToBottom,
              icon: const WenyouIcon(WenyouIconIds.navigationDown, size: 18),
              label: Text(
                _unseenIncomingCount == 0
                    ? '回到最新'
                    : '$_unseenIncomingCount 条新消息',
              ),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                elevation: 2,
              ),
            ),
          ),
      ],
    );
  }
}
