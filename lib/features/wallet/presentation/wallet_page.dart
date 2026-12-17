import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/navigation/wenyou_page_transitions.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_avatar_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_card_button.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_pagination.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_refresh_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_settings_body.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_sliver_panel.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/wallet/application/wallet_controllers.dart';
import 'package:wenyousite_mobile/features/wallet/domain/wallet_models.dart';
import 'package:wenyousite_mobile/features/wallet/presentation/daily_check_in_status.dart';
import 'package:wenyousite_mobile/features/wallet/presentation/wallet_widgets.dart';

class WalletPage extends ConsumerWidget {
  const WalletPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionKey = walletSessionKey(ref);
    final provider = walletControllerProvider(sessionKey);
    final state = ref.watch(provider);
    return Scaffold(
      backgroundColor: wenyouPersonalPageBackground(context),
      appBar: AppBar(
        backgroundColor: wenyouPersonalPageBackground(context),
        title: const Text('油卡'),
      ),
      body: WenyouRefreshIndicator(
        onRefresh: () => ref.read(provider.notifier).refresh(),
        child: CustomScrollView(
          key: const PageStorageKey('wallet-page-scroll'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: _pagePadding(context),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _WalletSummaryPanel(
                          state: state,
                          onRetry: () =>
                              ref.read(provider.notifier).retrySummary(),
                        ),
                        SizedBox(height: context.wenyouTokens.cardGap),
                      ],
                    ),
                  ),
                  _WalletTransactionsPanel(
                    state: state,
                    onRetry: () =>
                        ref.read(provider.notifier).retryTransactions(),
                    onLoadMore: () => ref.read(provider.notifier).loadMore(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  EdgeInsets _pagePadding(BuildContext context) {
    final tokens = context.wenyouTokens;
    final horizontal = wenyouHorizontalPagePadding(context);
    return EdgeInsets.fromLTRB(
      horizontal,
      tokens.space16,
      horizontal,
      tokens.space32,
    );
  }
}

class _WalletSummaryPanel extends StatelessWidget {
  const _WalletSummaryPanel({required this.state, required this.onRetry});

  final WalletState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final summary = state.summary;
    final content = summary == null
        ? state.isLoadingSummary
              ? const _WalletLoading(label: '正在读取温油余额…')
              : WenyouRetryFailure(
                  icon: WenyouIconIds.statusOffline,
                  title: '温油余额加载失败',
                  message: state.summaryFailure?.userMessage ?? '请稍后重试。',
                  failure: state.summaryFailure,
                  retryKey: const Key('wallet-summary-retry'),
                  onRetry: onRetry,
                  retryLabel: '重试余额',
                )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '温油余额',
                          style: Theme.of(context).textTheme.wenyouCompactBody
                              .copyWith(color: tokens.mutedText),
                        ),
                        SizedBox(height: tokens.space4),
                        Semantics(
                          label: '温油余额 ${summary.balance} 升',
                          child: Text.rich(
                            TextSpan(
                              text: WenyouAmount.format(summary.balance),
                              children: [
                                TextSpan(
                                  text: ' 升',
                                  style: Theme.of(context)
                                      .textTheme
                                      .wenyouCompactBody
                                      .copyWith(fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                            style: Theme.of(
                              context,
                            ).textTheme.wenyouMetricValue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: tokens.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.accentedBackground,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 52,
                      child: WenyouIcon(
                        WenyouIconIds.actionTip,
                        color: tokens.brandForeground,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: tokens.space16),
              Divider(color: tokens.border),
              SizedBox(height: tokens.space12),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStat(
                      label: '累计收到',
                      value:
                          '${WenyouAmount.format(summary.receivedTipTotal)} 升',
                    ),
                  ),
                  SizedBox(
                    height: tokens.minimumTouchTarget,
                    child: const VerticalDivider(),
                  ),
                  Expanded(
                    child: _SummaryStat(
                      label: '收到次数',
                      value: '${summary.receivedTipCount} 次',
                    ),
                  ),
                ],
              ),
              if (state.summaryFailure != null) ...[
                SizedBox(height: tokens.space12),
                WenyouRetryFailure(
                  inline: true,
                  message: '余额刷新失败，当前仍显示上次结果。',
                  failure: state.summaryFailure,
                  onRetry: onRetry,
                  retryLabel: '重新刷新',
                ),
              ],
            ],
          );
    return WenyouPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          content,
          SizedBox(height: tokens.space16),
          Divider(color: tokens.border),
          SizedBox(height: tokens.space16),
          const DailyCheckInStatus(embedded: true),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.wenyouCompactBody.copyWith(color: tokens.mutedText),
        ),
        SizedBox(height: tokens.space4),
        Text(
          value,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.wenyouUtilityRowTitle.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _WalletTransactionsPanel extends StatelessWidget {
  const _WalletTransactionsPanel({
    required this.state,
    required this.onRetry,
    required this.onLoadMore,
  });

  final WalletState state;
  final VoidCallback onRetry;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return WenyouSliverPanel(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const WenyouSectionHeader(title: '收支记录'),
              SizedBox(height: tokens.space16),
              if (state.transactions.isEmpty && state.isLoadingTransactions)
                const _WalletLoading(label: '正在读取温油流水…')
              else if (state.transactions.isEmpty &&
                  state.transactionsFailure != null)
                WenyouRetryFailure(
                  icon: WenyouIconIds.statusOffline,
                  title: '温油流水加载失败',
                  message: state.transactionsFailure!.userMessage,
                  failure: state.transactionsFailure,
                  retryKey: const Key('wallet-transactions-retry'),
                  onRetry: onRetry,
                  retryLabel: '重试',
                )
              else if (state.transactions.isEmpty)
                const WenyouEmptyState(
                  icon: WenyouIconIds.economyTransaction,
                  title: '暂无收支记录',
                ),
            ],
          ),
        ),
        if (state.transactions.isNotEmpty) ...[
          if (state.transactionsFailure != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: tokens.space12),
                child: WenyouRetryFailure(
                  inline: true,
                  message: '收支记录刷新失败，当前仍显示上次结果。',
                  failure: state.transactionsFailure,
                  onRetry: onRetry,
                  retryLabel: '重新刷新',
                  retryKey: const Key('wallet-transactions-refresh-retry'),
                ),
              ),
            ),
          SliverList.separated(
            itemCount: state.transactions.length,
            separatorBuilder: (_, _) => Divider(color: tokens.border),
            itemBuilder: (context, index) => _TransactionTile(
              key: ValueKey(
                'wallet-transaction-${state.transactions[index].id}',
              ),
              transaction: state.transactions[index],
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WenyouPaginationFooter(
                  hasMore: state.hasMore,
                  isLoading: state.isLoadingMore,
                  failure: state.loadMoreFailure,
                  onLoadMore: onLoadMore,
                  showEndLabel: false,
                  retryLabel: '重试加载',
                  loadMoreKey: const Key('wallet-load-more'),
                  retryKey: const Key('wallet-load-more-retry'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction, super.key});

  final WalletTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final income = transaction.direction == WalletTransactionDirection.income;
    final title = _title(transaction);
    final detail = transaction.type == WalletTransactionType.tip && income
        ? '对方投入 ${WenyouAmount.format(transaction.grossAmount)} 升，'
              '实际到账 ${WenyouAmount.format(transaction.recipientAmount)} 升'
        : null;
    final amount =
        '${income ? '+' : '−'}${WenyouAmount.format(transaction.amount)} 升';
    final amountStyle = Theme.of(context).textTheme.wenyouUtilityCompactTitle
        .copyWith(
          color: income ? tokens.brandForeground : tokens.text,
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        );
    final content = Padding(
      padding: EdgeInsets.symmetric(vertical: tokens.space12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          transaction.type == WalletTransactionType.dailyCheckIn
              ? CircleAvatar(
                  backgroundColor: tokens.accentedBackground,
                  child: WenyouIcon(
                    WenyouIconIds.economyTransaction,
                    color: tokens.brandForeground,
                  ),
                )
              : _CounterpartyAvatar(counterparty: transaction.counterparty),
          SizedBox(width: tokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final amountPainter = TextPainter(
                      text: TextSpan(text: amount, style: amountStyle),
                      textDirection: Directionality.of(context),
                      textScaler: MediaQuery.textScalerOf(context),
                    )..layout();
                    final inline =
                        amountPainter.width +
                            tokens.space12 +
                            MediaQuery.textScalerOf(context).scale(120) <=
                        constraints.maxWidth;
                    amountPainter.dispose();
                    final titleWidget = Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.wenyouCompactTitle,
                    );
                    final amountWidget = Text(
                      // 窄屏按千分位分组换行，读屏仍得到完整精确金额。
                      inline ? amount : _wrapAmountGroups(amount),
                      semanticsLabel: amount,
                      style: amountStyle,
                    );
                    return inline
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: titleWidget),
                              SizedBox(width: tokens.space12),
                              amountWidget,
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleWidget,
                              SizedBox(height: tokens.space4),
                              amountWidget,
                            ],
                          );
                  },
                ),
                SizedBox(height: tokens.space4),
                Wrap(
                  spacing: tokens.space12,
                  runSpacing: tokens.space4,
                  children: [
                    Text(
                      formatWenyouExactTime(transaction.createdAt),
                      style: Theme.of(context).textTheme.wenyouCaption.copyWith(
                        color: tokens.mutedText,
                      ),
                    ),
                    Text(
                      _wrapAmountGroups(
                        '余额 ${WenyouAmount.format(transaction.balanceAfter)} 升',
                      ),
                      semanticsLabel:
                          '余额 ${WenyouAmount.format(transaction.balanceAfter)} 升',
                      style: Theme.of(context).textTheme.wenyouCaption.copyWith(
                        color: tokens.mutedText,
                      ),
                    ),
                  ],
                ),
                if (detail != null) ...[
                  SizedBox(height: tokens.space4),
                  Text(
                    detail,
                    style: Theme.of(
                      context,
                    ).textTheme.wenyouCaption.copyWith(color: tokens.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    final path = _targetPath(transaction.target);
    return path == null
        ? content
        : Material(
            type: MaterialType.transparency,
            child: WenyouCardButton(
              onTap: () => context.push(
                path,
                extra: WenyouCardOrigin.capture(
                  context,
                  corners: BorderRadius.circular(tokens.radiusControl),
                ),
              ),
              borderRadius: BorderRadius.circular(tokens.radiusControl),
              child: content,
            ),
          );
  }

  String _title(WalletTransaction item) {
    if (item.type == WalletTransactionType.dailyCheckIn) return '每日在线签到';
    final targetTitle = item.target.title?.trim();
    final target = targetTitle != null && targetTitle.isNotEmpty
        ? '「$targetTitle」'
        : item.counterparty?.username ?? '用户';
    return item.direction == WalletTransactionDirection.expense
        ? '投入给$target'
        : '${item.counterparty?.username ?? '用户'} 的投入';
  }

  String? _targetPath(WalletTransactionTarget target) {
    final id = target.id;
    if (id == null) return null;
    return switch (target.type) {
      WalletTargetType.thread => AppRouteLocations.thread(id),
      WalletTargetType.user => AppRouteLocations.user(id),
      WalletTargetType.moment => AppRouteLocations.moment(id),
      WalletTargetType.none => null,
    };
  }
}

String _wrapAmountGroups(String value) => value.replaceAll(',', ',\u200b');

class _CounterpartyAvatar extends StatelessWidget {
  const _CounterpartyAvatar({required this.counterparty});

  final WalletCounterparty? counterparty;

  @override
  Widget build(BuildContext context) {
    return WenyouAvatar(
      username: counterparty?.username ?? '',
      avatarUrl: counterparty?.avatarUrl,
      size: 40,
    );
  }
}

class _WalletLoading extends StatelessWidget {
  const _WalletLoading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: tokens.space24),
        child: Column(
          children: [
            const WenyouCircularProgressIndicator(),
            SizedBox(height: tokens.space12),
            Text(label),
          ],
        ),
      ),
    );
  }
}
