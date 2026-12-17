import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 分页操作与卡片共用一个滚动区域，卡片之间才需要间距。
SliverChildDelegate searchResultRows<T>({
  required List<T> items,
  required Widget Function(T) buildCard,
  Widget? footer,
}) {
  return SliverChildBuilderDelegate((context, index) {
    if (index == items.length) return footer;
    final card = buildCard(items[index]);
    return index == 0
        ? card
        : Padding(
            padding: EdgeInsets.only(top: context.wenyouTokens.cardGap),
            child: card,
          );
  }, childCount: items.length + (footer == null ? 0 : 1));
}
