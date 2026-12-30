import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_anchored_popover.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_conversation_timeline.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_notice.dart';
import 'package:wenyousite_mobile/features/direct_messages/presentation/direct_message_widgets.dart';
import 'package:wenyousite_mobile/features/media/domain/media_upload_models.dart';

class DirectConversationPage extends ConsumerStatefulWidget {
  const DirectConversationPage({
    required this.conversationId,
    this.onReportMessage,
    super.key,
  });

  final String conversationId;
  final DirectMessageReportCallback? onReportMessage;

  @override
  ConsumerState<DirectConversationPage> createState() =>
      _DirectConversationPageState();
}

class _DirectConversationPageState extends ConsumerState<DirectConversationPage>
    with WidgetsBindingObserver {
  final _scrollController = ScrollController(keepScrollOffset: false);
  Timer? _clockTimer;
  var _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clockTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(
      directConversationControllerProvider(widget.conversationId).notifier,
    );
    switch (state) {
      case AppLifecycleState.resumed:
        notifier.resumePolling();
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        notifier.pausePolling();
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(directMessagesEnabledProvider);
    if (!enabled) return const _DirectConversationUnavailablePage();
    final provider = directConversationControllerProvider(
      widget.conversationId,
    );
    final state = ref.watch(provider);
    final notifier = ref.read(provider.notifier);
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: _buildAppBar(context, state, notifier),
      body: switch (state.phase) {
        DirectConversationPhase.loading => const WenyouPageBody(
          maxWidth: 600,
          child: WenyouDetailSkeleton(label: '正在加载私聊会话'),
        ),
        DirectConversationPhase.failed => _ConversationFailure(
          state: state,
          onRetry: notifier.loadInitial,
        ),
        DirectConversationPhase.ready => _ReadyConversation(
          key: ObjectKey(notifier),
          notifier: notifier,
          state: state,
          now: _now,
          scrollController: _scrollController,
          onRefresh: notifier.refresh,
          onLoadOlder: notifier.loadOlder,
          onSend: notifier.send,
          onRetryMessage: notifier.retryMessage,
          onAbandonFailedMessage: notifier.abandonFailedMessage,
          onAccept: () => _handleRequest(context, notifier, accept: true),
          onDecline: () => _handleRequest(context, notifier, accept: false),
          onRecall: (message) => _recall(context, notifier, message),
          onReportMessage: widget.onReportMessage,
        ),
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    DirectConversationState state,
    DirectConversationController notifier,
  ) {
    final conversation = state.conversation;
    final canArchive =
        conversation != null &&
        (conversation.status == DirectConversationStatus.accepted ||
            conversation.isOutgoingRequest);
    return AppBar(
      titleSpacing: 0,
      title: conversation == null
          ? const Text('私聊')
          : InkWell(
              key: const Key('direct-conversation-open-user'),
              onTap: () => context.pushNamed(
                'user-profile',
                pathParameters: {'userId': conversation.otherUser.id},
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DirectMessageAvatar(user: conversation.otherUser, size: 34),
                  SizedBox(width: context.wenyouTokens.space8),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          conversation.otherUser.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.wenyouCompactTitle,
                        ),
                        if (_conversationSubtitle(conversation)
                            case final subtitle?)
                          Text(
                            subtitle,
                            style: Theme.of(context).textTheme.wenyouCaption,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      actions: [
        if (canArchive)
          WenyouAnchoredActionBubble<_ConversationMenuAction>(
            placement: WenyouPopoverPlacement.below,
            alignment: WenyouPopoverAlignment.end,
            semanticLabel: '更多会话操作',
            onSelected: (_) => _toggleArchive(context, notifier, conversation),
            actions: [
              WenyouPopoverAction(
                value: _ConversationMenuAction.toggleArchive,
                icon: conversation.archivedAt == null
                    ? WenyouIconIds.actionArchive
                    : WenyouIconIds.actionUnarchive,
                label: conversation.archivedAt == null ? '归档' : '移回',
                semanticsLabel: conversation.archivedAt == null
                    ? '归档会话'
                    : '移回会话列表',
              ),
            ],
            anchorBuilder: (context, handle) => IconButton(
              key: const Key('direct-conversation-archive'),
              tooltip: '更多会话操作',
              onPressed: state.isMutating || state.isRefreshing
                  ? null
                  : handle.toggle,
              icon: const WenyouIcon(WenyouIconIds.actionMore),
            ),
          ),
      ],
    );
  }

  Future<void> _toggleArchive(
    BuildContext context,
    DirectConversationController notifier,
    DirectConversation conversation,
  ) async {
    final archived = conversation.archivedAt == null;
    final succeeded = await notifier.toggleArchive();
    if (!context.mounted || !succeeded) return;
    showDirectMessageNotice(context, archived ? '会话已归档。' : '会话已移回主列表。');
  }

  Future<void> _handleRequest(
    BuildContext context,
    DirectConversationController notifier, {
    required bool accept,
  }) async {
    if (!accept) {
      final confirmed = await showWenyouConfirmationDialog(
        context: context,
        title: '拒绝消息请求？',
        message: '拒绝后首条消息会被删除，对方不能再次主动向你发起请求。',
        confirmLabel: '确认拒绝',
        cancelLabel: '取消',
        confirmKey: const Key('direct-conversation-decline-confirm'),
        tone: WenyouConfirmationTone.destructive,
      );
      if (confirmed != true || !context.mounted) return;
    }
    final succeeded = await notifier.handleRequest(accept: accept);
    if (!context.mounted || !succeeded) return;
    showDirectMessageNotice(context, accept ? '已接受消息请求。' : '已拒绝消息请求。');
  }

  Future<void> _recall(
    BuildContext context,
    DirectConversationController notifier,
    DirectMessage message,
  ) async {
    final pending =
        ref
            .read(directConversationControllerProvider(widget.conversationId))
            .conversation
            ?.status ==
        DirectConversationStatus.pending;
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '撤回消息？',
      message: pending ? '撤回首条消息会同时取消这次消息请求。' : '撤回后双方只会看到撤回提示。',
      confirmLabel: '确认撤回',
      cancelLabel: '取消',
      confirmKey: const Key('direct-conversation-recall-confirm'),
      tone: WenyouConfirmationTone.destructive,
    );
    if (!confirmed ||
        !context.mounted ||
        !identical(
          ref.read(
            directConversationControllerProvider(
              widget.conversationId,
            ).notifier,
          ),
          notifier,
        )) {
      return;
    }
    final succeeded = await notifier.recall(message.id, now: _now);
    if (!context.mounted || !succeeded) return;
    final canceled = ref
        .read(directConversationControllerProvider(widget.conversationId))
        .conversationCanceled;
    if (canceled) {
      showDirectMessageNotice(context, '消息请求已取消。');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutePaths.directMessages);
      }
      return;
    }
    showDirectMessageNotice(context, '消息已撤回。');
  }
}

