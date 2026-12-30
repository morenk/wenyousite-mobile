import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 分母跟随当前正文，排除已移除图片。重试和发表是两个独立动作。
class ImageBatchStatus extends StatelessWidget {
  const ImageBatchStatus({
    required this.ready,
    required this.total,
    this.retry,
    this.cancel,
    super.key,
  });

  final int ready;
  final int total;
  final VoidCallback? retry;
  final VoidCallback? cancel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: tokens.space8,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            '图片已就绪 $ready/$total',
            style: Theme.of(
              context,
            ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
          ),
        ),
        if (cancel != null)
          TextButton(onPressed: cancel, child: const Text('取消发布'))
        else if (retry != null)
          TextButton(onPressed: retry, child: const Text('重试失败项')),
      ],
    );
  }
}
