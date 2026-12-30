import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

class DirectMessageQuoteLink extends StatelessWidget {
  const DirectMessageQuoteLink({
    required this.quote,
    required this.mine,
    required this.locating,
    required this.onLocate,
    super.key,
  });

  final DirectMessageQuote quote;
  final bool mine;
  final bool locating;
  final VoidCallback? onLocate;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final color = mine ? tokens.onBrandSurface : tokens.brandForeground;
    final style = Theme.of(
      context,
    ).textTheme.wenyouCaption.copyWith(color: color);
    if (quote.isRecalled) return Text('原消息已撤回', style: style);
    final content = quote.contentPreview;
    final preview = content == null
        ? '引用消息'
        : formatInternalReferencePreview(content);
    if (onLocate == null) {
      return Text(
        '引用 · $preview',
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: !locating,
      onTap: locating ? null : onLocate,
      label: locating ? '正在定位原消息' : '查看原消息，$preview',
      excludeSemantics: true,
      child: Material(
        color: color.withValues(alpha: mine ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(tokens.radiusCompact),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: locating ? null : onLocate,
          child: Container(
            constraints: BoxConstraints(minHeight: tokens.minimumTouchTarget),
            padding: EdgeInsets.symmetric(
              horizontal: tokens.space8,
              vertical: tokens.space4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WenyouIcon(WenyouIconIds.editorQuote, color: color, size: 16),
                SizedBox(width: tokens.space4),
                Flexible(
                  child: Text(
                    preview,
                    style: style,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: tokens.space4),
                if (locating)
                  const SizedBox.square(
                    dimension: 16,
                    child: WenyouCircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  WenyouIcon(
                    WenyouIconIds.navigationNext,
                    color: color,
                    size: 16,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
