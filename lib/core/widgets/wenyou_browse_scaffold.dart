import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

/// 浏览页直接用栏目或查询控件标识页面。顶栏随内容增高，不裁剪大字。
class WenyouBrowseScaffold extends StatelessWidget {
  const WenyouBrowseScaffold({
    required this.label,
    required this.header,
    required this.body,
    super.key,
  });

  final String label;
  final Widget header;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Scaffold(
      backgroundColor: wenyouBrowsePageBackground(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Semantics(
              container: true,
              explicitChildNodes: true,
              namesRoute: true,
              label: label,
              child: WenyouContentFrame(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: context.wenyouTokens.minimumTouchTarget,
                  ),
                  child: canPop
                      ? Row(
                          children: [
                            IconButton(
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).backButtonTooltip,
                              icon: const WenyouIcon(
                                WenyouIconIds.navigationBack,
                              ),
                              onPressed: () => Navigator.maybePop(context),
                            ),
                            Expanded(child: header),
                          ],
                        )
                      : header,
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
