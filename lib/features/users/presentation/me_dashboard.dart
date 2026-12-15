import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_filter_controls.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_nested_scroll.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/stickers/application/sticker_collection_controller.dart';
import 'package:wenyousite_mobile/features/users/application/me_profile_controller.dart';
import 'package:wenyousite_mobile/features/users/application/public_user_controller.dart';
import 'package:wenyousite_mobile/features/users/domain/me_profile_models.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_content_dashboard.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_personal_tools.dart';
import 'package:wenyousite_mobile/features/users/presentation/me_profile_summary.dart';
import 'package:wenyousite_mobile/features/wallet/application/wallet_controllers.dart';

class MeSettingsButton extends StatelessWidget {
  const MeSettingsButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('me-open-settings'),
    tooltip: '账号设置',
    onPressed: () => context.pushNamed('me-settings'),
    icon: const WenyouIcon(WenyouIconIds.actionSettings),
  );
}

void _showRefreshFailure(BuildContext context, ApiFailure failure) {
  final message = wenyouFailureMessage(failure);
  if (message != null) {
    showWenyouSnackBar(
      context,
      message,
      pacing: WenyouSnackBarPacing.extended,
      tone: WenyouSnackBarTone.error,
    );
  }
}

class MeDashboard extends ConsumerStatefulWidget {
  const MeDashboard({
    required this.profile,
    required this.walletProvider,
    required this.userMoments,
    super.key,
  });

  final MeProfileModel profile;
  final AutoDisposeStateNotifierProvider<WalletController, WalletState>
  walletProvider;
  final MeUserMomentsIntegration? userMoments;

  @override
  ConsumerState<MeDashboard> createState() => _MeDashboardState();
}

class _MeDashboardState extends ConsumerState<MeDashboard> {
  final Set<int> _visitedTabs = {0};
  final ScrollController _outerScrollController = ScrollController();
  var _activeIndex = 0;
  var _refreshGestureEligible = false;

  @override
  void dispose() {
    _outerScrollController.dispose();
    super.dispose();
  }

  void _selectTab(MeContentTab selected) {
    if (_activeIndex == selected.index &&
        _visitedTabs.contains(selected.index)) {
      return;
    }
    setState(() {
      _activeIndex = selected.index;
      _visitedTabs.add(selected.index);
    });
    final tab = selected.publicUserTab;
    if (tab != null) {
      unawaited(
        ref
            .read(meUserContentControllerProvider(widget.profile.id).notifier)
            .selectTab(tab),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      meProfileControllerProvider.select((value) => value.refreshFailure),
      (previous, next) {
        if (next != null && next != previous) {
          _showRefreshFailure(context, next);
        }
      },
    );
    final walletState = ref.watch(widget.walletProvider);
    final stickersEnabled = ref.watch(stickersEnabledProvider);
    ref.listen(
      meUserContentControllerProvider(
        widget.profile.id,
      ).select((value) => value.transientFailure),
      (previous, next) {
        if (next != null && next != previous) {
          _showRefreshFailure(context, next);
        }
      },
    );
    return WenyouRefreshIndicator(
      key: const Key('me-dashboard-refresh'),
      semanticsLabel: '刷新我的主页',
      notificationPredicate: _refreshNotificationPredicate,
      onRefresh: _refreshDashboard,
      child: NestedScrollView(
        key: const PageStorageKey('me-dashboard-scroll'),
        controller: _outerScrollController,
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(
            child: WenyouConstrainedWidth(
              child: MeProfileSummary(
                profile: widget.profile,
                balance: walletState.summary?.balance,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: WenyouConstrainedWidth(
              child: MePersonalTools(stickersEnabled: stickersEnabled),
            ),
          ),
          WenyouPinnedHeader(
            child: ColoredBox(
              color: context.wenyouTokens.panel,
              child: WenyouContentFrame(
                child: Row(
                  children: [
                    Expanded(
                      child: WenyouContentTabs<MeContentTab>(
                        key: const Key('me-content-tabs'),
                        keyPrefix: 'me-content',
                        semanticsLabel: '我的主页内容',
                        placement: WenyouTabPlacement.embedded,
                        options: [
                          for (final tab in MeContentTab.values)
                            WenyouFilterOption(value: tab, label: tab.label),
                        ],
                        selected: MeContentTab.values[_activeIndex],
                        onSelected: _selectTab,
                      ),
                    ),
                    const MeSettingsButton(),
                  ],
                ),
              ),
            ),
          ),
        ],
        body: IndexedStack(
          index: _activeIndex,
          children: [
            for (var index = 0; index < MeContentTab.values.length; index++)
              _visitedTabs.contains(index)
                  ? MeContentTabBody(
                      key: PageStorageKey('me-content-tab-$index'),
                      tab: MeContentTab.values[index],
                      userId: widget.profile.id,
                      userMomentsBuilder: widget.userMoments?.builder,
                      onSelectTab: _selectTab,
                    )
                  : const SizedBox.expand(),
          ],
        ),
      ),
    );
  }

  bool _refreshNotificationPredicate(ScrollNotification notification) {
    if (notification.depth != 1 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      _refreshGestureEligible =
          !_outerScrollController.hasClients ||
          _outerScrollController.position.pixels <=
              _outerScrollController.position.minScrollExtent;
      return _refreshGestureEligible;
    }
    final eligible = _refreshGestureEligible;
    if (notification is ScrollEndNotification) {
      _refreshGestureEligible = false;
    }
    return eligible;
  }

  Future<void> _refreshDashboard() async {
    final activeTab = MeContentTab.values[_activeIndex];
    await Future.wait([
      ref.read(meProfileControllerProvider.notifier).refresh(),
      _refreshWallet(widget.walletProvider),
      switch (activeTab) {
        MeContentTab.moments =>
          widget.userMoments?.refresh(widget.profile.id) ?? Future.value(),
        MeContentTab.createdThreads ||
        MeContentTab.playedThreads ||
        MeContentTab.replies =>
          ref
              .read(meUserContentControllerProvider(widget.profile.id).notifier)
              .refreshActive(),
      },
    ]);
  }

  Future<void> _refreshWallet(
    AutoDisposeStateNotifierProvider<WalletController, WalletState> provider,
  ) async {
    await ref.read(provider.notifier).retrySummary();
    if (!mounted) return;
    final failure = ref.read(provider).summaryFailure;
    if (failure != null) _showRefreshFailure(context, failure);
  }
}
