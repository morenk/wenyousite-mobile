import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';

/// 带图标的设置行和自定义摘要共用边距，窄屏大字优先保留六字标题所需的宽度。
EdgeInsetsDirectional wenyouSettingsIconRowPadding(BuildContext context) {
  final tokens = context.wenyouTokens;
  final narrow =
      MediaQuery.sizeOf(context).width < 360 &&
      MediaQuery.textScalerOf(context).scale(16) > 20;
  return EdgeInsetsDirectional.only(
    start: tokens.space16,
    end: narrow ? tokens.space8 : tokens.space16,
  );
}

/// 设置入口的语义图标保持轻底色，不独立成为可点击控件。
class WenyouSettingsIcon extends StatelessWidget {
  const WenyouSettingsIcon(this.icon, {this.color, super.key});

  final String icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return ExcludeSemantics(
      child: Container(
        width: tokens.space32,
        height: tokens.space32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tokens.softPanel,
          borderRadius: BorderRadius.circular(tokens.radiusControl),
        ),
        child: WenyouIcon(
          icon,
          size: WenyouIconContract.defaultSize,
          color: color ?? tokens.mutedText,
        ),
      ),
    );
  }
}

/// 设置入口只展示名称和当前值，操作后果由目标页面说明。
class WenyouSettingsLink extends StatelessWidget {
  const WenyouSettingsLink({
    required this.title,
    required this.onTap,
    this.icon,
    this.value,
    this.destructive = false,
    this.enabled = true,
    this.isBusy = false,
    this.contentPadding,
    super.key,
  });

  final String title;
  final VoidCallback? onTap;
  final String? icon;
  final String? value;
  final bool destructive;
  final bool enabled;
  final bool isBusy;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final actionable = enabled && !isBusy && onTap != null;
    final largeText = MediaQuery.textScalerOf(context).scale(16) > 20;
    final color = !enabled
        ? Theme.of(context).disabledColor
        : destructive
        ? Theme.of(context).colorScheme.error
        : null;
    return ListTile(
      enabled: enabled,
      contentPadding:
          contentPadding ??
          (icon == null ? null : wenyouSettingsIconRowPadding(context)),
      minTileHeight: tokens.minimumTouchTarget + tokens.space8,
      minLeadingWidth: tokens.space32,
      horizontalTitleGap: tokens.space12,
      titleTextStyle: Theme.of(
        context,
      ).textTheme.wenyouRowTitle.copyWith(fontWeight: FontWeight.w400),
      leading: icon == null ? null : WenyouSettingsIcon(icon!, color: color),
      title: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: largeText ? tokens.space8 : tokens.space12,
        runSpacing: tokens.space4,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.wenyouRowTitle.copyWith(
              color: color,
              fontWeight: FontWeight.w400,
            ),
          ),
          if (value != null)
            Text(
              value!,
              style: Theme.of(context).textTheme.wenyouCompactBody.copyWith(
                color: enabled ? tokens.mutedText : color,
              ),
            ),
        ],
      ),
      trailing: isBusy
          ? SizedBox.square(
              dimension: tokens.space20,
              child: const WenyouCircularProgressIndicator(strokeWidth: 2),
            )
          : actionable
          ? WenyouIcon(WenyouIconIds.navigationNext, color: color)
          : null,
      onTap: actionable ? onTap : null,
    );
  }
}

/// 设置说明按需展开，不占用每一行的常驻副标题空间。
class WenyouSettingsToggle extends StatelessWidget {
  const WenyouSettingsToggle({
    required this.title,
    required this.value,
    required this.onChanged,
    this.help,
    this.toggleKey,
    this.icon,
    this.showHelpButton = true,
    super.key,
  });

  final String title;
  final String? help;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Key? toggleKey;
  final String? icon;
  final bool showHelpButton;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final hasHelp = help != null && help!.isNotEmpty;
    final toggle = ListTileTheme.merge(
      minLeadingWidth: tokens.space32,
      horizontalTitleGap: tokens.space12,
      child: SwitchListTile(
        key: toggleKey,
        contentPadding: icon == null
            ? null
            : wenyouSettingsIconRowPadding(context),
        title: showHelpButton || !hasHelp
            ? Text(
                title,
                style: Theme.of(context).textTheme.wenyouRowTitle.copyWith(
                  fontWeight: FontWeight.w400,
                ),
              )
            : Tooltip(
                message: help!,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.wenyouRowTitle.copyWith(
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
        secondary: icon == null
            ? null
            : WenyouSettingsIcon(
                icon!,
                color: onChanged == null
                    ? Theme.of(context).disabledColor
                    : null,
              ),
        value: value,
        onChanged: onChanged,
      ),
    );
    if (!showHelpButton || !hasHelp) return toggle;
    return Row(
      children: [
        // 说明按钮放在 SwitchListTile 的 MergeSemantics 之外，避免读屏将
        // “查看说明”和“切换设置”合为同一个操作。
        Expanded(child: toggle),
        IconButton(
          tooltip: '$title说明',
          icon: const WenyouIcon(WenyouIconIds.statusInfo),
          onPressed: () => showDialog<void>(
            context: context,
            animationStyle: wenyouOverlayMotion(context),
            builder: (context) => AlertDialog(
              scrollable: true,
              title: Text(title),
              content: Text(help!),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('关闭'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
