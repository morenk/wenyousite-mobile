import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/reading_layout.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation.dart';
import 'package:wenyousite_mobile/core/widgets/discussion_navigation_feedback.dart';
import 'package:wenyousite_mobile/core/widgets/reading_layout_scope.dart';
import 'package:wenyousite_mobile/core/widgets/reading_quick_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/reading_search_match.dart';
import 'package:wenyousite_mobile/core/widgets/reading_settings_sheet.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sheet.dart';

/// 楼层与楼中楼共用页面内阅读状态；退出沉浸不会丢弃滚动树和临时书签。
class ReadingScaffold<S> extends ConsumerStatefulWidget {
  const ReadingScaffold({
    required this.navigation,
    required this.canPop,
    required this.onFallback,
    required this.ready,
    required this.replies,
    required this.maxNumber,
    required this.appBar,
    required this.body,
    required this.bottomNavigationBar,
    this.routeKey,
    this.scaffoldKey,
    this.updates,
    super.key,
  });

  final DiscussionNavigation<S> navigation;
  final bool canPop;
  final VoidCallback onFallback;
  final bool ready;
  final bool replies;
  final int maxNumber;
  final PreferredSizeWidget appBar;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? updates;
  final Key? routeKey;
  final Key? scaffoldKey;

  @override
  ConsumerState<ReadingScaffold<S>> createState() => _ReadingScaffoldState<S>();
}

class _ReadingScaffoldState<S> extends ConsumerState<ReadingScaffold<S>> {
  bool _immersive = false;

  void _setImmersive(bool enabled) {
    widget.navigation.reading.preserveVisiblePosition();
    setState(() => _immersive = enabled);
  }

  Future<void> _openSettings() async {
    final reading = widget.navigation.reading;
    reading.close();
    final immersive = await showWenyouSheet<bool>(
      context: context,
      builder: (_) =>
          ReadingSettingsSheet(replies: widget.replies, immersive: _immersive),
    );
    if (mounted && immersive != null) _setImmersive(immersive);
  }

  @override
  Widget build(BuildContext context) {
    final layout = ref.watch(readingLayoutProvider).layout;
    final immersive = _immersive && widget.ready;
    final navigation = widget.navigation;
    final tokens = context.wenyouTokens;
    return PopScope<Object?>(
      key: widget.routeKey,
      canPop: widget.canPop && !immersive,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !mounted) return;
        if (immersive) {
          _setImmersive(false);
        } else {
          widget.onFallback();
        }
      },
      child: _ReadingSettingsAccess(
        onOpen: _openSettings,
        child: Scaffold(
          key: widget.scaffoldKey,
          appBar: immersive ? null : widget.appBar,
          floatingActionButton: widget.ready && navigation.canReturn
              ? Material(
                  color: tokens.softPanel,
                  shape: StadiumBorder(side: BorderSide(color: tokens.border)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: TextButton(
                          onPressed: () async {
                            await returnToDiscussion(context, navigation);
                            if (mounted) setState(() {});
                          },
                          child: const Text(
                            '回到刚才',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭回到刚才',
                        onPressed: () => setState(navigation.forgetPrevious),
                        icon: const WenyouIcon(WenyouIconIds.actionClose),
                      ),
                    ],
                  ),
                )
              : null,
          body: SafeArea(
            top: immersive,
            bottom: false,
            left: false,
            right: false,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ReadingLayoutScope(
                  layout: layout,
                  immersive: immersive,
                  child: widget.body,
                ),
                if (widget.ready &&
                    !navigation.canReturn &&
                    widget.updates != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: widget.updates!,
                  ),
              ],
            ),
          ),
          // 预留查找和专注控件的真实高度，浮动返回入口始终在其上方。
          bottomNavigationBar:
              !widget.ready && widget.bottomNavigationBar == null
              ? null
              : SafeArea(
                  top: false,
                  bottom: immersive,
                  left: false,
                  right: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.ready) ...[
                        const ReadingSearchControls(),
                        if (immersive ||
                            layout.indicator != ReadingIndicator.hidden)
                          Material(
                            color: tokens.background,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (layout.indicator != ReadingIndicator.hidden)
                                  Flexible(
                                    child: _ReadingIndicator(
                                      reading: navigation.reading,
                                      mode: layout.indicator,
                                      replies: widget.replies,
                                      maxNumber: widget.maxNumber,
                                    ),
                                  ),
                                if (immersive) ...[
                                  const ReadingSettingsButton(),
                                  IconButton(
                                    tooltip: '退出专注',
                                    onPressed: () => _setImmersive(false),
                                    icon: const WenyouIcon(
                                      WenyouIconIds.actionExitFullscreen,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                      if (!immersive && widget.bottomNavigationBar != null)
                        widget.bottomNavigationBar!,
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ReadingIndicator extends StatelessWidget {
  const _ReadingIndicator({
    required this.reading,
    required this.mode,
    required this.replies,
    required this.maxNumber,
  });
  final ReadingQuickScrollController reading;
  final ReadingIndicator mode;
  final bool replies;
  final int maxNumber;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return ListenableBuilder(
      listenable: reading,
      builder: (context, _) {
        final number = reading.visibleBookmark?.number;
        final label = number == null
            ? (replies ? '原楼层' : '正文')
            : mode == ReadingIndicator.progress && maxNumber >= number
            ? '#$number / $maxNumber'
            : replies
            ? '回复 #$number'
            : '#$number 楼';
        return Padding(
          padding: EdgeInsets.symmetric(
            vertical: tokens.space4,
            horizontal: tokens.space8,
          ),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
      },
    );
  }
}

class ReadingSettingsButton extends StatelessWidget {
  const ReadingSettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '阅读设置',
    icon: const WenyouIcon(WenyouIconIds.actionSettings),
    onPressed: context
        .dependOnInheritedWidgetOfExactType<_ReadingSettingsAccess>()!
        .onOpen,
  );
}

class _ReadingSettingsAccess extends InheritedWidget {
  const _ReadingSettingsAccess({required this.onOpen, required super.child});
  final VoidCallback onOpen;

  @override
  bool updateShouldNotify(_ReadingSettingsAccess oldWidget) =>
      onOpen != oldWidget.onOpen;
}
