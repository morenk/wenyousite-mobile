import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_snack_bar.dart';

const directMessageNoticeComposerClearance = 88.0;

String directMessageFailureText(ApiFailure failure) {
  final message = switch (failure.diagnosticCode) {
    'DM_UNREAD_POSITION_CHANGED' => '未读位置已变化，请重新加载。',
    'DM_NEWER_WINDOW_STALLED' => '新消息加载失败，请重试。',
    'DM_EARLIER_WINDOW_STALLED' => '更早消息加载失败，请重试。',
    'DM_CONVERSATION_MISSING' => '会话加载失败，请重新打开。',
    'DM_REPLY_EXPIRED' => '引用已失效，请重新选择。',
    'DM_PENDING_REPLY_EXPIRED' => '引用已失效，请删除这条未发出的消息后重新发送。',
    'DM_REPLY_INACCESSIBLE' => '引用已不可查看，请重新打开会话。',
    'DM_INITIAL_REPLY_UNSUPPORTED' => '首条消息不能引用其他消息。',
    'DM_WINDOW_ARGUMENTS_CONFLICT' => '消息加载失败，请重新加载。',
    _ => null,
  };
  return UserFacingFailure.fromApi(failure, message: message).message;
}

void showDirectMessageNotice(
  BuildContext context,
  String message, {
  WenyouSnackBarPacing pacing = WenyouSnackBarPacing.brief,
  WenyouSnackBarTone tone = WenyouSnackBarTone.success,
}) {
  final mediaQuery = MediaQuery.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.showWenyouSnackBar(
    message,
    pacing: pacing,
    tone: tone,
    key: const Key('direct-message-floating-notice'),
    behavior: SnackBarBehavior.floating,
    margin: EdgeInsets.fromLTRB(
      16,
      16,
      16,
      mediaQuery.viewInsets.bottom +
          mediaQuery.padding.bottom +
          directMessageNoticeComposerClearance,
    ),
  );
}
