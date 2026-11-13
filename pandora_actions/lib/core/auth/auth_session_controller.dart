import 'dart:async';

import 'package:flutter/foundation.dart';

import '../errors/app_failure.dart';
import '../runtime/client_endpoint.dart';
import 'auth_repository.dart';
import 'auth_session.dart';
import 'session_store.dart';
import 'session_user.dart';

/// 会话状态机。
enum AuthStatus {
  /// 尚未开始恢复（启动瞬间）。
  unknown,

  /// 正在读取本机会话。
  restoring,

  /// 未登录。
  signedOut,

  /// 正在登录（禁止重复提交）。
  signingIn,

  /// 正在退出（服务端撤销中）。
  signingOut,

  /// 已登录（本机恢复或刚登录成功）。
  signedIn,
}

/// 会话状态快照。
@immutable
class AuthSessionState {
  const AuthSessionState({
    required this.status,
    this.session,
    this.failure,
    this.persistenceWarning,
  });

  static const AuthSessionState initial = AuthSessionState(
    status: AuthStatus.unknown,
  );

  final AuthStatus status;
  final AuthSession? session;

  /// 最近一次需要展示的失败。网络/契约类失败不会清除会话。
  final AppFailure? failure;

  /// 服务端动作成功但本机保存/清除失败时的警告（非致命，必须展示）。
  final AppFailure? persistenceWarning;

  bool get isSignedIn => session != null;

  bool get isBusy =>
      status == AuthStatus.restoring ||
      status == AuthStatus.signingIn ||
      status == AuthStatus.signingOut;

  bool get isRestoring => status == AuthStatus.restoring;

  SessionUser? get user => session?.user;

  /// 无会话时按 [AdminAdmission.unavailable]（失败关闭）处理。
  AdminAdmission get adminAdmission =>
      session?.adminAdmission ?? AdminAdmission.unavailable;

  bool get canEnterAdminWorkspace => session?.canEnterAdminWorkspace ?? false;

  AuthSessionState copyWith({
    AuthStatus? status,
    AuthSession? session,
    AppFailure? failure,
    AppFailure? persistenceWarning,
    bool clearSession = false,
    bool clearFailure = false,
    bool clearPersistenceWarning = false,
  }) {
    return AuthSessionState(
      status: status ?? this.status,
      session: clearSession ? null : (session ?? this.session),
      failure: clearFailure ? null : (failure ?? this.failure),
      persistenceWarning: clearPersistenceWarning
          ? null
          : (persistenceWarning ?? this.persistenceWarning),
    );
  }
}

/// 登录结果。失败绝不伪装成成功。
sealed class AuthLoginOutcome {
  const AuthLoginOutcome();
}

final class AuthLoginSucceeded extends AuthLoginOutcome {
  const AuthLoginSucceeded({
    required this.session,
    required this.persisted,
    this.persistenceWarning,
  });

  final AuthSession session;

  /// 是否已写入本机安全存储；false 表示本次登录有效但重启后需重新登录。
  final bool persisted;

  final AppFailure? persistenceWarning;
}

final class AuthLoginFailed extends AuthLoginOutcome {
  const AuthLoginFailed(this.failure);

  final AppFailure failure;
}

/// 会话校验结果。
sealed class AuthValidationOutcome {
  const AuthValidationOutcome();
}

final class AuthValidationValid extends AuthValidationOutcome {
  const AuthValidationValid(this.session);

  final AuthSession session;
}

/// 服务端明确判定当前会话不可用；本机会话已清除。
final class AuthValidationRejected extends AuthValidationOutcome {
  const AuthValidationRejected(this.failure);

  final AppFailure failure;
}

/// 无法确认（网络/契约问题）：**未**清除会话，不得当作已登出。
final class AuthValidationInconclusive extends AuthValidationOutcome {
  const AuthValidationInconclusive(this.failure);

  final AppFailure failure;
}

