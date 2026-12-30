import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_states.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

bool isDirectConversationInaccessible(ApiFailure failure) =>
    failure.httpStatus == 404 ||
    failure.httpStatus == 403 ||
    failure.reason == FailureReason.notFound ||
    failure.reason == FailureReason.permissionDenied;

DirectConversationState directConversationReadFailure(
  DirectConversationState current,
  ApiFailure failure,
) => isDirectConversationInaccessible(failure)
    ? DirectConversationState(
        phase: DirectConversationPhase.failed,
        failure: failure,
      )
    : current.copyWith(
        isRefreshing: false,
        isLoadingOlder: false,
        transientFailure: failure,
      );

List<DirectMessage> mergeDirectMessages(
  Iterable<DirectMessage> current,
  Iterable<DirectMessage> incoming,
) {
  final byId = <String, DirectMessage>{};
  final recalled = <String>{};
  void observe(DirectMessage message) {
    if (message.isRecalled) recalled.add(message.id);
    final quote = message.replyTo;
    if (quote != null && quote.isRecalled) recalled.add(quote.id);
  }

  for (final message in current) {
    observe(message);
    byId[message.id] = message;
  }
  for (final message in incoming) {
    observe(message);
    // 撤回不可逆。旧窗口或重叠分页不应让已清除的消息正文和媒体重新出现。
    if (byId[message.id]?.isRecalled == true && !message.isRecalled) continue;
    byId[message.id] = message;
  }
  // 引用页可能先于原消息返回撤回状态。两边都清除，迟到的正文和引用不能恢复。
  final merged = byId.values.map((message) {
    if (recalled.contains(message.id)) {
      return message.asRecalled(message.recalledAt);
    }
    final quote = message.replyTo;
    return quote != null && recalled.contains(quote.id)
        ? message.copyWith(replyTo: quote.recalled)
        : message;
  }).toList()..sort(compareDirectMessages);
  return List.unmodifiable(merged);
}

int compareDirectMessages(DirectMessage left, DirectMessage right) {
  final byTime = left.createdAt.compareTo(right.createdAt);
  return byTime != 0 ? byTime : left.id.compareTo(right.id);
}
