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
      resendSecondsRemaining > 0;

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
  // 只保存当前注册流程中仍在冷却的投递。换回旧地址可继续验证，不重新发信。
  final _deliveries =
      <String, ({ResendCooldown timer, RegistrationState delivery})>{};
  late final _retryCooldown = ResendCooldown(
    isActive: () => mounted,
    onTick: (remaining) =>
        state = state.copyWith(resendSecondsRemaining: remaining),
  );

  void emailChanged(String email) {
    if (state.step != RegistrationStep.email || state.isBusy) return;
    if (state.status == RegistrationStatus.failed &&
        state.resendSecondsRemaining > 0) {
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
          resendSecondsRemaining: resendCooldown.inSeconds,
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
      if (retrySeconds > 0) _retryCooldown.start(retrySeconds);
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
    if (delivery == null && state.resendSecondsRemaining > 0) {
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
    final timer = ResendCooldown(
      isActive: () => mounted,
      onTick: (remaining) {
        final previous = _deliveries[key]!;
        if (remaining == 0) {
          _deliveries.remove(key);
        } else {
          _deliveries[key] = (
            timer: previous.timer,
            delivery: previous.delivery.copyWith(
              resendSecondsRemaining: remaining,
            ),
          );
        }
        if (state.email?.toLowerCase() != key) return;
        state = remaining == 0 && state.step == RegistrationStep.email
            ? const RegistrationState()
            : state.copyWith(resendSecondsRemaining: remaining);
      },
    );
    _deliveries[key] = (timer: timer, delivery: state);
    timer.start(resendCooldown.inSeconds);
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
