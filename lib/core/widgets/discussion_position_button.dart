import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';

/// 已有阅读顶栏中的紧凑入口，滚动只更新编号，不触发读屏播报。
class DiscussionPositionButton extends StatefulWidget {
  const DiscussionPositionButton({
    required this.reading,
    required this.onPressed,
    required this.replies,
    this.entryKey,
    super.key,
  });

  final ReadingQuickScrollController reading;
  final VoidCallback onPressed;
  final bool replies;
  final GlobalKey? entryKey;

  @override
  State<DiscussionPositionButton> createState() =>
      _DiscussionPositionButtonState();
}

class _DiscussionPositionButtonState extends State<DiscussionPositionButton> {
  int? _number;
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    widget.reading.addListener(_onReading);
    _number = widget.reading.visibleBookmark?.number;
    _hidden = widget.entryKey != null;
    widget.reading.scheduleSnapshot();
  }

  @override
  void didUpdateWidget(DiscussionPositionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reading != widget.reading) {
      oldWidget.reading.removeListener(_onReading);
      widget.reading.addListener(_onReading);
    }
    if (oldWidget.reading != widget.reading ||
        oldWidget.entryKey != widget.entryKey) {
      _number = widget.reading.visibleBookmark?.number;
      _hidden = widget.entryKey != null;
      widget.reading.scheduleSnapshot();
    }
  }

  void _onReading() {
    final number = widget.reading.visibleBookmark?.number;
    final entry = widget.entryKey;
    final hidden =
        entry != null &&
        (number == null || widget.reading.isEntryVisible(entry));
    if (number == _number && hidden == _hidden) return;
    setState(() {
      _number = number;
      _hidden = hidden;
    });
  }

  @override
  void dispose() {
    widget.reading.removeListener(_onReading);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final number = _number;
    final label = number == null ? '定位' : '#$number';
    final tokens = context.wenyouTokens;
    return Semantics(
      label:
          '${widget.replies ? '回复' : '楼层'}定位${number == null ? '' : '，当前 $number'}',
      button: true,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: widget.replies
              ? 92
              : (MediaQuery.sizeOf(context).width - 248).clamp(48, 128),
        ),
        child: TextButton(
          key: const Key('discussion-position-button'),
          style: TextButton.styleFrom(
            padding: EdgeInsets.symmetric(horizontal: tokens.space4),
          ),
          onPressed: widget.onPressed,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(width: tokens.space4),
              const WenyouIcon(WenyouIconIds.navigationExpand, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
