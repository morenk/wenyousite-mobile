import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';

/// 查询范围在输入后仍可见。清空只重置当前范围，不触发新请求。
class SearchQueryBar extends StatelessWidget {
  const SearchQueryBar({
    required this.scope,
    required this.hint,
    required this.keyPrefix,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    required this.onClear,
    this.autofocus = false,
    super.key,
  });

  final String scope;
  final String hint;
  final String keyPrefix;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;
  final VoidCallback onClear;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final style = Theme.of(context).textTheme.wenyouCompactBody;
    final lineSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    return Padding(
      padding: EdgeInsets.only(top: lineSize / 2 + tokens.space4),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => TextField(
                key: Key('$keyPrefix-query-input'),
                controller: controller,
                focusNode: focusNode,
                autofocus: autofocus,
                textInputAction: TextInputAction.search,
                maxLength: 100,
                style: style,
                decoration: InputDecoration(
                  labelText: scope,
                  hintText: hint,
                  counterText: '',
                  isDense: true,
                  constraints: BoxConstraints(
                    minHeight: tokens.minimumTouchTarget,
                  ),
                  contentPadding: EdgeInsets.all(tokens.space12),
                  suffixIcon: value.text.isEmpty
                      ? null
                      : IconButton(
                          key: Key('$keyPrefix-clear'),
                          tooltip: '清空搜索',
                          onPressed: () {
                            controller.clear();
                            onClear();
                            focusNode.requestFocus();
                          },
                          icon: const WenyouIcon(WenyouIconIds.actionClose),
                        ),
                ),
                onChanged: (text) {
                  if (text.isEmpty) onClear();
                },
                onSubmitted: (_) => onSubmitted(),
              ),
            ),
          ),
          SizedBox(width: tokens.space4),
          TextButton(
            key: Key('$keyPrefix-submit'),
            onPressed: onSubmitted,
            style: TextButton.styleFrom(
              foregroundColor: tokens.brandForeground,
              minimumSize: Size.square(tokens.minimumTouchTarget),
              padding: EdgeInsets.symmetric(horizontal: tokens.space8),
            ),
            child: const Text('搜索'),
          ),
        ],
      ),
    );
  }
}
