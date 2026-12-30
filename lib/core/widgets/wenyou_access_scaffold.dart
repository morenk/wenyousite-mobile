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
    this.routeLabel,
    this.footer,
    super.key,
  });

  final Widget child;
  final String? title;
  final String? routeLabel;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final background = wenyouBrowsePageBackground(context);
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Scaffold(
      backgroundColor: background,
      appBar: canPop
          ? AppBar(
              backgroundColor: background,
              toolbarHeight: tokens.minimumTouchTarget,
            )
          : null,
      body: OutlinedButtonTheme(
        data: OutlinedButtonThemeData(
          style: Theme.of(context).outlinedButtonTheme.style?.copyWith(
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(WidgetState.focused)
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
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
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
                          SizedBox(height: tokens.space24),
                          WenyouPanel(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (title case final heading?) ...[
                                  Semantics(
                                    header: true,
                                    namesRoute: true,
                                    child: Text(
                                      heading,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.wenyouSectionTitle,
                                    ),
                                  ),
                                  SizedBox(height: tokens.space24),
                                ],
                                InputDecorationTheme(
                                  data: Theme.of(context).inputDecorationTheme
                                      .copyWith(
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
      ),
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
        ColorFiltered(
          colorFilter: ColorFilter.mode(
            tokens.brandForeground,
            BlendMode.srcIn,
          ),
          child: const WenyouBrandMark.decorative(
            key: Key('auth-brand-mark'),
            size: WenyouBrandContract.authMarkSize,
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

class WenyouGuestAccess extends StatelessWidget {
  const WenyouGuestAccess({
    required this.routeLabel,
    required this.returnTo,
    required this.loginKey,
    required this.restoring,
    this.footer,
    super.key,
  });

  final String routeLabel;
  final String returnTo;
  final Key loginKey;
  final bool restoring;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    if (restoring) {
      return const Scaffold(
        body: Center(
          child: WenyouCircularProgressIndicator(semanticsLabel: '正在恢复登录'),
        ),
      );
    }
    return WenyouAccessScaffold(
      routeLabel: routeLabel,
      footer: footer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            key: loginKey,
            onPressed: () =>
                context.push(AppRouteLocations.login(returnTo: returnTo)),
            child: const Text('登录'),
          ),
          SizedBox(height: context.wenyouTokens.space12),
          OutlinedButton(
            onPressed: () =>
                context.push(AppRouteLocations.register(returnTo: returnTo)),
            child: const Text('注册账号'),
          ),
        ],
      ),
    );
  }
}
