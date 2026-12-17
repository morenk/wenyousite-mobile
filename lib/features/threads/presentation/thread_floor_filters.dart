import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/failure_mapping.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_author_filter_restore.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_discussion_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_discussion_author.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

class ThreadFloorFilters extends ConsumerStatefulWidget {
  const ThreadFloorFilters({
    required this.detailProvider,
    required this.subthreadId,
    required this.floorCount,
    required this.onOrderChanged,
    required this.onAuthorChanged,
    this.onLocate,
    super.key,
  });

  final AutoDisposeStateNotifierProvider<
    ThreadDetailController,
    ThreadDetailState
  >
  detailProvider;
  final String subthreadId;
  final int floorCount;
  final ValueChanged<ThreadFloorOrder> onOrderChanged;
  final ValueChanged<String?> onAuthorChanged;
  final VoidCallback? onLocate;

  @override
  ConsumerState<ThreadFloorFilters> createState() => _ThreadFloorFiltersState();
}

class _ThreadFloorFiltersState extends ConsumerState<ThreadFloorFilters> {
  final _restore =
      DiscussionAuthorFilterRestoreCoordinator<PostDiscussionAuthor>(
        authorIdOf: (author) => author.userId,
      );

  @override
  Widget build(BuildContext context) {
    // 作者目录的异步更新只重建筛选栏，保留正在阅读的正文与楼层。
    final detail = widget.detailProvider;
    final state = ref.watch(detail);
    final id = widget.subthreadId;
    final directory = postFloorDiscussionAuthorsProvider(id);
    final authors = ref.watch(directory);
    _restore.scheduleIfMissing(
      scopeId: id,
      selectedAuthorId: state.floorAuthorId,
      authors: authors,
      readCurrent: () => (
        selectedAuthorId: ref.read(detail).floorAuthorId,
        authors: ref.read(directory),
      ),
      clearAuthor: () => ref.read(detail.notifier).setFloorAuthor(null),
      isMounted: () =>
          mounted &&
          widget.detailProvider == detail &&
          ref.read(detail).selectedSubthreadId == id,
    );
    final tokens = context.wenyouTokens;
    return DecoratedBox(
      key: const Key('thread-floor-controls'),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: tokens.border)),
      ),
      child: _FloorControlsFrame(
        child: WenyouDiscussionListControls<ThreadFloorOrder>(
          countLabel: '${widget.floorCount} 层',
          countKey: const Key('thread-floors-count'),
          onCountPressed: widget.onLocate,
          authorKey: const Key('thread-floors-author'),
          orderKey: const Key('thread-floors-order'),
          order: state.floorOrder,
          orderOptions: [
            for (final value in ThreadFloorOrder.values)
              WenyouDiscussionOrderOption(
                value: value,
                label: value.label,
                summaryLabel: value == ThreadFloorOrder.oldest ? '正序' : '倒序',
              ),
          ],
          authorId: state.floorAuthorId,
          authors: [
            for (final author in authors.valueOrNull ?? const [])
              WenyouDiscussionAuthorOption(
                id: author.userId,
                label: author.displayName,
                supportingLabel: author.supportingLabel,
                avatarUrl: author.displayAvatarUrl,
              ),
          ],
          enabled: !state.isLoadingFloors && !state.isLoadingMore,
          authorsLoading: authors.isLoading,
          authorsFailure: authors.hasError
              ? mapApplicationFailure(authors.error!, '发言者列表加载失败，请重试。')
              : null,
          onRetryAuthors: () => ref.invalidate(directory),
          onOrderChanged: widget.onOrderChanged,
          onAuthorChanged: widget.onAuthorChanged,
        ),
      ),
    );
  }
}

class _FloorControlsFrame extends StatelessWidget {
  const _FloorControlsFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    // 两端按钮自带内边距，收回重复的缩进，让窄屏也能优先排在同一行。
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: wenyouHorizontalPagePadding(context) - tokens.space8,
        vertical: tokens.space4,
      ),
      child: WenyouConstrainedWidth(child: child),
    );
  }
}
