import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wenyousite_mobile/core/application/resend_cooldown.dart';
import 'package:wenyousite_mobile/core/network/api_failure.dart';
import 'package:wenyousite_mobile/core/network/network_providers.dart';
import 'package:wenyousite_mobile/core/network/session_controller.dart';
import 'package:wenyousite_mobile/features/auth/application/auth_ports.dart';

enum RegistrationStep { email, verify }

enum RegistrationStatus { idle, requestingCode, completing, failed }

class RegistrationState {
  const RegistrationState({
    this.step = RegistrationStep.email,
    this.status = RegistrationStatus.idle,
    this.email,
    this.codeExpiresInSeconds,
    this.resendSecondsRemaining = 0,
    this.codeDeliveryUncertain = false,
    this.failure,
  });

  final RegistrationStep step;
  final RegistrationStatus status;
  final String? email;
  final int? codeExpiresInSeconds;
  final int resendSecondsRemaining;
  final bool codeDeliveryUncertain;
  final ApiFailure? failure;

  bool get canResumeVerification =>
      step == RegistrationStep.email &&
      status == RegistrationStatus.idle &&
      (resendSecondsRemaining > 0 || (codeExpiresInSeconds ?? 0) > 0);

  bool get isBusy =>
      status == RegistrationStatus.requestingCode ||
      status == RegistrationStatus.completing;

  RegistrationState copyWith({
    RegistrationStep? step,
    RegistrationStatus? status,
    String? email,
    int? codeExpiresInSeconds,
    int? resendSecondsRemaining,
    bool? codeDeliveryUncertain,
    ApiFailure? failure,
    bool clearFailure = false,
  }) {
    return RegistrationState(
      step: step ?? this.step,
      status: status ?? this.status,
      email: email ?? this.email,
      codeExpiresInSeconds: codeExpiresInSeconds ?? this.codeExpiresInSeconds,
      resendSecondsRemaining:
          resendSecondsRemaining ?? this.resendSecondsRemaining,
      codeDeliveryUncertain:
          codeDeliveryUncertain ?? this.codeDeliveryUncertain,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }
}

class RegistrationController extends StateNotifier<RegistrationState> {
  RegistrationController(this._repository, this._sessionController)
    : super(const RegistrationState());

  static const resendCooldown = Duration(seconds: 60);

  final AuthRepository _repository;
  final SessionController _sessionController;
  // 只保存当前注册流程中仍有效或冷却中的投递。换回旧地址可继续验证，不重新发信。
  final _deliveries =
      <String, ({ResendCooldown timer, RegistrationState delivery})>{};
  bool _serverWait = false;
  late final _retryCooldown = ResendCooldown(
    isActive: () => mounted,
    onTick: (remaining) {
      _serverWait = remaining > 0;
      state = state.copyWith(resendSecondsRemaining: remaining);
    },
  );

  void emailChanged(String email) {
    if (state.step != RegistrationStep.email || state.isBusy) return;
    if (_serverWait) {
      return;
    }
    final pending = _deliveries[email.trim().toLowerCase()]?.delivery;
    if (pending == null && !state.canResumeVerification) return;
    state =
        pending?.copyWith(step: RegistrationStep.email) ??
        const RegistrationState();
  }

  void resumeVerification() {
    if (!state.canResumeVerification) return;
    state = state.copyWith(step: RegistrationStep.verify);
  }

  Future<bool> requestCode(String email) {
    if (state.step != RegistrationStep.email) return Future.value(false);
    emailChanged(email);
    return _sendCode(email.trim());
  }

  Future<bool> resendCode() {
    final email = state.email;
    if (email == null || state.step != RegistrationStep.verify) {
      return Future.value(false);
    }
    return _sendCode(email);
  }

