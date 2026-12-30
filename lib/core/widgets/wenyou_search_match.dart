import 'package:flutter/material.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 搜索词是普通输入，不能被当作正则或 Markdown 重新解释。
RegExp literalSearchPattern(String query) => RegExp(
  query.trim().split(RegExp(r'\s+')).map(RegExp.escape).join(r'\s+'),
  caseSensitive: false,
  unicode: true,
);

/// 用完整可见文字寻找首个命中，按字素裁切，避免截断组合符或 emoji。
String centeredSearchExcerpt(
  String text,
  Match hit,
  int capacity, {
  int lineInset = 0,
}) {
  final before = text.substring(0, hit.start).characters;
  final after = text.substring(hit.end).characters;
  final matched = hit.group(0)!;
  final spare = capacity - matched.characters.length;
  if (spare >= before.length + after.length) return text;
  final budget = (spare - 2).clamp(0, capacity);
  final left = (budget ~/ 2 - lineInset)
      .clamp(budget - after.length, budget)
      .clamp(0, before.length);
  final right = (budget - left).clamp(0, after.length);
  return [
    if (before.length > left) '…',
    before.takeLast(left),
    matched,
    after.take(right),
    if (after.length > right) '…',
  ].join();
}

Widget wenyouSearchText(
  String text, {
  required String? query,
  required TextStyle style,
  int? maxLines,
  TextAlign? textAlign,
  Key? key,
}) {
  final pattern = query == null || query.trim().isEmpty
      ? null
      : literalSearchPattern(query);
  final first = pattern?.firstMatch(text);
  if (pattern == null || first == null) {
    return Text(
      text,
      key: key,
      style: style,
      maxLines: maxLines,
      textAlign: textAlign,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
  Widget buildText(BuildContext context, String excerpt) {
    final tokens = context.wenyouTokens;
    final matchStyle = TextStyle(
      color: tokens.onBrandSurface,
      backgroundColor: tokens.brandSurface,
      fontWeight: FontWeight.w700,
    );
    final spans = <TextSpan>[];
    var start = 0;
    for (final hit in pattern.allMatches(excerpt)) {
      if (start < hit.start) {
        spans.add(TextSpan(text: excerpt.substring(start, hit.start)));
      }
      spans.add(TextSpan(text: hit.group(0), style: matchStyle));
      start = hit.end;
    }
    if (start < excerpt.length) {
      spans.add(TextSpan(text: excerpt.substring(start)));
    }
    return Text.rich(
      TextSpan(children: spans),
      key: key,
      style: style,
      maxLines: maxLines,
      textAlign: textAlign,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }

  if (maxLines == null) {
    return Builder(builder: (context) => buildText(context, text));
  }
  return LayoutBuilder(
    builder: (context, constraints) {
      final em = MediaQuery.textScalerOf(context).scale(style.fontSize!);
      final capacity = constraints.hasBoundedWidth
          ? (constraints.maxWidth / em).floor() * maxLines
          : text.length;
      // 偶数行的正中恰好是换行处，向前留四分之一行，减少短词被截成两行。
      final inset = maxLines.isEven ? capacity ~/ maxLines ~/ 4 : 0;
      return buildText(
        context,
        centeredSearchExcerpt(text, first, capacity, lineInset: inset),
      );
    },
  );
}
