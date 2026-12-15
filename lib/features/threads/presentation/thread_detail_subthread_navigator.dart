import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_selection_menu.dart';
import 'package:wenyousite_mobile/features/threads/domain/thread_detail_models.dart';

class ThreadSubthreadNavigator extends StatelessWidget {
  const ThreadSubthreadNavigator({
    required this.subthreads,
    required this.selectedSubthreadId,
    required this.onSelected,
    this.compact = false,
    super.key,
  });

  final List<ThreadSubthreadModel> subthreads;
  final String selectedSubthreadId;
  final ValueChanged<String> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (subthreads.isEmpty) return const SizedBox.shrink();
    final tokens = context.wenyouTokens;
    final selectedIndex = subthreads.indexWhere(
      (subthread) => subthread.id == selectedSubthreadId,
    );
    final safeIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final selected = subthreads[safeIndex];
    final canCycle = subthreads.length > 1;
    final previousIndex =
        (safeIndex - 1 + subthreads.length) % subthreads.length;
    final nextIndex = (safeIndex + 1) % subthreads.length;
    return Row(
      key: const Key('thread-subthread-navigator-frame'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (canCycle)
          IconButton(
            key: const Key('thread-subthread-previous'),
            onPressed: () => onSelected(subthreads[previousIndex].id),
            tooltip: '上一个子贴：${subthreads[previousIndex].title}',
            icon: const WenyouIcon(WenyouIconIds.navigationPrevious),
          ),
        Flexible(
          fit: compact ? FlexFit.loose : FlexFit.tight,
          child: WenyouSelectionMenu<String>(
            key: const Key('thread-subthread-menu'),
            tooltip: canCycle ? '切换子贴' : '查看子贴目录',
            selected: selected.id,
            onSelected: onSelected,
            matchAnchorWidth: !compact,
            showScrollIndicator: true,
            menuTitle: canCycle ? '共 ${subthreads.length} 个子贴' : null,
            optionKeyPrefix: 'thread-subthread',
            options: [
              for (final subthread in subthreads)
                WenyouFilterOption(
                  value: subthread.id,
                  keyValue: subthread.id,
                  label: subthread.title,
                  trailingLabel: '${subthread.postCount} 楼',
                ),
            ],
            anchorBuilder: (context, isOpen) => ConstrainedBox(
              constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
              child: Center(
                widthFactor: compact ? 1 : null,
                heightFactor: 1,
                child: Container(
                  key: const Key('thread-subthread-menu-capsule'),
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.space12,
                    vertical: tokens.space4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.softPanel,
                    borderRadius: BorderRadius.circular(tokens.radiusControl),
                  ),
                  child: Row(
                    mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                    children: [
                      if (!compact) ...[
                        WenyouIcon(
                          WenyouIconIds.contentList,
                          size: 16,
                          color: isOpen
                              ? tokens.brandForeground
                              : tokens.mutedText,
                        ),
                        SizedBox(width: tokens.space8),
                      ],
                      Flexible(
                        fit: compact ? FlexFit.loose : FlexFit.tight,
                        child: Text(
                          compact ? '目录' : selected.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.wenyouCaption
                              .copyWith(
                                color: tokens.text,
                                fontWeight: FontWeight.w500,
                              ),
                        ),
                      ),
                      SizedBox(width: tokens.space8),
                      WenyouMenuChevron(isOpen: isOpen),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (canCycle)
          IconButton(
            key: const Key('thread-subthread-next'),
            onPressed: () => onSelected(subthreads[nextIndex].id),
            tooltip: '下一个子贴：${subthreads[nextIndex].title}',
            icon: const WenyouIcon(WenyouIconIds.navigationNext),
          ),
      ],
    );
  }
}