class _ReadyConversation extends StatelessWidget {
  const _ReadyConversation({
    super.key,
    required this.notifier,
    required this.state,
    required this.now,
    required this.scrollController,
    required this.onRefresh,
    required this.onLoadOlder,
    required this.onSend,
    required this.onRetryMessage,
    required this.onAbandonFailedMessage,
    required this.onAccept,
    required this.onDecline,
    required this.onRecall,
    this.onReportMessage,
  });

  final DirectConversationState state;
  final DirectConversationController notifier;
  final DateTime now;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadOlder;
  final Future<bool> Function({
    String? content,
    String? mediaId,
    MediaUploadInput? mediaInput,
    String? stickerAssetId,
  })
  onSend;
  final ValueChanged<String> onRetryMessage;
  final ValueChanged<String> onAbandonFailedMessage;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final ValueChanged<DirectMessage> onRecall;
  final DirectMessageReportCallback? onReportMessage;

  @override
  Widget build(BuildContext context) {
    final conversation = state.conversation!;
    final tokens = context.wenyouTokens;
    return Column(
      children: [
        if (conversation.isIncomingRequest)
          _IncomingRequestPanel(
            state: state,
            onAccept: onAccept,
            onDecline: onDecline,
          ),
        if (state.transientFailure != null && state.failedDraft == null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.space12,
              tokens.space8,
              tokens.space12,
              0,
            ),
            child: WenyouStatusBanner(
              key: const Key('direct-conversation-action-failure'),
              tone: WenyouStatusTone.error,
              message: directMessageFailureText(state.transientFailure!),
              detail: wenyouFailureDetail(
                state.transientFailure,
                treatAsWrite: true,
              ),
            ),
          ),
        Expanded(
          child: WenyouRefreshIndicator(
            onRefresh: onRefresh,
            child: DirectMessageTimeline(
              onLocateQuote: notifier.readingAndMessages
                  ? notifier.locateQuote
                  : null,
              onVisibleQuote: notifier.observeQuote,
              onVisible: notifier.readingAndMessages
                  ? notifier.markVisible
                  : null,
              onReply:
                  notifier.readingAndMessages &&
                      conversation.canSend &&
                      conversation.status == DirectConversationStatus.accepted
                  ? notifier.selectReply
                  : null,
              onLoadNewer: notifier.loadNewer,
              state: state,
              now: now,
              controller: scrollController,
              onLoadOlder: onLoadOlder,
              onRecall: onRecall,
              onRetryMessage: onRetryMessage,
              onAbandonFailedMessage: onAbandonFailedMessage,
              onReportMessage: onReportMessage,
            ),
          ),
        ),
        if (conversation.canSend && state.replyToId != null)
          Material(
            color: tokens.softPanel,
            child: Padding(
              padding: EdgeInsets.only(left: tokens.space12),
              child: Row(
                children: [
                  const WenyouIcon(WenyouIconIds.editorQuote),
                  SizedBox(width: tokens.space8),
                  Expanded(
                    child: Text(
                      state.replySource == null
                          ? '引用已失效，请取消引用'
                          : formatInternalReferencePreview(
                              state.replySource!.content ??
                                  (state.replySource!.media?.isSticker == true
                                      ? '表情'
                                      : '图片'),
                            ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.wenyouCaption,
                    ),
                  ),
                  IconButton(
                    tooltip: '取消引用',
                    icon: const WenyouIcon(WenyouIconIds.actionClose),
                    onPressed: () => notifier.selectReply(null),
                  ),
                ],
              ),
            ),
          ),
        if (conversation.canSend)
          DirectMessageComposer(
            optimistic: true,
            disabled:
                (state.replyToId != null && state.replySource == null) ||
                state.isMutating &&
                    state.action != DirectConversationAction.sending,
            onSend: ({content, mediaId, mediaInput, stickerAssetId}) => onSend(
              content: content,
              mediaId: mediaId,
              mediaInput: mediaInput,
              stickerAssetId: stickerAssetId,
            ),
          )
        else
          _SendingUnavailable(conversation: conversation),
      ],
    );
  }
}

