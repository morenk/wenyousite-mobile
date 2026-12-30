import 'package:flutter/widgets.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/reading_layout.dart';

/// 仅作用于阅读页正文，编辑器、动态、外层导航仍使用各自的排版。
class ReadingLayoutScope extends InheritedWidget {
  const ReadingLayoutScope({
    required this.layout,
    required this.immersive,
    required super.child,
    super.key,
  });
  final ReadingLayout layout;
  final bool immersive;

  static ReadingLayoutScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReadingLayoutScope>();

  static double horizontal(BuildContext context, double normal) =>
      switch (maybeOf(context)?.layout.margin) {
        ReadingSpacing.compact => context.wenyouTokens.space8,
        ReadingSpacing.relaxed => normal + context.wenyouTokens.space8,
        _ => normal,
      };

  static double lineHeight(BuildContext context, double normal) =>
      switch (maybeOf(context)?.layout.lines) {
        ReadingSpacing.compact => normal - .2,
        ReadingSpacing.relaxed => normal + .2,
        _ => normal,
      };

  static double paragraphGap(BuildContext context) =>
      switch (maybeOf(context)?.layout.paragraphs) {
        ReadingSpacing.normal => context.wenyouTokens.space8,
        ReadingSpacing.relaxed => context.wenyouTokens.space16,
        _ => 0,
      };

  @override
  bool updateShouldNotify(ReadingLayoutScope oldWidget) =>
      layout != oldWidget.layout || immersive != oldWidget.immersive;
}
