import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart'
    show wenyouHorizontalPagePadding;

/// 普通选择和管理抽屉：按内容收缩，长内容最多占可用高度的九成。
Future<T?> showWenyouSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showModalBottomSheet<T>(
  context: context,
  sheetAnimationStyle: wenyouOverlayMotion(context, sheet: true),
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: dismissible,
  enableDrag: dismissible,
  showDragHandle: dismissible,
  constraints: BoxConstraints(
    maxWidth: context.wenyouTokens.pageContentMaxWidth,
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(
      top: dismissible ? 0 : context.wenyouTokens.space12,
      bottom: MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) => ConstrainedBox(
          constraints: BoxConstraints(maxHeight: constraints.maxHeight * .9),
          child: builder(context),
        ),
      ),
    ),
  ),
);

/// 标题和动作随内容一起滚动，键盘和大字号不会挤掉正文操作。
class WenyouSheetBody extends StatelessWidget {
  const WenyouSheetBody({
    required this.title,
    required this.slivers,
    this.actions = const [],
    this.scrollKey,
    this.onClose,
    this.closeEnabled = true,
    this.showHeader = true,
    super.key,
  });

  final String title;
  final List<Widget> slivers;
  final List<Widget> actions;
  final Key? scrollKey;
  final VoidCallback? onClose;
  final bool closeEnabled;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final body = CustomScrollView(
          key: scrollKey,
          shrinkWrap: true,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                wenyouHorizontalPagePadding(
                  context,
                  availableWidth: constraints.maxWidth,
                ),
                0,
                wenyouHorizontalPagePadding(
                  context,
                  availableWidth: constraints.maxWidth,
                ),
                tokens.space16,
              ),
              sliver: SliverMainAxisGroup(
                slivers: [
                  if (showHeader)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: tokens.space12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.wenyouOverlayTitle,
                                ),
                              ),
                            ),
                            ...actions,
                            IconButton(
                              tooltip: '关闭$title',
                              style: ButtonStyle(
                                shape: WidgetStatePropertyAll(
                                  RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      tokens.radiusControl,
                                    ),
                                  ),
                                ),
                                side: WidgetStateProperty.resolveWith(
                                  (states) =>
                                      states.contains(WidgetState.focused)
                                      ? BorderSide(
                                          color: tokens.focus,
                                          width: 2,
                                        )
                                      : BorderSide.none,
                                ),
                              ),
                              onPressed: closeEnabled
                                  ? onClose ?? () => Navigator.of(context).pop()
                                  : null,
                              icon: const WenyouIcon(WenyouIconIds.actionClose),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ...slivers,
                ],
              ),
            ),
          ],
        );
        if (showHeader) return body;
        return Semantics(
          key: const Key('wenyou-sheet-dismiss'),
          container: true,
          explicitChildNodes: true,
          namesRoute: true,
          label: title,
          onDismiss: closeEnabled
              ? onClose ?? () => Navigator.of(context).pop()
              : null,
          child: body,
        );
      },
    );
  }
}
