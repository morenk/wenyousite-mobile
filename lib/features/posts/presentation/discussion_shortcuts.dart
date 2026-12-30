import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/posts/domain/post_discussion_author.dart';

/// 身份卡上的名字可能是历史 RP 昵称，筛选始终使用当前目录中的账号。
void selectDiscussionAuthor(
  BuildContext context, {
  required AsyncValue<List<PostDiscussionAuthor>> directory,
  required String userId,
  required String? selectedId,
  required ValueChanged<String?> onChanged,
}) {
  if (selectedId == userId) {
    onChanged(null);
    return;
  }
  if (directory.isLoading || directory.hasError) {
    showWenyouSnackBar(
      context,
      directory.isLoading ? '正在加载发言者' : '发言者加载失败，请重试。',
    );
    return;
  }
  if (!directory.requireValue.any((author) => author.userId == userId)) {
    showWenyouSnackBar(context, '当前列表中没有该账号的发言。');
    return;
  }
  onChanged(userId);
}

class DiscussionAuthorNotice extends StatelessWidget {
  const DiscussionAuthorNotice({
    required this.authorId,
    required this.directory,
    required this.onClear,
    super.key,
  });

  final String authorId;
  final AsyncValue<List<PostDiscussionAuthor>> directory;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final label = directory
        .unwrapPrevious()
        .valueOrNull
        ?.where((a) => a.userId == authorId)
        .firstOrNull
        ?.displayName;
    return DiscussionNotice(
      label: label == null ? '已筛选发言者' : '只看 @$label',
      closeLabel: '取消只看',
      onClose: onClear,
    );
  }
}

class DiscussionNotice extends StatelessWidget {
  const DiscussionNotice({
    required this.label,
    required this.closeLabel,
    required this.onClose,
    this.onPressed,
    super.key,
  });
  final String label;
  final String closeLabel;
  final VoidCallback onClose;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.wenyouRowTitle,
    );
    return Material(
      color: tokens.softPanel,
      child: WenyouConstrainedWidth(
        child: Row(
          children: [
            Expanded(
              child: onPressed == null
                  ? Padding(
                      padding: EdgeInsets.symmetric(horizontal: tokens.space16),
                      child: text,
                    )
                  : TextButton(
                      onPressed: onPressed,
                      style: TextButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        minimumSize: Size.square(tokens.minimumTouchTarget),
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.space16,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: text),
                          SizedBox(width: tokens.space4),
                          const WenyouIcon(
                            WenyouIconIds.navigationNext,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
            ),
            IconButton(
              tooltip: closeLabel,
              onPressed: onClose,
              icon: const WenyouIcon(WenyouIconIds.actionClose),
            ),
          ],
        ),
      ),
    );
  }
}

class ReplyReference extends StatelessWidget {
  const ReplyReference({required this.name, this.onPressed, super.key});
  final String name;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final child = Text(
      '回复 @$name',
      style: Theme.of(context).textTheme.wenyouCaption.copyWith(
        color: onPressed == null ? tokens.mutedText : tokens.brandForeground,
      ),
      maxLines: onPressed == null ? null : 2,
      overflow: onPressed == null ? null : TextOverflow.ellipsis,
    );
    if (onPressed == null) return child;
    return Semantics(
      button: true,
      hint: '定位原回复',
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: tokens.minimumTouchTarget,
            minHeight: tokens.minimumTouchTarget,
          ),
          child: Align(
            alignment: Alignment.centerRight,
            widthFactor: 1,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 将独立的 48dp 原回复入口放到作者行末端，正文和中间留白仍能用于回复。
class ReplyAuthorRow extends StatelessWidget {
  const ReplyAuthorRow({
    required this.header,
    required this.name,
    required this.onPressed,
    this.number,
    super.key,
  });

  final Widget header;
  final String name;
  final VoidCallback onPressed;
  final int? number;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final reference = ReplyReference(name: name, onPressed: onPressed);
        final label = number == null
            ? null
            : Text(
                '#$number',
                style: Theme.of(context).textTheme.wenyouUtilityCaption
                    .copyWith(color: tokens.mutedText),
              );
        if (MediaQuery.textScalerOf(context).scale(14) > 18 ||
            constraints.maxWidth < 260) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: reference,
                    ),
                  ),
                  ?label,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: header),
            SizedBox(width: tokens.space4),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .34),
              child: reference,
            ),
            if (label != null) ...[
              SizedBox(width: tokens.space8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .18,
                ),
                child: label,
              ),
            ],
          ],
        );
      },
    );
  }
}
