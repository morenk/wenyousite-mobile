import 'package:wenyousite_mobile/core/models/cursor_page.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_pending_media.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_repository_ports.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_state_helpers.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_states.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

/// 手动刷新命中不相交的末页时，先从已接收的位置补齐中间窗口。
/// 本人刚发出的消息不能作为上次拉取位置，否则会跳过并发收到的消息。
Future<List<DirectMessage>?> bridgeDirectWindow(
  DirectMessageRepository repository,
  DirectConversation conversation,
  String? through,
  CursorPage<DirectMessage> latest,
  bool Function() current,
) async {
  if (through == null ||
      !latest.hasMore ||
      latest.items.isEmpty ||
      latest.items.any((message) => message.id == through)) {
    return latest.items;
  }
  final boundary = latest.items.first;
  final collected = <DirectMessage>[];
  final visited = <String>{};
  var after = through;
  while (current()) {
    if (!visited.add(after)) {
      throw const ApiFailure.invalidResponse(
        diagnosticCode: 'DM_NEWER_WINDOW_STALLED',
      );
    }
    final page = await repository.fetchMessages(
      conversationId: conversation.id,
      after: after,
      limit: 50,
    );
    if (!current()) return null;
    validateDirectMessageParticipants(conversation, page.items);
    collected.addAll(page.items);
    if (!page.hasMore ||
        page.items.isEmpty ||
        compareDirectMessages(page.items.last, boundary) >= 0) {
      break;
    }
    after = page.items.last.id;
  }
  return mergeDirectMessages(latest.items, collected);
}

/// 历史页使用服务给出的游标，正向窗口使用消息标识。不能互换，也不能把
/// 末页与尚未抵达末页的正向窗口直接相连。
Future<CursorPage<DirectMessage>?> fetchEarlierDirectMessages(
  DirectMessageRepository repository,
  DirectConversationState before,
  bool Function() current, {
  bool singlePage = false,
}) async {
  final conversation = before.conversation;
  if (conversation == null) {
    throw const ApiFailure(
      source: FailureSource.device,
      reason: FailureReason.conflict,
      recoveryAction: FailureRecoveryAction.reopen,
      diagnosticCode: 'DM_CONVERSATION_MISSING',
    );
  }
  final oldest = before.messages.firstOrNull;
  final visited = <String?>{};
  var cursor = before.cursor;
  while (current()) {
    if (!visited.add(cursor)) {
      throw const ApiFailure.invalidResponse(
        diagnosticCode: 'DM_EARLIER_WINDOW_STALLED',
      );
    }
    final page = await repository.fetchMessages(
      conversationId: conversation.id,
      cursor: cursor,
      limit: before.unreadAnchor == null ? 30 : 50,
    );
    if (!current()) return null;
    validateDirectMessageParticipants(conversation, page.items);
    if (page.hasMore &&
        (page.cursor == null || visited.contains(page.cursor))) {
      throw const ApiFailure.invalidResponse(
        diagnosticCode: 'DM_EARLIER_WINDOW_STALLED',
      );
    }
    if (oldest == null || before.unreadAnchor == null) return page;
    final earlier = page.items
        .where((item) => compareDirectMessages(item, oldest) < 0)
        .toList(growable: false);
    // 首条未读可能远早于最新一页。引用定位的请求预算也包含这些重叠页。
    if (singlePage || earlier.isNotEmpty || !page.hasMore) {
      return CursorPage(
        items: earlier,
        cursor: page.cursor,
        hasMore: page.hasMore,
      );
    }
    cursor = page.cursor;
  }
  return null;
}

/// 增量查询不会返回已加载消息的撤回状态。仅复核可见引用或输入区选择的
/// 原消息，使用已有记录的交集，不引入跨页空档。
Future<List<DirectMessage>> fetchDirectQuoteWindow(
  DirectMessageRepository repository,
  DirectConversationState state,
  String first, {
  int limit = 50,
}) async {
  final conversation = state.conversation!;
  final page = await repository.fetchMessages(
    conversationId: conversation.id,
    fromMessageId: first,
    limit: limit,
  );
  validateDirectMessageParticipants(conversation, page.items);
  if (page.items.firstOrNull?.id != first) {
    throw const ApiFailure(
      reason: FailureReason.notFound,
      recoveryAction: FailureRecoveryAction.reopen,
      diagnosticCode: 'DM_REPLY_INACCESSIBLE',
    );
  }
  final existing = state.messages.map((item) => item.id).toSet();
  return page.items
      .where((item) => existing.contains(item.id))
      .toList(growable: false);
}