class _IncomingRequestPanel extends StatelessWidget {
  const _IncomingRequestPanel({
    required this.state,
    required this.onAccept,
    required this.onDecline,
  });

  final DirectConversationState state;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Material(
      color: tokens.accentedBackground,
      child: Padding(
        padding: EdgeInsets.all(tokens.space12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('消息请求', style: Theme.of(context).textTheme.wenyouCompactTitle),
            SizedBox(height: tokens.space8),
            Row(
              children: [
                Expanded(
                  child: WenyouAsyncButton(
                    key: const Key('direct-conversation-decline'),
                    label: '拒绝',
                    isLoading:
                        state.action == DirectConversationAction.declining,
                    onPressed: state.isMutating ? null : onDecline,
                    variant: WenyouAsyncButtonVariant.outlined,
                  ),
                ),
                SizedBox(width: tokens.space12),
                Expanded(
                  child: WenyouAsyncButton(
                    key: const Key('direct-conversation-accept'),
                    label: '接受',
                    isLoading:
                        state.action == DirectConversationAction.accepting,
                    onPressed: state.isMutating ? null : onAccept,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SendingUnavailable extends StatelessWidget {
  const _SendingUnavailable({required this.conversation});

  final DirectConversation conversation;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Material(
      color: tokens.softPanel,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(tokens.space16),
          child: Text(
            _sendingDisabledReason(conversation),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.wenyouCaption,
          ),
        ),
      ),
    );
  }
}

class _ConversationFailure extends StatelessWidget {
  const _ConversationFailure({required this.state, required this.onRetry});

  final DirectConversationState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WenyouPageBody(
      maxWidth: 600,
      child: WenyouRetryFailure(
        panel: true,
        icon: state.failure?.httpStatus == 404
            ? WenyouIconIds.navigationMessages
            : WenyouIconIds.statusOffline,
        title: state.failure?.httpStatus == 404 ? '会话不可访问' : '私聊会话加载失败',
        message: state.failure == null
            ? '请稍后重试。'
            : directMessageFailureText(state.failure!),
        failure: state.failure,
        retryKey: const Key('direct-conversation-retry'),
        onRetry: onRetry,
        retryLabel: '重试',
      ),
    );
  }
}

class _DirectConversationUnavailablePage extends StatelessWidget {
  const _DirectConversationUnavailablePage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('私聊')),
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

enum _ConversationMenuAction { toggleArchive }

String? _conversationSubtitle(DirectConversation conversation) {
  if (conversation.isIncomingRequest) return '发来的消息请求';
  if (conversation.isOutgoingRequest) return '等待对方接受';
  if (conversation.isBlocked) return '互动受限';
  if (conversation.otherUser.isDeactivated) return '已注销用户';
  return null;
}

String _sendingDisabledReason(DirectConversation conversation) {
  if (conversation.isIncomingRequest) return '请先接受或拒绝这条消息请求。';
  if (conversation.isOutgoingRequest) return '对方接受消息请求后才能继续发送。';
  if (conversation.isBlocked) return '你们之间存在拉黑关系，暂时无法查看或发送消息。';
  if (conversation.otherUser.isDeactivated) return '该用户已注销，历史消息仅供查看。';
  return switch (conversation.status) {
    DirectConversationStatus.declined => '该消息请求已被拒绝。',
    DirectConversationStatus.canceled => '该消息请求已取消。',
    DirectConversationStatus.unknown => '这段会话暂时无法显示。',
    _ => '当前无法发送消息。',
  };
}
