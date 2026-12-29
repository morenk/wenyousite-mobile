import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 与提交使用同一份序列化文字。编辑选区仍由 Flutter 以 UTF-16 定位。
class WritingLengthHint extends StatelessWidget {
  const WritingLengthHint({
    required this.count,
    required this.limit,
    super.key,
  });

  final int count;
  final int limit;

  static bool nearLimit(int count, int limit) => count * 10 >= limit * 9;

  // Flutter 默认的计数与截断以字素簇为单位，标题改用实际提交的码点数。
  static InputCounterWidgetBuilder title(
    TextEditingController controller,
    int limit,
  ) =>
      (
        context, {
        required currentLength,
        required isFocused,
        required maxLength,
      }) {
        final count = controller.text.trim().runes.length;
        return nearLimit(count, limit)
            ? WritingLengthHint(count: count, limit: limit)
            : null;
      };

  @override
  Widget build(BuildContext context) {
    if (!nearLimit(count, limit)) return const SizedBox.shrink();
    final over = count > limit;
    return Text(
      over ? '超出 ${count - limit} 字' : '还可输入 ${limit - count} 字',
      textAlign: TextAlign.end,
      style: Theme.of(context).textTheme.wenyouCaption.copyWith(
        color: over
            ? Theme.of(context).colorScheme.error
            : context.wenyouTokens.mutedText,
      ),
    );
  }
}
