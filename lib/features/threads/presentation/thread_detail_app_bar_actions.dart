import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_actions.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_anchored_popover.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_snack_bar.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

enum ThreadDetailAppBarAction { editBody, manage, tip, report, exitPlayer }

List<Widget> buildThreadDetailAppBarActions({
  required String threadId,
  required ThreadDetailState state,
  required VoidCallback onSearch,
  required ThreadLatestPostRequest latestRequest,
  required Future<void> Function(ThreadLatestPostModel) onLatestTarget,
  required ValueChanged<ThreadDetailAppBarAction> onSelected,
}) {
  final detail = state.detail;
  return [
    IconButton(
      key: const Key('thread-detail-search'),
      tooltip: '搜索主题内容',
      onPressed: onSearch,
      icon: const WenyouIcon(WenyouIconIds.actionSearch),
    ),
    ThreadLatestPostAction(
      request: latestRequest,
      threadId: threadId,
      detail: detail,
      available: (detail?.postCount ?? 0) > 0 || state.floors.isNotEmpty,
      onTarget: onLatestTarget,
    ),
    if (detail != null &&
        (detail.canManageThread ||
            (!detail.isCurrentUserOwner &&
                (!detail.isPrivate || detail.isCurrentUserPlayer))))
      WenyouAnchoredActionBubble<ThreadDetailAppBarAction>(
        actions: [
          if (detail.canManageThread)
            WenyouPopoverAction(
              value: ThreadDetailAppBarAction.editBody,
              icon: state.selectedSubthread?.body == null
                  ? WenyouIconIds.contentDraft
                  : WenyouIconIds.actionEdit,
              label: state.selectedSubthread?.body == null ? '添加正文' : '编辑正文',
              semanticsLabel: state.selectedSubthread?.body == null
                  ? '添加当前子贴正文'
                  : '编辑当前子贴正文',
              enabled: state.selectedSubthread != null,
              key: const Key('thread-detail-edit-body'),
            ),
          if (detail.canManageThread)
            const WenyouPopoverAction(
              value: ThreadDetailAppBarAction.manage,
              icon: WenyouIconIds.actionFilter,
              label: '管理',
              semanticsLabel: '管理主题',
              key: Key('thread-detail-manage'),
            ),
          if (!detail.isPrivate && !detail.isCurrentUserOwner)
            const WenyouPopoverAction(
              value: ThreadDetailAppBarAction.report,
              icon: WenyouIconIds.actionReport,
              label: '举报',
              semanticsLabel: '举报主题',
              tone: WenyouPopoverActionTone.destructive,
              key: Key('thread-detail-report'),
            ),
          if (detail.isCurrentUserPlayer && !detail.isCurrentUserOwner)
            const WenyouPopoverAction(
              value: ThreadDetailAppBarAction.exitPlayer,
              icon: WenyouIconIds.actionLogout,
              label: '退出玩家身份',
              semanticsLabel: '退出当前主题的玩家身份',
              tone: WenyouPopoverActionTone.destructive,
              key: Key('thread-detail-exit-player'),
            ),
        ],
        placement: WenyouPopoverPlacement.below,
        alignment: WenyouPopoverAlignment.end,
        semanticLabel: '主题操作',
        onSelected: onSelected,
        anchorBuilder: (context, handle) => IconButton(
          key: const Key('thread-detail-more'),
          tooltip: '更多主题操作',
          onPressed: handle.toggle,
          icon: const WenyouIcon(WenyouIconIds.actionMore),
        ),
      ),
  ];
}

/// 查找最新发言和读取其所在窗口共用一次忙碌状态。用户继续阅读可立即重试。
class ThreadLatestPostRequest extends ValueNotifier<bool> {
  ThreadLatestPostRequest({this.onStart}) : super(false);

  final VoidCallback? onStart;
  int _epoch = 0;

  Future<void> run(Future<void> Function(bool Function() active) lookup) async {
    if (value) return;
    onStart?.call();
    final epoch = ++_epoch;
    value = true;
    try {
      await lookup(() => epoch == _epoch);
    } finally {
      if (epoch == _epoch) value = false;
    }
  }

  void cancel() {
    if (!value) return;
    _epoch++;
    value = false;
  }

  @override
  void dispose() {
    _epoch++;
    super.dispose();
  }
}

class ThreadLatestPostAction extends ConsumerWidget {
  const ThreadLatestPostAction({
    required this.request,
    required this.threadId,
    required this.detail,
    required this.available,
    required this.onTarget,
    super.key,
  });

  final String threadId;
  final ThreadDetailModel? detail;
  final bool available;
  final ThreadLatestPostRequest request;
  final Future<void> Function(ThreadLatestPostModel) onTarget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ValueListenableBuilder(
      valueListenable: request,
      builder: (context, loading, _) => WenyouAsyncIconButton(
        key: const Key('thread-detail-latest'),
        icon: WenyouIconIds.navigationExplore,
        label: '跳到最新发言',
        isLoading: loading,
        onPressed: available
            ? () => request.run((active) => _locate(context, ref, active))
            : null,
      ),
    );
  }

  Future<void> _locate(
    BuildContext context,
    WidgetRef ref,
    bool Function() active,
  ) async {
    final route = ModalRoute.of(context);
    bool current() => context.mounted && active() && route?.isCurrent != false;
    try {
      final target = await ref
          .read(threadDetailRepositoryProvider)
          .fetchLatestPost(threadId);
      if (!current()) return;
      if (target.threadId != threadId ||
          detail?.subthreadById(target.subthreadId) == null) {
        throw ApiFailure.contractViolation(
          userMessage: '最新发言已经发生变化，请刷新主题后重试。',
          diagnosticCode: 'THREAD_LATEST_SUBTHREAD_MISSING',
        );
      }
      await onTarget(target);
    } catch (error) {
      if (!current() || !context.mounted) return;
      final failure = mapApplicationFailure(error, '最新发言加载失败，请稍后重试。');
      final presentation = UserFacingFailure.fromApi(
        failure,
        objectName: '最新发言',
        operationName: '定位',
        placement: FailurePresentationPlacement.transient,
        message: failure.businessCode == 40403 ? '当前主题还没有楼层或回复。' : null,
      );
      showWenyouSnackBar(
        context,
        presentation.problemDetail == null
            ? presentation.message
            : '${presentation.message}\n${presentation.problemDetail}',
        pacing: WenyouSnackBarPacing.extended,
        tone: WenyouSnackBarTone.error,
      );
    }
  }
}
