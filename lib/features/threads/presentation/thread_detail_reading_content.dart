import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_sliver_list.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_content_item_divider.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/media/reading_gallery.dart';
import 'package:wenyousite_mobile/features/posts/application/post_controllers.dart';
import 'package:wenyousite_mobile/features/posts/application/post_discussion_author_directory_ports.dart';
import 'package:wenyousite_mobile/features/posts/discussion.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_models.dart';
import 'package:wenyousite_mobile/features/thread_identity/identity_widgets.dart';
import 'package:wenyousite_mobile/features/threads/application/thread_detail_controller.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_overview.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_render_diagnostics.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_sections.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_detail_target_utils.dart';
import 'package:wenyousite_mobile/features/threads/presentation/thread_floor_filters.dart';

List<Widget> buildThreadDetailReadingSlivers(
  BuildContext context,
  ThreadDetailState state,
  AutoDisposeStateNotifierProvider<ThreadDetailController, ThreadDetailState>
  provider,
  AsyncValue<ThreadPostTargetModel>? targetState, {
  required WidgetRef ref,
  required String threadId,
  required ThreadDetailSubthreadScrollCoordinator subthreadScroll,
  required ThreadDetailRenderGeometryProbe renderGeometry,
  required ReadingQuickScrollController quickScroll,
  required GlobalKey targetKey,
  required GlobalKey itemListKey,
  Key? countKey,
  VoidCallback? onLocate,
  VoidCallback? onFilterChanged,
  String? firstNewId,
  required ValueChanged<String> onOriginalFloor,
  required Future<void> Function(String) onSelectSubthread,
  required ValueChanged<PostComposerTarget> onCompose,
  required ValueChanged<ThreadFloorModel> onDeleteFloor,
  required ValueChanged<ThreadFloorModel> onToggleFloorPin,
  required void Function(
    ThreadFloorModel, {
    String? focusedReplyId,
    WenyouCardOrigin? origin,
  })
  onDiscussion,
  required VoidCallback onRequireLogin,
  required PostActionState actions,
  required bool authenticated,
  required String? viewerId,
}) {
  final detail = state.detail!;
  final selected = state.selectedSubthread;
  final selectedIndex = detail.subthreads.indexWhere(
    (s) => s.id == selected?.id,
  );
  final next =
      selectedIndex >= 0 && selectedIndex + 1 < detail.subthreads.length
      ? detail.subthreads[selectedIndex + 1]
      : null;
  final target = resolvedThreadPostTarget(targetState);
  final usableTarget =
      target != null &&
          target.threadId == threadId &&
          target.subthreadId == state.selectedSubthreadId &&
          (state.floorAuthorId == null ||
              target.floor.author.id == state.floorAuthorId)
      ? target
      : null;
  final displayedFloors = state.floors;
  void changeAuthor(String? author) {
    onFilterChanged?.call();
    quickScroll.close();
    ref.read(provider.notifier).setFloorAuthor(author);
  }

  final slivers = <Widget>[
    SliverToBoxAdapter(
      child: WenyouContentFrame(
        top: context.wenyouTokens.space12,
        child: KeyedSubtree(
          key: renderGeometry.overviewKey,
          child: ThreadDetailOverview(
            detail: detail,
            onTagPressed: (tag) => context.pushNamed(
              AppRouteNames.tagThreads,
              pathParameters: {'tagId': tag.id},
            ),
          ),
        ),
      ),
    ),
    ThreadDetailSubthreadHeaderSliver(
      subthreads: detail.subthreads,
      selectedSubthreadId: state.selectedSubthreadId,
      scrollCoordinator: subthreadScroll,
      onSelected: onSelectSubthread,
    ),
    if (state.transientFailure != null &&
        state.retryAction == ThreadDetailRetryAction.refresh)
      SliverToBoxAdapter(
        child: WenyouContentFrame(
          top: 12,
          child: ThreadDetailTransientFailure(
            failure: state.transientFailure!,
            onRetry: () => ref.read(provider.notifier).refresh(),
          ),
        ),
      ),
    if (detail.subthreads.isEmpty)
      SliverFillRemaining(
        hasScrollBody: false,
        child: WenyouContentFrame(
          top: 12,
          bottom: 40,
          child: const WenyouEmptyState(
            icon: WenyouIconIds.contentTopic,
            title: '暂无子贴',
          ),
        ),
      )
    else ...[
      DiscussionSliverList(
        key: ValueKey(('subthread-body', selected!.id)),
        leading: true,
        scope: selected.id,
        onCorrection: quickScroll.applyLayoutCorrection,
        delegate: SliverChildListDelegate([
          WenyouContentFrame(
            key: subthreadScroll.bodyKey,
            top: context.wenyouTokens.space8,
            bottom: context.wenyouTokens.space12,
            child: KeyedSubtree(
              key: renderGeometry.bodyKey,
              child: ReadingPositionAnchor(
                controller: quickScroll,
                label: '子贴正文',
                child: ThreadSubthreadBody(
                  detail,
                  selected,
                  onEdit: onCompose,
                  galleryOrder: state.floorOrder.name == 'newest'
                      ? ReadingGalleryOrder.newest
                      : ReadingGalleryOrder.oldest,
                  galleryAuthorId: state.floorAuthorId,
                  diagnosticMarkdownKey: renderGeometry.markdownKey,
                ),
              ),
            ),
          ),
        ]),
      ),
      if (actions.failure != null)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            child: WenyouStatusBanner(
              tone: WenyouStatusTone.error,
              message: actions.failure!.userMessage,
              detail: wenyouFailureDetail(actions.failure, treatAsWrite: true),
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: ThreadFloorFilters(
          key: countKey,
          onLocate: onLocate,
          detailProvider: provider,
          subthreadId: selected.id,
          floorCount: selected.postCount,
          onOrderChanged: (order) {
            onFilterChanged?.call();
            quickScroll.close();
            ref.read(provider.notifier).setFloorOrder(order);
          },
          onAuthorChanged: changeAuthor,
        ),
      ),
      if (state.isLoadingFloors)
        const SliverToBoxAdapter(
          child: WenyouContentFrame(top: 12, child: ThreadFloorsLoadingState()),
        )
      else if (state.transientFailure != null &&
          state.retryAction == ThreadDetailRetryAction.floors)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            child: ThreadDetailTransientFailure(
              failure: state.transientFailure!,
              onRetry: () => ref.read(provider.notifier).retryFloors(),
            ),
          ),
        )
      else if (displayedFloors.isEmpty)
        SliverToBoxAdapter(
          child: WenyouContentFrame(
            top: 12,
            child: WenyouEmptyState(
              icon: WenyouIconIds.metricComments,
              title: state.floorAuthorId == null ? '还没有楼层' : '没有符合条件的楼层',
              action: state.floorAuthorId == null
                  ? null
                  : TextButton.icon(
                      key: const Key('thread-floors-clear-author'),
                      onPressed: () => ref
                          .read(provider.notifier)
                          .applyFloorFilters(
                            order: state.floorOrder,
                            authorId: null,
                          ),
                      icon: const WenyouIcon(WenyouIconIds.actionClearFilter),
                      label: const Text('查看全部楼层'),
                    ),
            ),
          ),
        )
      else
        DiscussionSliverList(
          onCorrection: quickScroll.applyLayoutCorrection,
          key: itemListKey,
          scope: (selected.id, state.floorOrder, state.floorAuthorId),
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final floor = displayedFloors[index];
              final focused =
                  usableTarget?.focusedReplyId == null &&
                  usableTarget?.floor.id == floor.id;
              return KeyedSubtree(
                key: ValueKey('thread-floor-item-${floor.id}'),
                child: WenyouContentFrame(
                  child: Column(
                    children: [
                      if (floor.id == firstNewId &&
                          state.floorOrder == ThreadFloorOrder.oldest)
                        const _NewFloorsDivider(newest: false)
                      else if (index > 0)
                        WenyouContentItemDivider(
                          key: ValueKey('thread-floor-divider-${floor.id}'),
                          variant: WenyouContentItemDividerVariant.line,
                        ),
                      ReadingPositionAnchor(
                        controller: quickScroll,
                        postId: floor.id,
                        number: floor.floorNumber,
                        label: '第 ${floor.floorNumber} 楼附近',
                        child: Builder(
                          builder: (cardContext) => ThreadFloorCard(
                            key: ValueKey('thread-floor-${floor.id}'),
                            threadId: threadId,
                            floor: floor,
                            galleryTarget: ReadingGalleryTarget(
                              scope: ReadingGalleryScope.subthread,
                              scopeId: selected.id,
                              authorId: state.floorAuthorId,
                              order: state.floorOrder.name == 'newest'
                                  ? ReadingGalleryOrder.newest
                                  : ReadingGalleryOrder.oldest,
                            ),
                            isFocused: focused,
                            targetFrameKey: focused ? targetKey : null,
                            canEdit: floor.author.id == viewerId,
                            canDelete:
                                floor.author.id == viewerId ||
                                detail.canManageThread,
                            canPin: detail.canManageThread,
                            pending: actions.pendingPostId == floor.id,
                            onFilterAuthor: (id) => selectDiscussionAuthor(
                              context,
                              directory: ref.read(
                                postFloorDiscussionAuthorsProvider(selected.id),
                              ),
                              userId: id,
                              selectedId: state.floorAuthorId,
                              onChanged: changeAuthor,
                            ),
                            onOriginal: (id) => id == floor.id
                                ? onOriginalFloor(id)
                                : onDiscussion(
                                    floor,
                                    focusedReplyId: id,
                                    origin: WenyouCardOrigin.capture(
                                      cardContext,
                                    ),
                                  ),
                            onReply: authenticated
                                ? () => onCompose(
                                    threadDetailReplyFloorTarget(
                                      detail,
                                      selected,
                                      floor,
                                    ),
                                  )
                                : onRequireLogin,
                            onReplyToReply: authenticated
                                ? (reply) => onCompose(
                                    threadDetailReplyInlineTarget(
                                      detail,
                                      selected,
                                      floor,
                                      reply,
                                    ),
                                  )
                                : (_) => onRequireLogin(),
                            onDiscussion: () => onDiscussion(
                              floor,
                              origin: WenyouCardOrigin.capture(cardContext),
                              focusedReplyId: usableTarget?.floor.id == floor.id
                                  ? usableTarget?.focusedReplyId
                                  : null,
                            ),
                            reportReturnTo:
                                !detail.isPrivate && floor.author.id != viewerId
                                ? AppRouteLocations.thread(
                                    threadId,
                                    postId: floor.id,
                                  )
                                : null,
                            onEdit: () => onCompose(
                              threadDetailEditFloorTarget(
                                detail,
                                selected,
                                floor,
                              ),
                            ),
                            onDelete: () => onDeleteFloor(floor),
                            onTogglePin: () => onToggleFloorPin(floor),
                          ),
                        ),
                      ),
                      if (floor.id == firstNewId &&
                          state.floorOrder == ThreadFloorOrder.newest)
                        const _NewFloorsDivider(newest: true),
                    ],
                  ),
                ),
              );
            },
            childCount: displayedFloors.length,
            findChildIndexCallback: (key) {
              final value = key is ValueKey<String> ? key.value : null;
              if (value == null || !value.startsWith('thread-floor-item-')) {
                return null;
              }
              final floorId = value.substring('thread-floor-item-'.length);
              final index = displayedFloors.indexWhere(
                (floor) => floor.id == floorId,
              );
              return index < 0 ? null : index;
            },
          ),
        ),
      SliverToBoxAdapter(
        child: WenyouContentFrame(
          top: 12,
          bottom:
              context.wenyouTokens.minimumTouchTarget +
              context.wenyouTokens.space32 +
              context.wenyouTokens.space16,
          child:
              next != null &&
                  !state.hasMore &&
                  !state.isLoadingFloors &&
                  state.transientFailure == null &&
                  state.floorAuthorId == null
              ? OutlinedButton.icon(
                  key: const Key('thread-next-subthread'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: context.wenyouTokens.softPanel,
                    foregroundColor: context.wenyouTokens.brandForeground,
                  ),
                  onPressed: () => subthreadScroll.selectSubthread(
                    () => onSelectSubthread(next.id),
                    fromEnd: true,
                  ),
                  icon: const WenyouIcon(WenyouIconIds.navigationNext),
                  label: Text(
                    '下一子贴 · ${next.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              : ThreadFloorsFooter(
                  state: state,
                  onLoadMore: () => ref.read(provider.notifier).loadMore(),
                ),
        ),
      ),
    ],
  ];
  return [
    for (final sliver in slivers)
      ThreadIdentityReadingScope(
        threadId: threadId,
        available: detail.supportsRpIdentity,
        ownerId: detail.owner.id,
        child: sliver,
      ),
  ];
}

class _NewFloorsDivider extends StatelessWidget {
  const _NewFloorsDivider({required this.newest});
  final bool newest;

  @override
  Widget build(BuildContext context) {
    final color = context.wenyouTokens.brandForeground;
    final tokens = context.wenyouTokens;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.space8),
      child: Row(
        children: [
          Expanded(child: Divider(color: color)),
          SizedBox(width: tokens.space8),
          Text(
            newest ? '新增至此' : '上次访问后新增',
            style: Theme.of(
              context,
            ).textTheme.wenyouCaptionEmphasis.copyWith(color: color),
          ),
          SizedBox(width: tokens.space8),
          Expanded(child: Divider(color: color)),
        ],
      ),
    );
  }
}
