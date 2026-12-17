import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_member_management_controller.dart';

Future<void> showThreadPlayerExitSheet({
  required BuildContext context,
  required String threadId,
  required Future<void> Function() onExited,
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: wenyouOverlayMotion(context, sheet: true),
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final tokens = sheetContext.wenyouTokens;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.space16,
            0,
            tokens.space16,
            tokens.space16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '玩家身份',
                style: Theme.of(sheetContext).textTheme.wenyouOverlayTitle,
              ),
              SizedBox(height: tokens.space4),
              Text(
                '退出后会从“我参与的”主题中移除。',
                style: Theme.of(
                  sheetContext,
                ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
              ),
              ThreadMembershipControls(
                threadId: threadId,
                canExitPlayer: true,
                onExited: () async {
                  await onExited();
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

class ThreadMembershipControls extends ConsumerWidget {
  const ThreadMembershipControls({
    required this.threadId,
    required this.canExitPlayer,
    required this.onExited,
    super.key,
  });

  final String threadId;
  final bool canExitPlayer;
  final Future<void> Function() onExited;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!canExitPlayer) return const SizedBox.shrink();
    final provider = threadPlayerExitControllerProvider(threadId);
    final state = ref.watch(provider);
    final tokens = context.wenyouTokens;
    return Padding(
      padding: EdgeInsets.only(top: tokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WenyouAsyncButton(
            key: const Key('thread-player-exit'),
            label: '退出玩家身份',
            isLoading: state.isSubmitting,
            onPressed: state.isSubmitting
                ? null
                : () => _confirmAndExit(context, ref),
            loadingLabel: '正在退出',
            icon: WenyouIconIds.actionLogout,
            variant: WenyouAsyncButtonVariant.outlined,
          ),
          if (state.failure != null) ...[
            SizedBox(height: tokens.space12),
            WenyouStatusBanner(
              key: const Key('thread-player-exit-failure'),
              tone: WenyouStatusTone.error,
              message: state.failure!.userMessage,
              detail: wenyouFailureDetail(state.failure, treatAsWrite: true),
              action: TextButton(
                key: const Key('thread-player-exit-retry'),
                onPressed: state.isSubmitting
                    ? null
                    : () => _exit(context, ref),
                child: const Text('重试退出'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmAndExit(BuildContext context, WidgetRef ref) async {
    final confirmed = await showWenyouConfirmationDialog(
      context: context,
      title: '退出玩家身份？',
      message: '退出后会从“我参与的”主题中移除，并取消其他用户对你在本帖发言的订阅。',
      confirmLabel: '确认退出',
      cancelLabel: '取消',
      confirmKey: const Key('thread-player-exit-confirm'),
    );
    if (confirmed == true && context.mounted) await _exit(context, ref);
  }

  Future<void> _exit(BuildContext context, WidgetRef ref) async {
    final succeeded = await ref
        .read(threadPlayerExitControllerProvider(threadId).notifier)
        .exit();
    if (!context.mounted || !succeeded) return;
    showWenyouSnackBar(context, '已退出玩家身份。', tone: WenyouSnackBarTone.success);
    await onExited();
  }
}
