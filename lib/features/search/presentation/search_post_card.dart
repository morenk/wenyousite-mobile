import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/reading_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/search/domain/search_models.dart';

class SearchPostCard extends StatelessWidget {
  const SearchPostCard({
    required this.item,
    required this.query,
    this.withinThread = false,
    super.key,
  });
  final SearchPostResult item;
  final String query;
  final bool withinThread;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final location = item.isBody
        ? AppRouteLocations.thread(item.threadId, subthreadId: item.subthreadId)
        : AppRouteLocations.postTarget(
            item.threadId,
            item.id,
            parentPostId: item.parentPostId,
          );
    final type = item.isBody
        ? '正文'
        : item.floorNumber == null
        ? '楼中楼'
        : '#${item.floorNumber}';
    return Semantics(
      button: true,
      label: '打开 ${item.threadTitle} 中的匹配$type',
      child: WenyouPanel(
        key: Key(
          withinThread
              ? 'thread-search-result-${item.id}'
              : 'search-post-${item.id}',
        ),
        contentCard: true,
        onTap: () => context.push(
          location,
          extra: ReadingSearchTarget(
            origin: WenyouCardOrigin.capture(context),
            postId: item.id,
            query: query,
          ),
        ),
        padding: EdgeInsets.all(tokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              withinThread
                  ? item.subthreadTitle
                  : '${item.threadTitle} · ${item.subthreadTitle}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.wenyouCompactTitle,
            ),
            SizedBox(height: tokens.space8),
            wenyouSearchText(
              item.preview.isEmpty ? '暂无文字预览' : item.preview,
              query: query,
              maxLines: withinThread ? 5 : 4,
              style: text.wenyouCompactBody,
            ),
            SizedBox(height: tokens.space12),
            Text(
              '${item.authorLabel} · $type',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.wenyouCaption.copyWith(color: tokens.mutedText),
            ),
          ],
        ),
      ),
    );
  }
}
