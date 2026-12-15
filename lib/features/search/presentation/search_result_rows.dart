import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 表单和分页操作与卡片共用一个滚动区域，卡片之间才需要间距。
SliverChildDelegate searchResultRows<T>({
  required List<T> items,
  required Widget Function(T) buildCard,
  Widget? header,
  Widget? footer,
}) {
  final first = header == null ? 0 : 1;
  return SliverChildBuilderDelegate((context, index) {
    final row = index - first;
    if (row < 0) return header;
    if (row == items.length) return footer;
    final card = buildCard(items[row]);
    return row == 0
        ? card
        : Padding(
            padding: EdgeInsets.only(top: context.wenyouTokens.cardGap),
            child: card,
          );
  }, childCount: first + items.length + (footer == null ? 0 : 1));
}
