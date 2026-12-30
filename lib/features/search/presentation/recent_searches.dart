import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_confirmation_dialog.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/search/application/search_history.dart';

class RecentSearches extends ConsumerWidget {
  const RecentSearches({required this.onSelected, this.threadId, super.key});

  final String? threadId;
  final ValueChanged<String> onSelected;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref, [
    String? query,
  ]) async {
    final session = ref.read(sessionScopeProvider);
    if (query == null &&
        !await showWenyouConfirmationDialog(
          context: context,
          title: threadId == null ? '清空全站搜索历史？' : '清空本帖搜索历史？',
          confirmLabel: '清空',
          confirmKey: const Key('search-history-confirm-clear'),
        )) {
      return;
    }
    if (!context.mounted || ref.read(sessionScopeProvider) != session) {
      return;
    }
    final controller = ref.read(searchHistoryProvider.notifier);
    final removed = await controller.remove(threadId: threadId, query: query);
    if (!removed &&
        context.mounted &&
        ref.read(sessionScopeProvider) == session) {
      showWenyouSnackBar(context, '删除失败，请重试。', tone: WenyouSnackBarTone.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terms = ref
        .watch(searchHistoryProvider)
        .where((entry) => entry.threadId == threadId)
        .map((entry) => entry.query)
        .toList(growable: false);
    if (terms.isEmpty) return const SizedBox.shrink();
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('最近搜索', style: text.wenyouSubsectionTitle)),
            TextButton(
              key: const Key('search-history-clear'),
              onPressed: () => _remove(context, ref),
              child: const Text('清空'),
            ),
          ],
        ),
        SizedBox(height: tokens.space4),
        WenyouPanel(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.space12,
            vertical: tokens.space4,
          ),
          child: Column(
            children: [
              for (var i = 0; i < terms.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                Row(
                  children: [
                    Expanded(
                      child: TextButton.icon(
                        key: ValueKey('search-history-use-$i'),
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.onSurface,
                          minimumSize: Size.square(tokens.minimumTouchTarget),
                          alignment: AlignmentDirectional.centerStart,
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.space4,
                          ),
                        ),
                        onPressed: () => onSelected(terms[i]),
                        icon: WenyouIcon(
                          WenyouIconIds.actionSearch,
                          color: tokens.mutedText,
                          size: 18,
                        ),
                        label: Text(
                          terms[i],
                          style: text.wenyouCompactBody,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    IconButton(
                      key: ValueKey('search-history-remove-$i'),
                      tooltip: '删除记录：${terms[i]}',
                      onPressed: () => _remove(context, ref, terms[i]),
                      icon: WenyouIcon(
                        WenyouIconIds.actionClose,
                        color: tokens.mutedText,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
