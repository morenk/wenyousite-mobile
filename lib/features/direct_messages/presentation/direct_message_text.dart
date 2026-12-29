import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/visibility_cache_invalidation.dart';
import 'package:wenyousite_mobile/core/navigation/internal_reference.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_internal_reference_text.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';
import 'package:wenyousite_mobile/features/direct_messages/application/direct_message_controllers.dart';
import 'package:wenyousite_mobile/features/direct_messages/domain/direct_message_models.dart';

/// 保留气泡中的完整正文与传送门。长消息另提供从开头阅读、选字的入口。
class DirectMessageText extends StatelessWidget {
  const DirectMessageText({
    required this.content,
    required this.style,
    required this.onLongPress,
    required this.onExpand,
    super.key,
  });

  final String content;
  final TextStyle style;
  final VoidCallback? onLongPress;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final text = WenyouInternalReferenceText(
      content: content,
      style: style,
      onLongPressNonText: onLongPress,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text: formatInternalReferencePreview(content),
            style: style,
          ),
          maxLines: 8,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final long = painter.didExceedMaxLines;
        painter.dispose();
        if (!long) return text;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            text,
            TextButton.icon(
              onPressed: onExpand,
              style: TextButton.styleFrom(
                foregroundColor: context.wenyouTokens.focus,
                minimumSize: Size.square(
                  context.wenyouTokens.minimumTouchTarget,
                ),
              ),
              icon: const WenyouIcon(WenyouIconIds.actionFullscreen),
              label: const Text('展开阅读'),
            ),
          ],
        );
      },
    );
  }
}

Future<bool> copyDirectMessageText(String content) async {
  try {
    await Clipboard.setData(
      ClipboardData(text: formatInternalReferencePreview(content)),
    );
    return true;
  } on PlatformException {
    return false;
  }
}

Future<void> showDirectMessageText(
  BuildContext context,
  WidgetRef ref,
  DirectMessage message,
) {
  final scope = ref.read(viewerScopeProvider);
  final id = message.id;
  final provider = directConversationControllerProvider(message.conversationId);
  // 只按当前可见消息取正文。撤回、权限失效或切换账号时不能继续展示旧快照。
  return showWenyouSheet<void>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final available =
            ref.watch(viewerScopeProvider) == scope &&
            ref.watch(directMessagesEnabledProvider);
        final content = available
            ? ref.watch(
                provider.select(
                  (state) => state.messages
                      .where((item) => item.id == id && !item.isRecalled)
                      .firstOrNull
                      ?.content,
                ),
              )
            : null;
        return WenyouSheetBody(
          title: '消息全文',
          actions: [if (content != null) _CopyFullText(content)],
          slivers: [
            SliverToBoxAdapter(
              child: content == null
                  ? const Text('消息已不可用')
                  : SelectableText(
                      formatInternalReferencePreview(content),
                      style: Theme.of(context).textTheme.wenyouBody,
                    ),
            ),
          ],
        );
      },
    ),
  );
}

class _CopyFullText extends StatefulWidget {
  const _CopyFullText(this.content);

  final String content;

  @override
  State<_CopyFullText> createState() => _CopyFullTextState();
}

class _CopyFullTextState extends State<_CopyFullText> {
  bool? _copied;

  @override
  Widget build(BuildContext context) {
    final (label, icon) = switch (_copied) {
      null => ('复制全文', WenyouIconIds.actionCopy),
      true => ('已复制全文', WenyouIconIds.actionConfirm),
      false => ('复制失败，重试', WenyouIconIds.statusError),
    };
    return Semantics(
      liveRegion: true,
      child: IconButton(
        tooltip: label,
        icon: WenyouIcon(icon),
        onPressed: () async {
          final result = await copyDirectMessageText(widget.content);
          if (mounted) setState(() => _copied = result);
        },
      ),
    );
  }
}
