import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_repository_ports.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_reading_history_ports.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

final _recentProvider = FutureProvider.autoDispose<List<ThreadReadingKey>>((
  ref,
) {
  final account = ref.watch(viewerScopeProvider).session.accountId;
  if (account == null) return const [];
  return ref.watch(threadReadingHistoryProvider).recent(account);
});

// 磁盘只留已有阅读锚点。按可见行查询最新标题，同一主题的多个子贴共享一次查询。
final _visibleThread = FutureProvider.autoDispose
    .family<ThreadDetailModel?, ({String accountId, String threadId})>((
      ref,
      key,
    ) async {
      final viewer = ref.watch(viewerScopeProvider);
      if (viewer.session.accountId != key.accountId) return null;
      try {
        return await ref
            .watch(threadDetailRepositoryProvider)
            .fetchThread(key.threadId);
      } on ApiFailure catch (error) {
        if (error.httpStatus == 403 || error.httpStatus == 404) return null;
        rethrow;
      }
    });

class RecentReadingPage extends ConsumerWidget {
  const RecentReadingPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(viewerScopeProvider);
    final value = ref.watch(_recentProvider);
    final keys = value.asData?.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('最近阅读'),
        actions: [
          if ((keys != null && keys.isNotEmpty) || value.hasError)
            TextButton(
              key: const Key('clear-recent-reading'),
              onPressed: () => _clear(context, ref, viewer),
              child: const Text('清空'),
            ),
        ],
      ),
      body: SafeArea(
        child: WenyouConstrainedWidth(
          child: value.when(
            skipLoadingOnReload: false,
            skipLoadingOnRefresh: false,
            loading: () => const WenyouListSkeleton(label: '正在查看阅读记录'),
            error: (_, _) => Center(
              child: WenyouRetryFailure(
                failure: null,
                panel: true,
                icon: WenyouIconIds.statusHistory,
                title: '阅读记录加载失败',
                message: '无法读取本机记录。',
                onRetry: () => ref.invalidate(_recentProvider),
                retryLabel: '重试',
              ),
            ),
            data: (items) => items.isEmpty
                ? const Center(
                    child: WenyouEmptyState(
                      icon: WenyouIconIds.statusHistory,
                      title: '暂无阅读记录',
                    ),
                  )
                : ListView.builder(
                    key: ValueKey(viewer),
                    itemCount: items.length,
                    padding: EdgeInsets.all(context.wenyouTokens.space12),
                    itemBuilder: (context, index) =>
                        _RecentTile(entry: items[index], viewer: viewer),
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _clear(
    BuildContext context,
    WidgetRef ref,
    ViewerScope viewer,
  ) async {
    final account = viewer.session.accountId;
    if (account == null) return;
    final confirm = await showWenyouConfirmationDialog(
      context: context,
      title: '清空最近阅读？',
      message: '同时清除本机当前账号的续读位置和新增楼层标记。',
      confirmLabel: '清空',
    );
    if (!confirm ||
        !context.mounted ||
        ref.read(viewerScopeProvider) != viewer) {
      return;
    }
    try {
      await ref.read(threadReadingHistoryProvider).clear(account);
      if (context.mounted && ref.read(viewerScopeProvider) == viewer) {
        ref.invalidate(_recentProvider);
      }
    } on Object {
      if (context.mounted && ref.read(viewerScopeProvider) == viewer) {
        showWenyouSnackBar(
          context,
          '清空失败，请重试。',
          tone: WenyouSnackBarTone.error,
        );
      }
    }
  }
}

class _RecentTile extends ConsumerWidget {
  const _RecentTile({required this.entry, required this.viewer});
  final ThreadReadingKey entry;
  final ViewerScope viewer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = _visibleThread((
      accountId: entry.accountId,
      threadId: entry.threadId,
    ));
    final value = ref.watch(provider);
    final tokens = context.wenyouTokens;
    final thread = value.asData?.value;
    final sub = thread?.subthreadById(entry.subthreadId);
    return Card(
      margin: EdgeInsets.only(bottom: tokens.cardGap),
      child: ListTile(
        title: Text(
          sub != null && thread != null
              ? thread.title
              : value.hasError
              ? '加载失败'
              : value.isLoading
              ? '加载中…'
              : '内容已不可查看',
          style: Theme.of(context).textTheme.wenyouCompactTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: sub == null
            ? null
            : Text(sub.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: value.hasError
            ? TextButton(
                onPressed: () => ref.invalidate(provider),
                child: const Text('重试'),
              )
            : sub == null
            ? null
            : const WenyouIcon(WenyouIconIds.navigationNext),
        onTap: sub == null
            ? null
            : () async {
                if (viewer != ref.read(viewerScopeProvider)) return;
                await context.push(
                  AppRouteLocations.thread(
                    entry.threadId,
                    subthreadId: entry.subthreadId,
                  ),
                );
                if (context.mounted &&
                    ref.read(viewerScopeProvider) == viewer) {
                  ref.invalidate(provider);
                  ref.invalidate(_recentProvider);
                }
              },
      ),
    );
  }
}
