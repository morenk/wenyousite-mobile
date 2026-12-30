import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_atomic_text_editor.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/core/widgets/writing_length_hint.dart';

class MomentComposeForm extends StatelessWidget {
  const MomentComposeForm({
    required this.titleController,
    required this.contentController,
    required this.editable,
    required this.onAddImage,
    required this.banner,
    required this.imageStrip,
    super.key,
  });

  final TextEditingController titleController;
  final WenyouAtomicTextController contentController;
  final bool editable;
  final VoidCallback? onAddImage;
  final Widget? banner;
  final Widget? imageStrip;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null) ...[banner!, SizedBox(height: tokens.space8)],
        if (imageStrip != null) ...[
          imageStrip!,
          SizedBox(height: tokens.space12),
        ],
        TextFormField(
          key: const Key('moment-compose-title'),
          controller: titleController,
          readOnly: !editable,
          buildCounter: WritingLengthHint.title(titleController, 40),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: '标题（必填）',
            hintText: '给这一刻起个标题',
            suffixIcon: imageStrip != null
                ? null
                : IconButton(
                    key: const Key('moment-compose-add-image'),
                    tooltip: '添加图片',
                    onPressed: onAddImage,
                    icon: const WenyouIcon(WenyouIconIds.actionAddImage),
                  ),
          ),
          validator: (value) {
            final length = value?.trim().runes.length ?? 0;
            return length < 2 || length > 40 ? '请输入 2～40 个字符的标题' : null;
          },
        ),
      ],
    );
    return SafeArea(
      child: WenyouContentFrame(
        top: tokens.space12,
        bottom: tokens.space8,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 与主题编辑器一致，键盘压缩可见区域时单独滚动图片和标题，保留正文输入空间。
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * .55,
                  ),
                  child: SingleChildScrollView(
                    key: const Key('moment-compose-header-scroll'),
                    child: header,
                  ),
                ),
                SizedBox(height: tokens.space8),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: tokens.border),
                      borderRadius: BorderRadius.circular(tokens.radiusCompact),
                    ),
                    child: WenyouAtomicTextEditor(
                      controller: contentController,
                      enabled: editable,
                      editorKey: const Key('moment-compose-content'),
                      placeholder: '分享此刻的想法…',
                      semanticLabel: '正文（选填）',
                      expands: true,
                    ),
                  ),
                ),
                if (contentController.failure == null)
                  WritingLengthHint(
                    count: contentController.markdown.trim().runes.length,
                    limit: contentController.maximumMarkdownLength,
                  ),
                if (contentController.failure case final failure?) ...[
                  SizedBox(height: tokens.space8),
                  Text(
                    failure,
                    key: const Key('moment-compose-content-failure'),
                    style: Theme.of(context).textTheme.wenyouCaption.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
