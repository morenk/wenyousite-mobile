import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_settings_row.dart';

/// 个人常用入口随资料区滚动，内容页签独立吸顶。
class MePersonalTools extends StatelessWidget {
  const MePersonalTools({required this.stickersEnabled, super.key});

  final bool stickersEnabled;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final entries = [
      _ToolEntry(
        key: const Key('me-open-bookmarks'),
        icon: WenyouIconIds.actionBookmark,
        label: '收藏夹',
        onPressed: () => context.pushNamed('me-bookmarks'),
      ),
      _ToolEntry(
        key: const Key('me-recent-reading'),
        icon: WenyouIconIds.statusHistory,
        label: '足迹',
        onPressed: () => context.pushNamed(AppRouteNames.recentReading),
      ),
      if (stickersEnabled)
        _ToolEntry(
          key: const Key('me-open-stickers'),
          icon: WenyouIconIds.actionAddReaction,
          label: '表情包',
          onPressed: () => context.pushNamed('me-stickers'),
        ),
      _ToolEntry(
        key: const Key('me-open-wallet'),
        icon: WenyouIconIds.economyWallet,
        label: '油卡',
        onPressed: () => context.pushNamed('wallet'),
      ),
      _ToolEntry(
        key: const Key('me-open-settings'),
        icon: WenyouIconIds.actionSettings,
        label: '设置',
        onPressed: () => context.pushNamed(AppRouteNames.meSettings),
      ),
    ];
    return Semantics(
      key: const Key('me-personal-tools'),
      container: true,
      explicitChildNodes: true,
      label: '个人工具',
      child: Material(
        color: tokens.panel,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.space16,
            vertical: tokens.space4,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              var widestLabel = 0.0;
              for (final entry in entries) {
                final label = TextPainter(
                  text: TextSpan(
                    text: entry.label,
                    style: Theme.of(context).textTheme.wenyouCompactBody,
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();
                widestLabel = math.max(widestLabel, label.width);
                label.dispose();
              }
              final minimumWidth = math.max(
                tokens.minimumTouchTarget,
                widestLabel + tokens.space4 * 2,
              );
              final capacity = (constraints.maxWidth / minimumWidth)
                  .floor()
                  .clamp(1, entries.length);
              // 根据真实可用宽度平衡每行入口，兼容大字和表情功能关闭。
              final rows = (entries.length / capacity).ceil();
              final columns = (entries.length / rows).ceil();
              final cellWidth = constraints.maxWidth / columns;
              final iconWithGap = tokens.space32 + tokens.space8;
              final inline =
                  cellWidth >= widestLabel + iconWithGap + tokens.space8 * 2;
              return Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final entry in entries)
                    SizedBox(
                      width: cellWidth,
                      child: entry.buildButton(context, inline: inline),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ToolEntry {
  const _ToolEntry({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.key,
  });

  final String icon;
  final Key key;
  final String label;
  final VoidCallback onPressed;

  Widget buildButton(BuildContext context, {required bool inline}) {
    final tokens = context.wenyouTokens;
    final iconBox = WenyouSettingsIcon(icon, color: tokens.brandForeground);
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.wenyouCompactBody,
    );
    return Semantics(
      key: key,
      label: label,
      button: true,
      onTap: onPressed,
      excludeSemantics: true,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: tokens.text,
          minimumSize: Size(
            tokens.minimumTouchTarget,
            tokens.minimumTouchTarget,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: inline ? tokens.space8 : tokens.space4,
            vertical: tokens.space4,
          ),
        ),
        child: inline
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconBox,
                  SizedBox(width: tokens.space8),
                  Flexible(child: text),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  iconBox,
                  SizedBox(height: tokens.space4),
                  text,
                ],
              ),
      ),
    );
  }
}
