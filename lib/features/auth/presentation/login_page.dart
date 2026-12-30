import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/internal_location.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/credential_input_policy.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_access_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_password_field.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/auth/application/login_controller.dart';
import 'package:wenyousite_mobile/features/auth/presentation/access_form.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({
    this.returnTo,
    this.passwordResetSucceeded = false,
    super.key,
  });

  final String? returnTo;
  final bool passwordResetSucceeded;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _accountController = TextEditingController();
  final _passwordController = TextEditingController();

  final _guide = AccessFormGuide();

  @override
  void dispose() {
    _guide.dispose();
    _accountController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_guide.validate(_formKey)) return;
    FocusScope.of(context).unfocus();
    final succeeded = await ref
        .read(loginControllerProvider.notifier)
        .submit(
          account: _accountController.text,
          password: _passwordController.text,
        );
    if (succeeded && mounted) {
      context.go(sanitizeReturnLocation(widget.returnTo));
    } else if (mounted) {
      final failure = ref.read(loginControllerProvider).failure;
      if (failure != null) {
        _guide.revealFailure(
          failure.businessCode == 40110 ? const Key('login-password') : null,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final state = ref.watch(loginControllerProvider);
    final session = ref.watch(sessionControllerProvider);
    final invalidationMessage = _invalidationMessage(session.reason);
    final auxiliaryStyle = OutlinedButton.styleFrom(
      side: BorderSide(color: tokens.border),
      foregroundColor: tokens.text,
      padding: EdgeInsets.symmetric(horizontal: tokens.space12),
      textStyle: Theme.of(context).textTheme.wenyouCompactBody,
    );
    return WenyouAccessScaffold(
      title: '登录账号',
      headingAction: OutlinedButton.icon(
        style: auxiliaryStyle.copyWith(
          backgroundColor: WidgetStatePropertyAll(tokens.accentedBackground),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? tokens.mutedText
                : tokens.brandForeground,
          ),
          side: const WidgetStatePropertyAll(BorderSide.none),
        ),
        key: const Key('login-forgot-password'),
        onPressed: state.isSubmitting
            ? null
            : () => context.pushNamed(
                AppRouteNames.forgotPassword,
                queryParameters: widget.returnTo == null
                    ? const {}
                    : {'returnTo': widget.returnTo!},
              ),
        icon: const WenyouIcon(WenyouIconIds.actionResetPassword, size: 18),
        label: const Text('找回密码'),
      ),
      footer: Center(
        child: OutlinedButton.icon(
          style: auxiliaryStyle,
          key: const Key('login-open-appeals'),
          onPressed: state.isSubmitting
              ? null
              : () => context.push(AppRouteLocations.moderationAppeals),
          icon: const WenyouIcon(WenyouIconIds.moderationDecision, size: 18),
          label: const Text('账号申诉'),
        ),
      ),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (invalidationMessage != null) ...[
                WenyouStatusBanner(
                  message: invalidationMessage,
                  tone: WenyouStatusTone.accent,
                  action: Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      key: const Key('continue-as-guest'),
                      onPressed: state.isSubmitting
                          ? null
                          : () async {
                              await ref
                                  .read(sessionControllerProvider.notifier)
                                  .logoutLocally();
                              if (context.mounted) {
                                context.go(AppRouteLocations.home);
                              }
                            },
                      child: const Text('以游客身份继续'),
                    ),
                  ),
                ),
                SizedBox(height: tokens.space20),
              ],
              if (widget.passwordResetSucceeded && state.failure == null) ...[
                const WenyouStatusBanner(
                  key: Key('login-password-reset-success'),
                  message: '密码已重置，所有旧登录终端均已退出。请使用新密码重新登录。',
                  tone: WenyouStatusTone.success,
                ),
                SizedBox(height: tokens.space20),
              ],
              TextFormField(
                key: const Key('login-account'),
                focusNode: _guide.node(const Key('login-account')),
                controller: _accountController,
                enabled: !state.isSubmitting,
                autofillHints: const [
                  AutofillHints.username,
                  AutofillHints.email,
                ],
                decoration: const InputDecoration(
                  labelText: '邮箱或用户名',
                  prefixIcon: WenyouIcon(WenyouIconIds.identityMember),
                ),
                textInputAction: TextInputAction.next,
                validator: (value) =>
                    value == null || value.trim().isEmpty ? '请输入邮箱或用户名' : null,
              ),
              SizedBox(height: tokens.space16),
              WenyouPasswordField(
                textFieldKey: const Key('login-password'),
                focusNode: _guide.node(const Key('login-password')),
                controller: _passwordController,
                enabled: !state.isSubmitting,
                autofillHints: const [AutofillHints.password],
                label: '密码',
                textInputAction: TextInputAction.done,
                onFieldSubmitted: state.isSubmitting ? null : (_) => _submit(),
                validator: (value) =>
                    CredentialInputPolicy.validateCurrentPassword(
                      value,
                      minimumLength: 8,
                      emptyMessage: '请输入密码',
                    ),
              ),
              if (state.failure != null) ...[
                SizedBox(height: tokens.space16),
                WenyouFailureBanner(
                  key: _guide.failureKey,
                  failure: state.failure!,
                ),
              ],
              SizedBox(height: tokens.space24),
              WenyouAsyncPrimaryButton(
                key: const Key('login-submit'),
                label: '登录',
                icon: WenyouIconIds.actionLogin,
                loadingLabel: '正在登录',
                isLoading: state.isSubmitting,
                onPressed: _submit,
              ),
              SizedBox(height: tokens.space12),
              WenyouAccessSwitch(
                key: const Key('login-register'),
                onPressed: state.isSubmitting
                    ? null
                    : () => context.pushReplacement(
                        AppRouteLocations.register(returnTo: widget.returnTo),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String? _invalidationMessage(SessionInvalidationReason? reason) {
  return switch (reason) {
    SessionInvalidationReason.revoked => '当前登录已被撤销，请重新登录。',
    SessionInvalidationReason.compromised => '检测到登录安全风险，请重新登录。',
    SessionInvalidationReason.locked => '账号已被锁定，请联系站点管理员。',
    SessionInvalidationReason.deactivated => '账号已注销，当前会话已退出。',
    SessionInvalidationReason.refreshFailed => '登录已失效，请重新登录。',
    null => null,
  };
}
