import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_progress_indicator.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';

/// 登录表单和游客入口共用品牌、操作宽度和可滚动的安全区。
class WenyouAccessScaffold extends StatelessWidget {
  const WenyouAccessScaffold({
    required this.child,
    this.title,
    this.step,
    this.headingAction,
    this.embedded = false,
    this.routeLabel,
    this.footer,
    super.key,
  });

  final Widget child;
  final String? title;
  final int? step;
  final Widget? headingAction;
  final bool embedded;
  final String? routeLabel;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final background = wenyouBrowsePageBackground(context);
    final body = OutlinedButtonTheme(
      data: OutlinedButtonThemeData(
        style: Theme.of(context).outlinedButtonTheme.style?.copyWith(
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? tokens.border
                  : states.contains(WidgetState.focused)
                  ? tokens.focus
                  : tokens.input,
              width: states.contains(WidgetState.focused) ? 2 : 1,
            ),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? tokens.mutedText
                : tokens.brandForeground,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? tokens.softPanel
                : tokens.panel,
          ),
        ),
      ),
      child: Semantics(
        container: true,
        namesRoute: routeLabel != null,
        label: routeLabel,
        explicitChildNodes: true,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Align(
                  alignment: const Alignment(0, -0.35),
                  child: WenyouContentFrame(
                    maxWidth: 480,
                    top: tokens.space16,
                    bottom: tokens.space24,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AuthBrandHeader(),
                        SizedBox(height: tokens.space20),
                        WenyouPanel(
                          padding: EdgeInsets.all(
                            constraints.maxWidth < 360
                                ? tokens.space16
                                : tokens.space20,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (title case final heading?) ...[
                                _AccessHeader(
                                  title: heading,
                                  step: step,
                                  action: headingAction,
                                ),
                                SizedBox(height: tokens.space16),
                              ],
                              InputDecorationTheme(
                                data: Theme.of(context).inputDecorationTheme
                                    .copyWith(
                                      fillColor: tokens.softPanel,
                                      helperMaxLines: 4,
                                      errorMaxLines: 5,
                                    ),
                                child: child,
                              ),
                            ],
                          ),
                        ),
                        if (footer case final below?) ...[
                          SizedBox(height: tokens.space12),
                          below,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (embedded) return body;
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Scaffold(
      backgroundColor: background,
      appBar: canPop
          ? AppBar(
              backgroundColor: background,
              toolbarHeight: tokens.minimumTouchTarget,
              leading: const BackButton(),
            )
          : null,
      body: body,
    );
  }
}

class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Row(
      key: const Key('auth-brand-header'),
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.brandSurface,
            borderRadius: BorderRadius.circular(tokens.radiusPanel),
          ),
          child: Padding(
            padding: EdgeInsets.all(tokens.space4),
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                tokens.brandForeground,
                BlendMode.srcIn,
              ),
              child: const WenyouBrandMark.decorative(
                key: Key('auth-brand-mark'),
                size: WenyouBrandContract.authMarkSize,
              ),
            ),
          ),
        ),
        SizedBox(width: tokens.space12),
        Flexible(
          child: Text(
            WenyouBrandContract.name,
            style: Theme.of(
              context,
            ).textTheme.wenyouPageTitle.copyWith(color: tokens.brandForeground),
          ),
        ),
      ],
    );
  }
}

enum WenyouGuestDestination {
  profile('我的', '个人中心', WenyouIconIds.navigationProfile),
  messages('消息', '消息中心', WenyouIconIds.navigationMessages),
  following('关注动态', '登录后查看关注动态', WenyouIconIds.identityMembers);

  const WenyouGuestDestination(this.label, this.title, this.icon);
  final String label;
  final String title;
  final String icon;
}

class WenyouGuestAccess extends StatelessWidget {
  const WenyouGuestAccess({
    required this.destination,
    required this.returnTo,
    required this.loginKey,
    required this.restoring,
    this.footer,
    super.key,
  });

  final WenyouGuestDestination destination;
  final String returnTo;
  final Key loginKey;
  final bool restoring;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final inline = destination == WenyouGuestDestination.following;
    if (restoring) {
      const indicator = Center(
        child: WenyouCircularProgressIndicator(semanticsLabel: '正在恢复登录'),
      );
      return inline ? indicator : const Scaffold(body: indicator);
    }
    final tokens = context.wenyouTokens;
    return WenyouAccessScaffold(
      embedded: inline,
      routeLabel: destination.label,
      footer: footer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WenyouEmptyState(
            key: ValueKey(destination),
            icon: destination.icon,
            title: destination.title,
          ),
          SizedBox(height: tokens.space20),
          FilledButton.icon(
            key: loginKey,
            onPressed: () =>
                context.push(AppRouteLocations.login(returnTo: returnTo)),
            icon: const WenyouIcon(WenyouIconIds.actionLogin, size: 20),
            label: const Text('登录'),
          ),
          SizedBox(height: tokens.space12),
          WenyouAccessSwitch(
            onPressed: () =>
                context.push(AppRouteLocations.register(returnTo: returnTo)),
          ),
        ],
      ),
    );
  }
}

/// 保留独立次按钮和方向。注册向前，返回登录向后。
class WenyouAccessSwitch extends StatelessWidget {
  const WenyouAccessSwitch({
    required this.onPressed,
    this.back = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final gap = SizedBox(width: context.wenyouTokens.space8);
    return OutlinedButton(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (back) ...[
            const WenyouIcon(WenyouIconIds.navigationBack, size: 18),
            gap,
          ],
          Flexible(
            child: Text(back ? '返回登录' : '注册账号', textAlign: TextAlign.center),
          ),
          if (!back) ...[
            gap,
            const WenyouIcon(WenyouIconIds.navigationForward, size: 18),
          ],
        ],
      ),
    );
  }
}

class _AccessHeader extends StatelessWidget {
  const _AccessHeader({required this.title, this.step, this.action});
  final String title;
  final int? step;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      spacing: tokens.space8,
      runSpacing: tokens.space8,
      children: [
        Semantics(
          header: true,
          namesRoute: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.wenyouSectionTitle,
          ),
        ),
        ?action,
        if (step case final current?)
          Semantics(
            label: '第 $current 步，共 2 步',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final index in [1, 2])
                  Container(
                    margin: EdgeInsets.only(right: tokens.space4),
                    width: tokens.space20,
                    height: tokens.space4,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(tokens.radiusPill),
                      color: index <= current
                          ? tokens.brandForeground
                          : tokens.input,
                    ),
                  ),
                SizedBox(width: tokens.space4),
                Text(
                  '$current / 2',
                  style: Theme.of(context).textTheme.wenyouCaptionEmphasis
                      .copyWith(color: tokens.mutedText),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
