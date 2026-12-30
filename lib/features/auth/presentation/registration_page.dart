import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wenyousite_foundation/wenyousite_foundation.dart';
import 'package:wenyousite_mobile/app/app_route_locations.dart';
import 'package:wenyousite_mobile/app/internal_location.dart';
import 'package:wenyousite_mobile/app/wenyou_text_styles.dart';
import 'package:wenyousite_mobile/app/wenyou_theme_tokens.dart';
import 'package:wenyousite_mobile/core/application/credential_input_policy.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_access_scaffold.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_password_field.dart';
import 'package:wenyousite_mobile/core/widgets/wenyou_ui.dart';
import 'package:wenyousite_mobile/features/auth/application/registration_controller.dart';
import 'package:wenyousite_mobile/features/auth/presentation/access_form.dart';

class RegistrationPage extends ConsumerStatefulWidget {
  const RegistrationPage({this.returnTo, super.key});

  final String? returnTo;

  @override
  ConsumerState<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends ConsumerState<RegistrationPage> {
  final _emailFormKey = GlobalKey<FormState>();
  final _detailsFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _guide = AccessFormGuide();

  @override
  void dispose() {
    _guide.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!_guide.validate(_emailFormKey)) return;
    FocusScope.of(context).unfocus();
    final sent = await ref
        .read(registrationControllerProvider.notifier)
        .requestCode(_emailController.text);
    if (mounted && !sent) _guide.revealFailure();
  }

  Future<void> _resend() async {
    final sent = await ref
        .read(registrationControllerProvider.notifier)
        .resendCode();
    if (!mounted) return;
    if (sent) {
      // 不明投递时旧码仍可能可用。
      if (!ref.read(registrationControllerProvider).codeDeliveryUncertain) {
        _codeController.clear();
      }
      _guide.revealField(const Key('register-code'));
    } else {
      _guide.revealFailure();
    }
  }

