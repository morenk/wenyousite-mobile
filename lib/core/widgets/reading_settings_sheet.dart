import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/reading_layout.dart';
import 'package:wenyousite_mobile/core/application/thread_font_preference.dart';
import 'package:wenyousite_mobile/core/widgets/reading_layout_scope.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';

class ReadingSettingsSheet extends ConsumerStatefulWidget {
  const ReadingSettingsSheet({
    required this.replies,
    required this.immersive,
    super.key,
  });
  final bool replies;
  final bool immersive;
  @override
  ConsumerState<ReadingSettingsSheet> createState() =>
      _ReadingSettingsSheetState();
}

class _ReadingSettingsSheetState extends ConsumerState<ReadingSettingsSheet> {
  late ReadingLayout _draft = ref.read(readingLayoutProvider).layout;
  bool _saving = false;
  bool _failed = false;

  Future<void> _apply(bool immersive) async {
    if (_saving) return;
    setState(() => _saving = true);
    final ok = await ref.read(readingLayoutProvider.notifier).save(_draft);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(immersive);
    } else {
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final typography = Theme.of(context).textTheme;
    final loadFailed = ref.watch(readingLayoutProvider).loadingFailed;
    final fontSize = ref.watch(threadBodyFontSizeProvider);
    final compact =
        MediaQuery.textScalerOf(context).scale(14) > 20 ||
        MediaQuery.sizeOf(context).width < 350;
    Widget options<T>(
      String title,
      T selected,
      Map<T, String> choices,
      ValueChanged<T> onChanged,
    ) {
      final label = Text(title, style: typography.wenyouRowTitle);
      final buttons = Row(
        children: [
          for (final item in choices.entries)
            Expanded(
              child: Semantics(
                selected: selected == item.key,
                child: TextButton(
                  key: ValueKey('reading-$title-${item.value}'),
                  onPressed: _saving
                      ? null
                      : () => setState(() => onChanged(item.key)),
                  style: TextButton.styleFrom(
                    foregroundColor: selected == item.key
                        ? tokens.brandForeground
                        : tokens.mutedText,
                    backgroundColor: selected == item.key
                        ? tokens.softPanel
                        : null,
                    minimumSize: Size.square(tokens.minimumTouchTarget),
                    padding: EdgeInsets.symmetric(horizontal: tokens.space4),
                  ),
                  child: Text(item.value, textAlign: TextAlign.center),
                ),
              ),
            ),
        ],
      );
      return Padding(
        padding: EdgeInsets.only(top: tokens.space8),
        child: compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [label, buttons],
              )
            : Row(
                children: [
                  SizedBox(width: 72, child: label),
                  Expanded(child: buttons),
                ],
              ),
      );
    }

    const spacings = {
      ReadingSpacing.compact: '紧凑',
      ReadingSpacing.normal: '默认',
      ReadingSpacing.relaxed: '宽松',
    };
    return WenyouSheetBody(
      title: '阅读设置',
      closeEnabled: !_saving,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReadingLayoutScope(
                layout: _draft,
                immersive: false,
                child: Builder(
                  builder: (context) {
                    final style = typography.wenyouReadingBody.copyWith(
                      fontSize: fontSize,
                      height: ReadingLayoutScope.lineHeight(context, 1.8),
                    );
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        color: tokens.softPanel,
                        borderRadius: BorderRadius.circular(tokens.radiusCard),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: ReadingLayoutScope.horizontal(
                            context,
                            tokens.space16,
                          ),
                          vertical: tokens.space8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('夜色渐深，窗边的灯亮了。', style: style),
                            SizedBox(
                              height: ReadingLayoutScope.paragraphGap(context),
                            ),
                            Text('他翻开下一页。', style: style),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              options(
                '行距',
                _draft.lines,
                spacings,
                (v) => _draft = _draft.copyWith(lines: v),
              ),
              options(
                '段距',
                _draft.paragraphs,
                const {
                  ReadingSpacing.compact: '默认',
                  ReadingSpacing.normal: '适中',
                  ReadingSpacing.relaxed: '宽松',
                },
                (v) => _draft = _draft.copyWith(paragraphs: v),
              ),
              options('左右边距', _draft.margin, const {
                ReadingSpacing.compact: '窄',
                ReadingSpacing.normal: '默认',
                ReadingSpacing.relaxed: '宽',
              }, (v) => _draft = _draft.copyWith(margin: v)),
              options('进度', _draft.indicator, {
                ReadingIndicator.hidden: '关闭',
                ReadingIndicator.number: widget.replies ? '回复号' : '楼层',
                ReadingIndicator.progress: '总进度',
              }, (v) => _draft = _draft.copyWith(indicator: v)),
              if (_failed || loadFailed)
                Text(
                  _failed ? '保存失败，请重试。' : '读取失败，已使用默认排版。',
                  style: typography.wenyouCaption,
                ),
              SizedBox(height: tokens.space12),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: tokens.space8,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: tokens.accentedBackground,
                      foregroundColor: tokens.onAccentedBackground,
                      side: BorderSide(
                        color: tokens.brandForeground.withValues(alpha: .45),
                      ),
                    ),
                    icon: WenyouIcon(
                      widget.immersive
                          ? WenyouIconIds.actionExitFullscreen
                          : WenyouIconIds.actionFullscreen,
                    ),
                    label: Text(
                      widget.immersive ? '退出专注' : '专注阅读',
                      semanticsLabel: widget.immersive
                          ? '退出专注，关闭沉浸模式'
                          : '专注阅读，切换沉浸模式',
                    ),
                    onPressed: _saving ? null : () => _apply(!widget.immersive),
                  ),
                  FilledButton(
                    onPressed: _saving ? null : () => _apply(widget.immersive),
                    child: Text(_failed ? '重试' : '完成'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