/// 单个入口的会话控制器。
///
/// 职责：
/// - 启动时恢复本机会话（只读存储，**不发业务请求**）；
/// - 登录并持久化（可注入 [AuthRepository]；默认实现明确报告不可用）；
/// - 退出时先让服务端撤销凭据，撤销失败会如实反馈并保留会话供重试；
/// - 管理端独立准入与降级：只清管理端会话，绝不影响员工端。
class AuthSessionController extends ChangeNotifier {
  AuthSessionController({
    required this.endpoint,
    required this.repository,
    required this.store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    if (repository.endpoint != endpoint) {
      throw ArgumentError(
        'AuthRepository.endpoint(${repository.endpoint.name}) 与控制器入口'
        '(${endpoint.name}) 不一致：禁止把一端的仓库接入另一端的会话。',
      );
    }
  }

  final ClientEndpoint endpoint;
  final AuthRepository repository;
  final SessionStore store;

  final DateTime Function() _clock;

  AuthSessionState _state = AuthSessionState.initial;
  bool _disposed = false;

  /// 认证状态代次：登录、退出、清除会话等会改变「当前是谁」的操作递增。
  ///
  /// 异步结果回来时若代次已变，说明操作已被更新的一次取代，旧结果不得再
  /// 改状态或写存储。校验请求只捕获代次，不递增；新登录会使之自然失效。
  int _authEpoch = 0;

  /// 本机安全存储的写入/清除串行队列。
  ///
  /// 关键约束：旧的 clear 绝不能在新登录的 write 之后才完成。Dart 单线程
  /// 但 Future 可交错，这里让 clear/write 按调用顺序排队，后发登录的 write
  /// 必然排在旧 clear 之后，最终本机保存的是新会话。
  Future<void> _storageTail = Future<void>.value();

  AuthSessionState get state => _state;

  bool get isSignedIn => _state.isSignedIn;

  SessionUser? get user => _state.user;

  AdminAdmission get adminAdmission => _state.adminAdmission;

  AuthSession? get session => _state.session;

  /// 当前会话是否可进入管理端工作区（仅管理端且后端准入为 granted）。
  bool get canEnterAdminWorkspace => _state.canEnterAdminWorkspace;

  /// 启动时恢复本机会话。
  ///
  /// 通常只读取本机存储，不预取任何登录后页面的业务数据。只有本机访问
  /// 凭据已到期且仍持有员工端长期刷新凭据时，才向服务端换取新的访问凭据；
  /// 这是会话延续，不是业务数据读取。其它需要确认的场景由调用方按需调用
  /// [validateSession]。
  Future<void> restore() async {
    final int epoch = _authEpoch;
    _set(_state.copyWith(status: AuthStatus.restoring, clearFailure: true));
    AuthSession? restored;
    try {
      restored = await store.read(endpoint);
    } on AppFailure catch (failure) {
      if (_restoreSuperseded(epoch)) {
        return;
      }
      _set(
        AuthSessionState(
          status: AuthStatus.signedOut,
          failure: failure,
          persistenceWarning: failure,
        ),
      );
      return;
    }
    if (_restoreSuperseded(epoch)) {
      // 恢复期间已经发生了登录/登出：以更新的状态为准，不用旧记录覆盖。
      return;
    }
    if (restored == null) {
      _set(const AuthSessionState(status: AuthStatus.signedOut));
      return;
    }
    if (restored.isExpiredAt(_clock())) {
      final String? refreshToken = restored.refreshToken;
      if (!endpoint.isAdmin &&
          refreshToken != null &&
          refreshToken.isNotEmpty) {
        // 访问凭据到期不等于用户主动退出：用长期刷新凭据换取新的访问
        // 凭据。只有刷新凭据本身被撤销时才清除本机会话。
        try {
          final AuthSession refreshedRaw = await repository.refreshSession(
            restored,
          );
          // 刷新响应若未回传新的长期凭据，沿用本机已验证的那一枚，避免
          // 一次成功刷新反而丢掉后续保持登录所需的凭据。
          final AuthSession refreshed = refreshedRaw.refreshToken == null
              ? refreshedRaw.copyWith(refreshToken: refreshToken)
              : refreshedRaw;
          if (_restoreSuperseded(epoch)) {
            return;
          }
          if (refreshed.endpoint != endpoint) {
            final warning = await _clearStored();
            _set(
              AuthSessionState(
                status: AuthStatus.signedOut,
                failure: AppFailure.unauthorized(
                  message: '请重新登录。',
                  developerDetail: '刷新后的会话入口与当前入口不一致。',
                ),
                persistenceWarning: warning,
              ),
            );
            return;
          }
          AppFailure? warning;
          try {
            await _serializedStorage(() => store.write(endpoint, refreshed));
          } on Object catch (error, stackTrace) {
            warning = _asStorageFailure(error, stackTrace);
          }
          if (_restoreSuperseded(epoch)) {
            return;
          }
          _set(
            AuthSessionState(
              status: AuthStatus.signedIn,
              session: refreshed,
              persistenceWarning: warning,
            ),
          );
          return;
        } on AppFailure catch (failure) {
          if (_restoreSuperseded(epoch)) {
            return;
          }
          if (failure.requiresReauthentication) {
            final warning = await _clearStored();
            _set(
              AuthSessionState(
                status: AuthStatus.signedOut,
                failure: failure,
                persistenceWarning: warning,
              ),
            );
            return;
          }
          // 网络或契约问题无法确认刷新结果：不得把用户登出。保留已持久化
          // 的会话，下一次请求/启动仍会用刷新凭据重试。
          _set(
            AuthSessionState(
              status: AuthStatus.signedIn,
              session: restored,
              failure: failure,
            ),
          );
          return;
        } on Object catch (error, stackTrace) {
          if (_restoreSuperseded(epoch)) {
            return;
          }
          _set(
            AuthSessionState(
              status: AuthStatus.signedIn,
              session: restored,
              failure: AppFailure.from(error, stackTrace),
            ),
          );
          return;
        }
      }
      final warning = await _clearStored();
      _set(
        AuthSessionState(
          status: AuthStatus.signedOut,
          failure: AppFailure.unauthorized(message: '登录状态已过期，请重新登录。'),
          persistenceWarning: warning,
        ),
      );
      return;
    }
    if (endpoint.isAdmin && !restored.canEnterAdminWorkspace) {
      // 管理端残留的非准入会话不得进入工作区（例如职位被降级后的旧记录）。
      final warning = await _clearStored();
      _set(
        AuthSessionState(
          status: AuthStatus.signedOut,
          failure: AppFailure.admissionDenied(),
          persistenceWarning: warning,
        ),
      );
      return;
    }
    _set(AuthSessionState(status: AuthStatus.signedIn, session: restored));
  }

  /// 登录。
  ///
  /// 管理端入口在校验后端准入结论后才算成功；非 [AdminAdmission.granted]
  /// 一律失败且不写入本机存储。登录成功但本机保存失败时返回成功并附带
  /// [AuthLoginSucceeded.persistenceWarning]，由界面如实提示。
  Future<AuthLoginOutcome> login({
    required String username,
    required String password,
  }) async {
    if (_state.isBusy) {
      final message = _state.status == AuthStatus.restoring
          ? '正在恢复登录状态，请稍候再试。'
          : '登录请求正在处理中，请稍候。';
      return AuthLoginFailed(AppFailure.busy(message: message));
    }
    final int epoch = ++_authEpoch;
    _set(const AuthSessionState(status: AuthStatus.signingIn));
    final AuthSession session;
    try {
      session = await repository.login(
        username: username.trim(),
        password: password,
      );
    } on AppFailure catch (failure) {
      if (epoch != _authEpoch) {
        return AuthLoginFailed(_supersededLogin());
      }
      _set(AuthSessionState(status: AuthStatus.signedOut, failure: failure));
      return AuthLoginFailed(failure);
    } on Object catch (error, stackTrace) {
      if (epoch != _authEpoch) {
        return AuthLoginFailed(_supersededLogin());
      }
      final failure = AppFailure.from(error, stackTrace);
      _set(AuthSessionState(status: AuthStatus.signedOut, failure: failure));
      return AuthLoginFailed(failure);
    }

    if (epoch != _authEpoch) {
      return AuthLoginFailed(_supersededLogin());
    }

    if (session.endpoint != endpoint) {
      final failure = AppFailure.malformedResponse(
        message: '登录未成功，请重试。',
        developerDetail:
            '登录结果入口为 ${session.endpoint.name}，'
            '与当前入口 ${endpoint.name} 不匹配，已拒绝该会话。',
      );
      _set(AuthSessionState(status: AuthStatus.signedOut, failure: failure));
      return AuthLoginFailed(failure);
    }

    if (endpoint.isAdmin) {
      final rejection = _adminAdmissionRejection(session);
      if (rejection != null) {
        // 拒绝结果绝不持久化，也绝不进入工作区。
        await _clearStored();
        if (epoch != _authEpoch) {
          return AuthLoginFailed(_supersededLogin());
        }
        _set(
          AuthSessionState(status: AuthStatus.signedOut, failure: rejection),
        );
        return AuthLoginFailed(rejection);
      }
    }

    AppFailure? warning;
    var persisted = false;
    try {
      await _serializedStorage(() => store.write(endpoint, session));
      persisted = true;
    } on Object catch (error, stackTrace) {
      warning = _asStorageFailure(error, stackTrace);
    }
    if (epoch != _authEpoch) {
      // 写存储期间状态已被更新（例如退出）；登录写入本身可能已落盘，
      // 由后续 clear/新登录按串行顺序收拾，不再把旧登录标成已登录。
      return AuthLoginFailed(_supersededLogin());
    }
    _set(
      AuthSessionState(
        status: AuthStatus.signedIn,
        session: session,
        persistenceWarning: warning,
      ),
    );
    return AuthLoginSucceeded(
      session: session,
      persisted: persisted,
      persistenceWarning: warning,
    );
  }

  /// 退出登录。
  ///
  /// 返回 false 表示服务端撤销失败或无法确认：会话保留、[state] 的
  /// failure 已设置，界面应提示失败并允许重试，不得宣称退出完成。
  ///
  /// 服务端以 401 明确判定该凭据已经无效时，撤销目标已经达成：此时仍继续
  /// 清除本机会话并返回 true，避免一个已失效凭据把本机永久卡在登录态。
  Future<bool> logout() async {
    final current = _state.session;
    final int epoch = ++_authEpoch;
    if (current == null) {
      _set(const AuthSessionState(status: AuthStatus.signedOut));
      return true;
    }
    _set(AuthSessionState(status: AuthStatus.signingOut, session: current));
    try {
      await repository.logout(current);
    } on AppFailure catch (failure) {
      if (!failure.requiresReauthentication) {
        if (epoch != _authEpoch) {
          return false;
        }
        _set(
          AuthSessionState(
            status: AuthStatus.signedIn,
            session: current,
            failure: failure,
          ),
        );
        return false;
      }
      // 401 表示服务端已确认该凭据不可用：不把它当作“撤销失败”，继续执行
      // 本机清理。请求层可能已经收到同一个 401 并清除了本机会话；那同样
      // 是退出完成，不得因为代次变化把它报成失败。
      if (epoch != _authEpoch) {
        return _state.status == AuthStatus.signedOut && _state.session == null;
      }
    } on Object catch (error, stackTrace) {
      if (epoch != _authEpoch) {
        return false;
      }
      final failure = AppFailure.from(error, stackTrace);
      _set(
        AuthSessionState(
          status: AuthStatus.signedIn,
          session: current,
          failure: failure,
        ),
      );
      return false;
    }
    final warning = await _clearStored();
    if (epoch != _authEpoch &&
        !(_state.status == AuthStatus.signedOut && _state.session == null)) {
      return false;
    }
    _set(
      AuthSessionState(
        status: AuthStatus.signedOut,
        persistenceWarning: warning,
      ),
    );
    return true;
  }

  /// 向服务端确认当前会话（进入受保护页面时按需调用）。
  Future<AuthValidationOutcome> validateSession() async {
    final current = _state.session;
    if (current == null) {
      return AuthValidationRejected(AppFailure.unauthorized(message: '当前未登录。'));
    }
    final int epoch = _authEpoch;
    final String token = current.token;
    final AuthSession updated;
    try {
      updated = await repository.refreshSession(current);
    } on AppFailure catch (failure) {
      if (!_isCurrentSession(epoch, token)) {
        return _staleValidation();
      }
      await handleFailure(failure, allowRefresh: false);
      if (_hasNewerAuthActivity(token)) {
        // 清除期间已有新登录完成或正在登录：旧请求的失败不得再表达为
        // 当前会话被拒。
        return _staleValidation();
      }
      return failure.requiresReauthentication || failure.blocksAdminWorkspace
          ? AuthValidationRejected(failure)
          : AuthValidationInconclusive(failure);
    } on Object catch (error, stackTrace) {
      if (!_isCurrentSession(epoch, token)) {
        return _staleValidation();
      }
      final failure = AppFailure.from(error, stackTrace);
      await handleFailure(failure, allowRefresh: false);
      if (_hasNewerAuthActivity(token)) {
        return _staleValidation();
      }
      return AuthValidationInconclusive(failure);
    }

    if (!_isCurrentSession(epoch, token)) {
      // 校验请求在途时已完成新登录/退出：旧响应不得覆盖新会话。
      return _staleValidation();
    }

    if (updated.endpoint != endpoint) {
      final failure = AppFailure.unauthorized(
        message: '请重新登录。',
        developerDetail:
            '会话校验结果入口为 ${updated.endpoint.name}，'
            '与当前入口 ${endpoint.name} 不匹配。',
      );
      await handleFailure(failure, allowRefresh: false);
      if (_hasNewerAuthActivity(token)) {
        return _staleValidation();
      }
      return AuthValidationRejected(failure);
    }
    if (endpoint.isAdmin && !updated.canEnterAdminWorkspace) {
      final failure = AppFailure.admissionDenied(
        message: updated.adminAdmission == AdminAdmission.unavailable
            ? AppFailure.adminAdmissionUnavailable().userMessage
            : null,
      );
      await handleFailure(failure, allowRefresh: false);
      if (_hasNewerAuthActivity(token)) {
        return _staleValidation();
      }
      return AuthValidationRejected(failure);
    }

    final AuthSession validated = updated.refreshToken == null
        ? updated.copyWith(refreshToken: current.refreshToken)
        : updated;
    AppFailure? warning;
    try {
      await _serializedStorage(() => store.write(endpoint, validated));
    } on Object catch (error, stackTrace) {
      warning = _asStorageFailure(error, stackTrace);
    }
    if (!_isCurrentSession(epoch, token)) {
      return _staleValidation();
    }
    _set(
      AuthSessionState(
        status: AuthStatus.signedIn,
        session: validated,
        persistenceWarning: warning,
      ),
    );
    return AuthValidationValid(validated);
  }

  /// 请求层失败回调。
  ///
  /// - 员工端访问凭据 401 且仍有长期刷新凭据：先换取新访问凭据，成功则
  ///   保持登录；**不把访问凭据到期当成主动退出**；
  /// - 刷新凭据本身失效、或管理端凭据失效：清除本机会话；
  /// - 准入被拒/未给出结论且当前是管理端 → 清除管理端会话（降级），
  ///   **不触碰员工端**；
  /// - 其它失败（网络、超时、契约未就绪）只记录，不登出。
  ///
  /// [allowRefresh] 为 false 时只处理失败，不再发起刷新请求。校验入口已经
  /// 由适配器完成刷新，避免同一 401 触发两次刷新。
  Future<void> handleFailure(
    AppFailure failure, {
    bool allowRefresh = true,
  }) async {
    if (!_state.isSignedIn) {
      _set(_state.copyWith(failure: failure));
      return;
    }
    AppFailure effectiveFailure = failure;
    final AuthSession expected = _state.session!;
    final String? refreshToken = expected.refreshToken;
    final bool canRefresh =
        allowRefresh &&
        failure.requiresReauthentication &&
        !endpoint.isAdmin &&
        refreshToken != null &&
        refreshToken.isNotEmpty;
    if (canRefresh) {
      final int epoch = _authEpoch;
      final String token = expected.token;
      try {
        final AuthSession renewedRaw = await repository.refreshSession(
          expected,
        );
        if (!_isCurrentSession(epoch, token)) {
          return;
        }
        final AuthSession renewed = renewedRaw.refreshToken == null
            ? renewedRaw.copyWith(refreshToken: refreshToken)
            : renewedRaw;
        AppFailure? warning;
        try {
          await _serializedStorage(() => store.write(endpoint, renewed));
        } on Object catch (error, stackTrace) {
          warning = _asStorageFailure(error, stackTrace);
        }
        if (!_isCurrentSession(epoch, token)) {
          return;
        }
        _set(
          AuthSessionState(
            status: AuthStatus.signedIn,
            session: renewed,
            persistenceWarning: warning,
          ),
        );
        return;
      } on AppFailure catch (refreshFailure) {
        if (!_isCurrentSession(epoch, token)) {
          return;
        }
        if (!refreshFailure.requiresReauthentication) {
          // 网络等问题无法确认刷新结果：保留登录态，下一次请求重试。
          _set(_state.copyWith(failure: refreshFailure));
          return;
        }
        // 刷新凭据已被撤销：按服务端结论登出。
        effectiveFailure = refreshFailure;
      } on Object catch (error, stackTrace) {
        if (!_isCurrentSession(epoch, token)) {
          return;
        }
        _set(_state.copyWith(failure: AppFailure.from(error, stackTrace)));
        return;
      }
    }
    final shouldClear =
        effectiveFailure.requiresReauthentication ||
        (endpoint.isAdmin && effectiveFailure.blocksAdminWorkspace);
    if (!shouldClear) {
      _set(_state.copyWith(failure: effectiveFailure));
      return;
    }
    final int epoch = ++_authEpoch;
    final warning = await _clearStored();
    if (epoch != _authEpoch || _state.session?.token != expected.token) {
      // 清除期间新登录已完成（或状态已被新操作接管）：旧会话的失败
      // 不得清掉新会话；串行存储队列保证新 write 排在旧 clear 之后。
      return;
    }
    _set(
      AuthSessionState(
        status: AuthStatus.signedOut,
        failure: effectiveFailure,
        persistenceWarning: warning,
      ),
    );
  }

  void clearFailure() {
    _set(_state.copyWith(clearFailure: true));
  }

  void clearPersistenceWarning() {
    _set(_state.copyWith(clearPersistenceWarning: true));
  }

  AppFailure? _adminAdmissionRejection(AuthSession session) {
    switch (session.adminAdmission) {
      case AdminAdmission.granted:
        return null;
      case AdminAdmission.denied:
        return AppFailure.admissionDenied();
      case AdminAdmission.unavailable:
      case AdminAdmission.notApplicable:
        return AppFailure.adminAdmissionUnavailable();
    }
  }

  Future<AppFailure?> _clearStored() async {
    try {
      await _serializedStorage(() => store.clear(endpoint));
      return null;
    } on Object catch (error, stackTrace) {
      return _asStorageFailure(error, stackTrace);
    }
  }

  /// 串行执行一次本机存储写入/清除，并保留调用顺序。
  ///
  /// 仅用于 write/clear；read 不排队，避免启动读取被挂起的写拖住。
  Future<T> _serializedStorage<T>(Future<T> Function() action) {
    final Future<void> previous = _storageTail;
    final Completer<void> gate = Completer<void>();
    _storageTail = gate.future;
    return () async {
      try {
        await previous;
      } on Object {
        // 前一个写/清除的失败由它自己的调用点上报；队列继续前进。
      }
      try {
        return await action();
      } finally {
        gate.complete();
      }
    }();
  }

  /// 恢复期间是否已被登录/退出/新的恢复操作取代。
  ///
  /// 恢复不递增代次；登录、退出与失效清除会递增。写入本机前必须再检查，
  /// 否则恢复期间发出的旧刷新结果可能在退出清理之后又写回存储。
  bool _restoreSuperseded(int epoch) =>
      epoch != _authEpoch || _state.status != AuthStatus.restoring;

  /// 异步结果回来时，原会话是否仍是当前状态。
  bool _isCurrentSession(int epoch, String token) =>
      epoch == _authEpoch && _state.session?.token == token;

  /// 是否出现了取代原会话的新认证活动（登录中/恢复中/退出的新代次）。
  bool _hasNewerAuthActivity(String token) =>
      _state.status == AuthStatus.restoring ||
      _state.status == AuthStatus.signingIn ||
      _state.status == AuthStatus.signingOut ||
      (_state.isSignedIn && _state.session?.token != token);

  AuthValidationInconclusive _staleValidation() => AuthValidationInconclusive(
    AppFailure.cancelled(message: '会话状态已更新，已忽略旧的校验结果。'),
  );

  AppFailure _supersededLogin() =>
      AppFailure.cancelled(message: '登录已被更新的操作取代，请重试。');

  AppFailure _asStorageFailure(Object error, StackTrace stackTrace) {
    final failure = AppFailure.from(error, stackTrace);
    if (failure.isStorageFailure) {
      return failure;
    }
    return AppFailure.storage(
      message: '本机登录状态保存失败，重启后需要重新登录。',
      cause: error,
      stackTrace: stackTrace,
    );
  }

  void _set(AuthSessionState next) {
    if (_disposed) {
      return;
    }
    _state = next;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