  Future<void> _complete() async {
    if (!_guide.validate(_detailsFormKey)) return;
    FocusScope.of(context).unfocus();
    final succeeded = await ref
        .read(registrationControllerProvider.notifier)
        .complete(
          code: _codeController.text,
          username: _usernameController.text,
          password: _passwordController.text,
        );
    if (succeeded && mounted) {
      context.go(sanitizeReturnLocation(widget.returnTo));
    } else if (mounted) {
      final failure = ref.read(registrationControllerProvider).failure;
      if (failure != null) {
        _guide.revealFailure(
          isVerificationFailure(failure)
              ? const Key('register-code')
              : failure.businessCode == 40902
              ? const Key('register-username')
              : null,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registrationControllerProvider);
    final enteringEmail = state.step == RegistrationStep.email;
    return WenyouAccessScaffold(
      title: enteringEmail ? '注册账号' : '验证邮箱',
      step: enteringEmail ? 1 : 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (enteringEmail)
            _buildEmailStep(context, state)
          else
            _buildVerifyStep(context, state),
          SizedBox(height: context.wenyouTokens.space12),
          WenyouAccessSwitch(
            back: true,
            key: const Key('register-login'),
            onPressed: state.isBusy
                ? null
                : () => context.pushReplacement(
                    AppRouteLocations.login(returnTo: widget.returnTo),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep(BuildContext context, RegistrationState state) {
    final tokens = context.wenyouTokens;
    final buttonLabel = state.resendSecondsRemaining > 0
        ? '${state.resendSecondsRemaining} 秒后重试'
        : '发送验证码';
    return Form(
      key: _emailFormKey,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('register-email'),
            focusNode: _guide.node(const Key('register-email')),
            controller: _emailController,
            enabled: !state.isBusy,
            autofillHints: const [AutofillHints.email],
            keyboardType: TextInputType.emailAddress,
            onChanged: ref
                .read(registrationControllerProvider.notifier)
                .emailChanged,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: state.isBusy || state.resendSecondsRemaining > 0
                ? null
                : state.canResumeVerification
                ? (_) => ref
                      .read(registrationControllerProvider.notifier)
                      .resumeVerification()
                : (_) => _requestCode(),
            decoration: const InputDecoration(
              labelText: '邮箱',
              prefixIcon: WenyouIcon(WenyouIconIds.statusMail),
            ),
            validator: CredentialInputPolicy.validateEmail,
          ),
          if (state.failure != null && !state.codeDeliveryUncertain) ...[
            SizedBox(height: tokens.space16),
            WenyouFailureBanner(
              key: _guide.failureKey,
              failure: state.failure!,
            ),
          ],
          SizedBox(height: tokens.space24),
          if (state.canResumeVerification)
            FilledButton(
              key: const Key('register-resume-verification'),
              onPressed: ref
                  .read(registrationControllerProvider.notifier)
                  .resumeVerification,
              child: const Text('继续验证'),
            )
          else
            WenyouAsyncPrimaryButton(
              key: const Key('register-request-code'),
              label: buttonLabel,
              icon: WenyouIconIds.actionSend,
              loadingLabel: '正在发送验证码',
              isLoading: state.status == RegistrationStatus.requestingCode,
              onPressed: state.isBusy || state.resendSecondsRemaining > 0
                  ? null
                  : _requestCode,
            ),
        ],
      ),
    );
  }

  Widget _buildVerifyStep(BuildContext context, RegistrationState state) {
    final tokens = context.wenyouTokens;
    final expiry = state.codeExpiresInSeconds;
    final remaining = state.resendSecondsRemaining;
    final failure = state.failure;
    final codeError = isVerificationFailure(failure);
    final usernameError = failure?.businessCode == 40902;
    final error = failure != null && !state.codeDeliveryUncertain
        ? WenyouFailureBanner(key: _guide.failureKey, failure: failure)
        : null;
    return Form(
      key: _detailsFormKey,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: tokens.space4,
              runSpacing: tokens.space8,
              children: [
                Text(
                  expiry != null && expiry > 0 && failure == null
                      ? '验证码已发送至 ${state.email}'
                      : state.email ?? '',
                  style: Theme.of(context).textTheme.wenyouCompactBody,
                ),
                OutlinedButton(
                  key: const Key('register-edit-email'),
                  style: OutlinedButton.styleFrom(
                    textStyle: Theme.of(
                      context,
                    ).textTheme.wenyouCaptionEmphasis,
                    padding: EdgeInsets.symmetric(horizontal: tokens.space8),
                  ),
                  onPressed: state.isBusy
                      ? null
                      : () {
                          ref
                              .read(registrationControllerProvider.notifier)
                              .editEmail();
                          _codeController.clear();
                          _passwordController.clear();
                          _confirmPasswordController.clear();
                        },
                  child: const Text('修改邮箱'),
                ),
              ],
            ),
            if (state.codeDeliveryUncertain) ...[
              SizedBox(height: tokens.space8),
              WenyouStatusBanner(
                key: const Key('register-code-delivery-uncertain'),
                message: '邮件可能已经发出',
                detail: [
                  '请检查收件箱和垃圾邮件。',
                  ?wenyouFailureDetail(state.failure, treatAsWrite: true),
                ].join('\n'),
              ),
            ],
            SizedBox(height: tokens.space12),
            AccessVerificationRow(
              codeKey: const Key('register-code'),
              sendKey: const Key('register-resend-code'),
              focusNode: _guide.node(const Key('register-code')),
              controller: _codeController,
              busy: state.isBusy,
              sending: state.status == RegistrationStatus.requestingCode,
              remaining: remaining,
              onSend: _resend,
            ),
            if (codeError && error != null) ...[
              SizedBox(height: tokens.space8),
              error,
            ] else if (expiry != null) ...[
              SizedBox(height: tokens.space8),
              Text(
                expiry == 0
                    ? '验证码已过期，请重新发送'
                    : '验证码有效期剩余 ${expiry ~/ 60}:${(expiry % 60).toString().padLeft(2, '0')}',
                key: const Key('register-expiry'),
                style: Theme.of(context).textTheme.wenyouCaption.copyWith(
                  color: expiry == 0 ? tokens.destructive : tokens.mutedText,
                ),
              ),
            ],
            SizedBox(height: tokens.space16),
            TextFormField(
              key: const Key('register-username'),
              focusNode: _guide.node(const Key('register-username')),
              controller: _usernameController,
              enabled: !state.isBusy,
              autofillHints: const [AutofillHints.newUsername],
              decoration: const InputDecoration(
                labelText: '用户名',
                helperText: '2–24 位字母、数字或中文',
                prefixIcon: WenyouIcon(WenyouIconIds.identityMember),
              ),
              textInputAction: TextInputAction.next,
              validator: _validateUsername,
            ),
            if (usernameError && error != null) ...[
              SizedBox(height: tokens.space8),
              error,
            ],
            SizedBox(height: tokens.space16),
            WenyouPasswordField(
              textFieldKey: const Key('register-password'),
              focusNode: _guide.node(const Key('register-password')),
              controller: _passwordController,
              enabled: !state.isBusy,
              autofillHints: const [AutofillHints.newPassword],
              label: '密码',
              helper: AccessPasswordHint(_passwordController),
              textInputAction: TextInputAction.next,
              validator: CredentialInputPolicy.validateNewPassword,
            ),
            SizedBox(height: tokens.space16),
            WenyouPasswordField(
              textFieldKey: const Key('register-confirm-password'),
              focusNode: _guide.node(const Key('register-confirm-password')),
              controller: _confirmPasswordController,
              enabled: !state.isBusy,
              label: '确认密码',
              prefixIcon: WenyouIconIds.actionResetPassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: state.isBusy || expiry == 0
                  ? null
                  : (_) => _complete(),
              validator: (value) =>
                  value == _passwordController.text ? null : '两次输入的密码不一致',
            ),
            if (!codeError && !usernameError && error != null) ...[
              SizedBox(height: tokens.space16),
              error,
            ],
            SizedBox(height: tokens.space20),
            WenyouAsyncPrimaryButton(
              key: const Key('register-complete'),
              label: '完成注册并登录',
              loadingLabel: '正在完成注册',
              isLoading: state.status == RegistrationStatus.completing,
              icon: WenyouIconIds.actionConfirm,
              onPressed: state.isBusy || expiry == 0 ? null : _complete,
            ),
          ],
        ),
      ),
    );
  }
}

String? _validateUsername(String? value) {
  final username = value?.trim() ?? '';
  if (username.length < 2 || username.length > 24) {
    return '用户名需要 2–24 位';
  }
  if (!RegExp(r'^[A-Za-z0-9\u4E00-\u9FFF]+$').hasMatch(username)) {
    return '用户名只能包含字母、数字或中文';
  }
  return null;
}
