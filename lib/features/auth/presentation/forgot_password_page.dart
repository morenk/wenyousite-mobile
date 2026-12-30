import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/credential_input_policy.dart';
import 'package:wenyousite_mobile/core/application/user_facing_failure.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_access_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/auth/application/password_recovery_controller.dart';
import 'package:wenyousite_mobile/features/auth/presentation/access_form.dart';
import 'package:wenyousite_mobile/features/auth/presentation/reset_password_page.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({this.returnTo, super.key});

  final String? returnTo;

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final _providerSeed = PasswordRecoverySeed();

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  final _guide = AccessFormGuide();

  @override
  void dispose() {
    _guide.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!_guide.validate(_formKey)) return;
    FocusScope.of(context).unfocus();
    final succeeded = await ref
        .read(passwordRecoveryControllerProvider(_providerSeed).notifier)
        .requestCode(_emailController.text);
    if (!mounted) return;
    if (!succeeded) {
      _guide.revealFailure();
      return;
    }
    final state = ref.read(passwordRecoveryControllerProvider(_providerSeed));
    final normalizedEmail = _emailController.text.trim().toLowerCase();
    context.pushReplacementNamed(
      'reset-password',
      queryParameters: widget.returnTo == null
          ? const {}
          : {'returnTo': widget.returnTo!},
      extra: PasswordResetRouteData(
        initialEmail: normalizedEmail,
        codeRecentlySent: true,
        codeDeliveryUncertain: state.codeDeliveryUncertain,
        deliveryNotice: state.codeDeliveryUncertain
            ? UserFacingFailure.fromApi(state.failure, treatAsWrite: true)
            : null,
        resendSecondsRemaining: state.resendSecondsRemaining,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.wenyouTokens;
    final state = ref.watch(passwordRecoveryControllerProvider(_providerSeed));
    return WenyouAccessScaffold(
      title: '找回密码',
      step: 1,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('forgot-password-email'),
              focusNode: _guide.node(const Key('forgot-password-email')),
              controller: _emailController,
              enabled: !state.isBusy,
              autofillHints: const [AutofillHints.email],
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: state.isBusy || state.resendSecondsRemaining > 0
                  ? null
                  : (_) => _requestCode(),
              decoration: const InputDecoration(
                labelText: '注册邮箱',
                prefixIcon: WenyouIcon(WenyouIconIds.statusMail),
              ),
              validator: (value) => CredentialInputPolicy.validateEmail(
                value,
                emptyMessage: '请输入注册邮箱',
              ),
            ),
            if (state.failure != null) ...[
              SizedBox(height: tokens.space16),
              WenyouFailureBanner(
                key: _guide.failureKey,
                failure: state.failure!,
                action: TextButton(
                  onPressed: ref
                      .read(
                        passwordRecoveryControllerProvider(
                          _providerSeed,
                        ).notifier,
                      )
                      .clearFailure,
                  child: const Text('知道了'),
                ),
              ),
            ],
            SizedBox(height: tokens.space24),
            WenyouAsyncPrimaryButton(
              key: const Key('forgot-password-submit'),
              label: state.resendSecondsRemaining > 0
                  ? '${state.resendSecondsRemaining} 秒后重试'
                  : '发送重置验证码',
              loadingLabel: '正在发送验证码',
              icon: WenyouIconIds.actionSend,
              isLoading: state.isRequestingCode,
              onPressed: state.isBusy || state.resendSecondsRemaining > 0
                  ? null
                  : _requestCode,
            ),
            SizedBox(height: tokens.space12),
            WenyouAccessSwitch(
              back: true,
              key: const Key('forgot-password-login'),
              onPressed: state.isBusy ? null : _goToLogin,
            ),
          ],
        ),
      ),
    );
  }

  void _goToLogin() {
    context.goNamed(
      'login',
      queryParameters: widget.returnTo == null
          ? const {}
          : {'returnTo': widget.returnTo!},
    );
  }
}
