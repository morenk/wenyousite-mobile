import 'package:flutter/widgets.dart';

/// 保留各栏的元素、表单和滚动位置。隐藏的栏目不再为动画请求新帧，
/// 会话、未读轮询等数据生命周期仍归各自控制器管理。
class WenyouRetainedTabs extends StatelessWidget {
  const WenyouRetainedTabs({
    required this.index,
    required this.children,
    super.key,
  });

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => IndexedStack(
    index: index,
    children: [
      for (var i = 0; i < children.length; i++)
        TickerMode(enabled: index == i, child: children[i]),
    ],
  );
}