  Future<bool> _sendCode(String email) async {
    if (state.isBusy || state.resendSecondsRemaining > 0) return false;
    state = state.copyWith(
      status: RegistrationStatus.requestingCode,
      email: email,
      clearFailure: true,
    );
    try {
      final info = await _repository.requestRegistrationCode(email: email);
      if (!mounted) return false;
      state = state.copyWith(
        step: RegistrationStep.verify,
        status: RegistrationStatus.idle,
        email: email,
        codeExpiresInSeconds: info.expiresIn.inSeconds,
        resendSecondsRemaining: resendCooldown.inSeconds,
        codeDeliveryUncertain: false,
        clearFailure: true,
      );
      _rememberDelivery(email);
      return true;
    } on ApiFailure catch (failure) {
      if (!mounted) return false;
      if (failure.hasUnknownWriteOutcome) {
        state = RegistrationState(
          step: RegistrationStep.verify,
          status: RegistrationStatus.idle,
          email: email,
          resendSecondsRemaining: max(
            resendCooldown.inSeconds,
            failure.retryAfter?.inSeconds ?? 0,
          ),
          codeDeliveryUncertain: true,
          failure: failure,
        );
        _rememberDelivery(email);
        return true;
      }
      final retrySeconds = failure.retryAfter?.inSeconds ?? 0;
      state = state.copyWith(
        status: RegistrationStatus.failed,
        failure: failure,
        resendSecondsRemaining: retrySeconds,
        codeDeliveryUncertain: false,
      );
      _serverWait = retrySeconds > 0;
      if (_serverWait) _retryCooldown.start(retrySeconds);
      return false;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        status: RegistrationStatus.failed,
        codeDeliveryUncertain: false,
        failure: ApiFailure(userMessage: '验证码请求失败，请稍后重试。', cause: error),
      );
      return false;
    }
  }

  Future<bool> complete({
    required String code,
    required String username,
    required String password,
  }) async {
    final email = state.email;
    if (email == null ||
        state.step != RegistrationStep.verify ||
        state.codeExpiresInSeconds == 0 ||
        state.isBusy) {
      return false;
    }
    state = state.copyWith(
      status: RegistrationStatus.completing,
      codeDeliveryUncertain: false,
      clearFailure: true,
    );
    final scope = _sessionController.scope;
    try {
      final tokens = await _repository.completeRegistration(
        email: email,
        code: code.trim(),
        username: username.trim(),
        password: password,
      );
      if (!mounted) return false;
      _sessionController.ensureScopeCurrent(scope);
      await _sessionController.authenticate(tokens);
      if (!mounted) return true;
      state = state.copyWith(
        status: RegistrationStatus.idle,
        clearFailure: true,
      );
      return true;
    } on ApiFailure catch (failure) {
      if (!mounted) return false;
      state = state.copyWith(
        status: RegistrationStatus.failed,
        failure: failure,
      );
      return false;
    } on Object catch (error) {
      if (!mounted) return false;
      state = state.copyWith(
        status: RegistrationStatus.failed,
        failure: ApiFailure(userMessage: '注册失败，请稍后重试。', cause: error),
      );
      return false;
    }
  }

  void editEmail() {
    if (state.isBusy) return;
    final delivery = _deliveries[state.email?.toLowerCase()]?.delivery;
    // 服务器明确要求等待时，返回邮箱编辑也不解除限制。
    if (_serverWait) {
      state = state.copyWith(
        step: RegistrationStep.email,
        status: RegistrationStatus.failed,
      );
      return;
    }
    state =
        delivery?.copyWith(step: RegistrationStep.email) ??
        const RegistrationState();
  }

  void _rememberDelivery(String email) {
    final key = email.toLowerCase();
    _deliveries.remove(key)?.timer.cancel();
    final original = state;
    final expiry = original.codeExpiresInSeconds;
    final cooldown = original.resendSecondsRemaining;
    final duration = max(expiry ?? 0, cooldown);
    final timer = ResendCooldown(
      isActive: () => mounted,
      onTick: (remaining) {
        final elapsed = duration - remaining;
        final resend = max(0, cooldown - elapsed);
        final valid = expiry == null ? null : max(0, expiry - elapsed);
        if (remaining == 0) {
          _deliveries.remove(key);
        } else {
          _deliveries[key] = (
            timer: _deliveries[key]!.timer,
            delivery: original.copyWith(
              codeExpiresInSeconds: valid,
              resendSecondsRemaining: resend,
            ),
          );
        }
        if (state.email?.toLowerCase() != key) return;
        // 不能用旧投递的计时覆盖新请求、错误或服务端要求的等待。
        if (state.step == RegistrationStep.email &&
            remaining == 0 &&
            state.canResumeVerification) {
          state = const RegistrationState();
          return;
        }
        state = state.copyWith(
          codeExpiresInSeconds: valid,
          resendSecondsRemaining: _serverWait ? null : resend,
        );
      },
    );
    _deliveries[key] = (timer: timer, delivery: original);
    timer.start(duration);
  }

  @override
  void dispose() {
    for (final pending in _deliveries.values) {
      pending.timer.cancel();
    }
    _deliveries.clear();
    _retryCooldown.cancel();
    super.dispose();
  }
}

final registrationControllerProvider =
    StateNotifierProvider.autoDispose<
      RegistrationController,
      RegistrationState
    >((ref) {
      return RegistrationController(
        ref.watch(authRepositoryProvider),
        ref.read(sessionControllerProvider.notifier),
      );
    }, dependencies: [authRepositoryProvider]);
