import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

/// 左滑、长按和可见的更多按钮共用操作面板。手势本身不移动或取消收藏。
class BookmarkManageGestures extends StatefulWidget {
  const BookmarkManageGestures({
    required this.onManage,
    required this.child,
    super.key,
  });
  final VoidCallback? onManage;
  final Widget child;

  @override
  State<BookmarkManageGestures> createState() => _BookmarkManageGesturesState();
}

class _BookmarkManageGesturesState extends State<BookmarkManageGestures> {
  double _distance = 0;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onManage != null;
    return GestureDetector(
      excludeFromSemantics: true,
      onLongPress: widget.onManage,
      onHorizontalDragStart: enabled ? (_) => _distance = 0 : null,
      onHorizontalDragUpdate: enabled
          ? (event) => _distance += event.delta.dx
          : null,
      onHorizontalDragEnd: !enabled
          ? null
          : (_) {
              if (_distance <= -context.wenyouTokens.minimumTouchTarget &&
                  ModalRoute.isCurrentOf(context) != false) {
                widget.onManage?.call();
              }
            },
      child: widget.child,
    );
  }
}

enum _BookmarkOrder { original, reverse, title }

typedef BookmarkView = ({bool searching, bool managedPaging});

/// 只检索此收藏夹内已获准显示的字段。沿原游标补页，不把检索词传给服务端。
class BookmarkBrowser<T> extends StatefulWidget {
  const BookmarkBrowser({
    required this.items,
    required this.searchText,
    required this.title,
    required this.builder,
    required this.hasMore,
    required this.loadMore,
    required this.busy,
    required this.failed,
    super.key,
  });
  final List<T> items;
  final String Function(T) searchText;
  final String Function(T) title;
  final bool hasMore;
  final bool busy;
  final bool failed;
  final Future<void> Function() loadMore;
  final Widget Function(List<T> items, BookmarkView view) builder;
  @override
  State<BookmarkBrowser<T>> createState() => _BookmarkBrowserState<T>();
}

class _BookmarkBrowserState<T> extends State<BookmarkBrowser<T>> {
  final _query = TextEditingController();
  var _order = _BookmarkOrder.original;
  Timer? _timer;
  int _remaining = 0;
  bool _running = false;
  String get _needle => _query.text.trim().toLowerCase();
  bool get _filtered => _needle.isNotEmpty || _order != _BookmarkOrder.original;
  @override
  void dispose() {
    _timer?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _update() {
    _timer?.cancel();
    setState(() => _remaining = 0);
    if (!_filtered) return;
    _timer = Timer(const Duration(milliseconds: 350), _continue);
  }

  void _continue() {
    if (!mounted || !_filtered || !widget.hasMore) return;
    setState(() => _remaining = 5);
    _next();
  }

  void _next() {
    if (!mounted ||
        _remaining <= 0 ||
        _running ||
        widget.busy ||
        widget.failed ||
        !widget.hasMore ||
        !_filtered) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent == false) {
      setState(() => _remaining = 0);
      return;
    }
    _running = true;
    _remaining--;
    widget.loadMore().whenComplete(() {
      if (!mounted) return;
      _running = false;
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) => _next());
    });
  }

  @override
  void didUpdateWidget(covariant BookmarkBrowser<T> old) {
    super.didUpdateWidget(old);
    if (_remaining > 0 && !widget.busy && widget.hasMore && !widget.failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _next());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final needle = _needle;
    final result = needle.isEmpty
        ? widget.items
        : widget.items
              .where(
                (item) =>
                    widget.searchText(item).toLowerCase().contains(needle),
              )
              .toList();
    final sorted = switch (_order) {
      _BookmarkOrder.original => result,
      _BookmarkOrder.reverse => result.reversed.toList(),
      _BookmarkOrder.title =>
        result.toList()
          ..sort((a, b) => widget.title(a).compareTo(widget.title(b))),
    };
    final view = (searching: needle.isNotEmpty, managedPaging: _filtered);
    if (widget.items.isEmpty && !_filtered && _query.text.isEmpty) {
      return widget.builder(sorted, view);
    }
    final more = _filtered && widget.hasMore;
    return PopScope<Object?>(
      canPop: _query.text.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _query.text.isEmpty) return;
        FocusScope.of(context).unfocus();
        _query.clear();
        _update();
      },
      child: Column(
        children: [
          WenyouConstrainedWidth(
            child: Padding(
              key: const Key('bookmark-browse-tools'),
              padding: EdgeInsets.symmetric(
                horizontal: tokens.space12,
                vertical: tokens.space4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('bookmark-search'),
                      controller: _query,
                      style: Theme.of(context).textTheme.wenyouCompactBody,
                      onChanged: (_) => _update(),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: '搜索收藏',
                        isDense: true,
                        prefixIcon: const WenyouIcon(
                          WenyouIconIds.actionSearch,
                          size: 18,
                        ),
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: '清空搜索',
                                onPressed: () {
                                  _query.clear();
                                  _update();
                                },
                                icon: const WenyouIcon(
                                  WenyouIconIds.actionClose,
                                  size: 18,
                                ),
                              ),
                      ),
                    ),
                  ),
                  SizedBox(width: tokens.space8),
                  WenyouDropdownFilter<_BookmarkOrder>(
                    key: const Key('bookmark-order'),
                    tooltip: '收藏排序',
                    selectedLabel: _order == _BookmarkOrder.original
                        ? '排序'
                        : null,
                    appearance: WenyouDropdownFilterAppearance.toolbar,
                    highlighted: _order != _BookmarkOrder.original,
                    selected: _order,
                    options: const [
                      WenyouFilterOption(
                        value: _BookmarkOrder.original,
                        label: '默认',
                      ),
                      WenyouFilterOption(
                        value: _BookmarkOrder.reverse,
                        label: '倒序',
                      ),
                      WenyouFilterOption(
                        value: _BookmarkOrder.title,
                        label: '标题',
                      ),
                    ],
                    onSelected: (value) {
                      _order = value;
                      _update();
                    },
                  ),
                ],
              ),
            ),
          ),
          if (more && !widget.failed)
            if (_running || _remaining > 0 || widget.busy)
              const WenyouLinearProgressIndicator()
            else
              TextButton(onPressed: _continue, child: const Text('继续检索其余收藏')),
          if (needle.isNotEmpty &&
              sorted.isEmpty &&
              !more &&
              !widget.failed &&
              !widget.busy)
            const Padding(padding: EdgeInsets.all(12), child: Text('没有匹配的收藏')),
          Expanded(child: widget.builder(sorted, view)),
        ],
      ),
    );
  }
}
