import 'package:flutter/widgets.dart';

/// 错误提示、空态和页脚随列表滚动，条目仅在进入视口或预缓存区时读取。
ListView buildSocialList<T>({
  Key? key,
  required EdgeInsets padding,
  required List<T> items,
  required Widget Function(T item) buildRow,
  required List<Widget> leading,
  double gap = 0,
  Widget? footer,
  int? Function(Key key)? findRowIndex,
}) {
  return ListView.builder(
    key: key,
    physics: const AlwaysScrollableScrollPhysics(),
    padding: padding,
    itemCount: leading.length + items.length + (footer == null ? 0 : 1),
    itemBuilder: (_, index) {
      if (index < leading.length) return leading[index];
      final row = index - leading.length;
      if (row == items.length) return footer;
      final child = buildRow(items[row]);
      return row == 0 || gap == 0
          ? child
          : Padding(
              padding: EdgeInsets.only(top: gap),
              child: child,
            );
    },
    findChildIndexCallback: findRowIndex == null
        ? null
        : (key) {
            final index = findRowIndex(key);
            return index == null ? null : leading.length + index;
          },
  );
}
