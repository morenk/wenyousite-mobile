import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/animation/wenyou_motion.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/home/domain/home_models.dart';

class HomeSearchHeader extends StatelessWidget {
  const HomeSearchHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final text = Theme.of(context).textTheme;
    final scaler = MediaQuery.textScalerOf(context);
    const mark = WenyouBrandContract.appBarMarkSize;
    return LayoutBuilder(
      builder: (context, constraints) {
        final nameWidth =
            tokens.space4 +
            TextPainter.computeWidth(
              text: TextSpan(
                text: WenyouBrandContract.name,
                style: text.wenyouSectionTitle,
              ),
              textDirection: Directionality.of(context),
              textScaler: scaler,
            );
        final iconWidth = tokens.space20 + tokens.space8;
        final fieldWidth = constraints.maxWidth - mark - tokens.space12;
        final available = fieldWidth - tokens.space12 * 2 - iconWidth;
        final em = scaler.scale(text.wenyouCompactBody.fontSize!);
        final showName = available - nameWidth >= 2 * em;
        final hintSpace = available - (showName ? nameWidth : 0);
        final hint = hintSpace >= em * 6 + tokens.space4
            ? '搜索全站内容'
            : hintSpace >= em * 4 + tokens.space4
            ? '全站搜索'
            : '搜索';
        return Row(
          children: [
            const WenyouBrandMark.decorative(
              key: Key('home-brand-mark'),
              size: mark,
            ),
            if (showName) ...[
              SizedBox(width: tokens.space4),
              Text(WenyouBrandContract.name, style: text.wenyouSectionTitle),
            ],
            SizedBox(width: tokens.space12),
            Expanded(
              child: OutlinedButton(
                key: const Key('home-open-search'),
                onPressed: () => context.pushNamed(AppRouteNames.search),
                style: OutlinedButton.styleFrom(
                  backgroundColor: tokens.panel,
                  foregroundColor: tokens.mutedText,
                  minimumSize: Size(
                    tokens.minimumTouchTarget,
                    tokens.space32 + tokens.space8,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: tokens.space12,
                    vertical: tokens.space4,
                  ),
                  tapTargetSize: MaterialTapTargetSize.padded,
                  alignment: AlignmentDirectional.centerStart,
                ),
                child: Row(
                  children: [
                    WenyouIcon(
                      WenyouIconIds.actionSearch,
                      size: tokens.space20,
                    ),
                    SizedBox(width: tokens.space8),
                    Flexible(
                      child: Text(
                        hint,
                        semanticsLabel: '全站搜索',
                        style: text.wenyouCompactBody.copyWith(
                          color: tokens.mutedText,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class HomeFeedFilters extends StatelessWidget {
  const HomeFeedFilters({
    required this.query,
    required this.onSortSelected,
    required this.onStatusSelected,
    super.key,
  });

  final HomeFeedQuery query;
  final ValueChanged<HomeFeedSort> onSortSelected;
  final ValueChanged<HomeThreadStatusFilter> onStatusSelected;

  @override
  Widget build(BuildContext context) {
    final duration = wenyouMotionDuration(
      context,
      WenyouFoundationMotion.standard,
    );
    return SliverFloatingHeader(
      animationStyle: AnimationStyle(
        duration: duration,
        reverseDuration: duration,
        curve: wenyouStandardMotionCurve,
        reverseCurve: wenyouExitMotionCurve,
      ),
      child: ColoredBox(
        color: wenyouBrowsePageBackground(context),
        child: WenyouContentFrame(child: LayoutBuilder(builder: _buildRow)),
      ),
    );
  }

  Widget _buildRow(BuildContext context, BoxConstraints constraints) {
    final tokens = context.wenyouTokens;
    final style = Theme.of(context).textTheme.wenyouCompactBody;
    final em = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final short = math.max(tokens.minimumTouchTarget, em * 2 + tokens.space16);
    final long = math.max(tokens.minimumTouchTarget, em * 4 + tokens.space16);

    // 按最长状态留位，改成“已停招”等较短文字时，排序按钮不换位置。
    final budget = constraints.maxWidth - tokens.space12;
    final statusWidth = WenyouDropdownFilter.toolbarWidth(
      context,
      characters: 4,
    );
    final fullWidth = short + long * 2;
    final compact = fullWidth + statusWidth > budget;
    final sortWidth = compact ? short * 3 : fullWidth;
    final useMenu = sortWidth + statusWidth > budget;
    final statusWithIcon = WenyouDropdownFilter.toolbarWidth(
      context,
      characters: 4,
      leading: true,
    );
    final withIcon = useMenu || sortWidth + statusWithIcon <= budget;
    // 额外宽度均分给排序项，状态的右缘始终和搜索框对齐。
    final spare =
        budget - sortWidth - (withIcon ? statusWithIcon : statusWidth);
    final inset =
        tokens.space8 +
        (spare / (2 * HomeFeedSort.values.length)).clamp(0.0, tokens.space8);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (useMenu)
          Flexible(
            child: WenyouDropdownFilter<HomeFeedSort>(
              key: const Key('home-sort-menu'),
              tooltip: '选择主题排序',
              appearance: WenyouDropdownFilterAppearance.toolbar,
              leadingIcon: WenyouIconIds.actionSort,
              highlighted: query.sort != HomeFeedSort.recommended,
              options: [
                for (final sort in HomeFeedSort.values)
                  WenyouFilterOption(value: sort, label: sort.label),
              ],
              selected: query.sort,
              onSelected: onSortSelected,
            ),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final sort in HomeFeedSort.values)
                _SortButton(
                  sort: sort,
                  selected: sort == query.sort,
                  compact: compact,
                  inset: inset,
                  onSelected: onSortSelected,
                ),
            ],
          ),
        Flexible(
          child: WenyouDropdownFilter<HomeThreadStatusFilter>(
            key: const Key('home-status-menu'),
            tooltip: '选择主题状态',
            leadingIcon: withIcon ? WenyouIconIds.actionFilter : null,
            appearance: WenyouDropdownFilterAppearance.toolbar,
            highlighted: query.status != HomeThreadStatusFilter.all,
            options: [
              for (final value in HomeThreadStatusFilter.values)
                WenyouFilterOption(value: value, label: value.label),
            ],
            selected: query.status,
            onSelected: onStatusSelected,
          ),
        ),
      ],
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({
    required this.sort,
    required this.selected,
    required this.compact,
    required this.inset,
    required this.onSelected,
  });

  final HomeFeedSort sort;
  final bool selected;
  final bool compact;
  final double inset;
  final ValueChanged<HomeFeedSort> onSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final label = compact
        ? switch (sort) {
            HomeFeedSort.recommended => '推荐',
            HomeFeedSort.newest => '最新',
            HomeFeedSort.active => '活跃',
          }
        : sort.label;
    return MergeSemantics(
      key: Key('home-sort-${sort.wireValue}'),
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: TextButton(
          onPressed: () => onSelected(sort),
          style: TextButton.styleFrom(
            minimumSize: Size(tokens.minimumTouchTarget, tokens.space32),
            tapTargetSize: MaterialTapTargetSize.padded,
            backgroundColor: selected ? tokens.accentedBackground : null,
            foregroundColor: selected
                ? tokens.onAccentedBackground
                : tokens.mutedText,
            textStyle: Theme.of(context).textTheme.wenyouCompactBody.copyWith(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: inset,
              vertical: tokens.space4,
            ),
          ),
          child: Text(label, semanticsLabel: sort.label),
        ),
      ),
    );
  }
}
