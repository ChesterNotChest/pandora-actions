import 'package:flutter/foundation.dart';
import 'package:pandora_actions/shared/avatar/avatar_rules.dart';

import 'profile_models.dart';
import 'profile_repository.dart';

/// 单个数据区域的读取阶段。
enum ProfileRegionPhase {
  /// 尚未读取（首次呈现、或页面不可见时被收回加载态）。不呈现常驻加载动画。
  idle,

  /// 首次读取中（还没有数据）。
  loading,

  /// 已有数据时的重新读取（不遮旧内容，由页面给轻量提示）。
  refreshing,

  /// 读取成功（含真实零值）。
  ready,

  /// 读取失败（网络/服务端/未接入契约）。失败与真实零值必须可区分。
  failed,

  /// 没有访问权限。
  denied,

  /// 当前登录状态已失效，需要重新登录。
  unauthenticated,
}

/// 资料保存 / 改密的提交阶段。
enum ProfileSubmitPhase { idle, submitting, succeeded, failed }

/// 本人头像上传阶段：无审核态，只有空闲/上传中/失败。
enum ProfileAvatarPhase { idle, uploading, failed }

/// 退出登录阶段。
enum ProfileLogoutPhase { idle, revoking, clearing, failed, signedOut }

/// 「我的」页的状态与业务动作。
///
/// 只依赖注入的 [ProfileRepository] / [ProfileSessionPort] / [ProfileClock]，
/// 不触碰 `BuildContext`、不做路由跳转 —— 因此每个分支（失败、权限、过期响应、
/// 跨月、草稿保留、撤销失败）都能在单元测试里直接驱动。
class FieldProfileController extends ChangeNotifier {
  FieldProfileController({
    ProfileRepository? repository,
    ProfileSessionPort? session,
    ProfileSessionPort? Function()? sessionResolver,
    ProfileClock? clock,
  }) : _repository = repository ?? const UnavailableProfileRepository(),
       _injectedSession = session,
       _resolveSession = sessionResolver,
       _clock = clock ?? _defaultClock,
       _month = (clock ?? _defaultClock).currentMonth();

  /// 未注入时钟时的默认业务时钟（东八区自然月）。
  static const ProfileClock _defaultClock = ProfileClock();

  final ProfileRepository _repository;

  /// 显式注入的会话端口（可选）。
  final ProfileSessionPort? _injectedSession;

  /// 延迟解析会话端口的回调：页面用它接上运行时会话（`FieldPageDependencies.profileSession`）。
  final ProfileSessionPort? Function()? _resolveSession;

  final ProfileClock _clock;

  /// 当前可用的会话端口：显式注入优先，其次运行时解析，最后才是显式失败实现。
  ///
  /// 退出动作只走这里 —— 页面不再把「未配置」当成常态：在真实外壳里
  /// 运行时会话控制器已经通过独立适配器提供本端口（服务端撤销 + 清本机凭据）。
  ProfileSessionPort get sessionPort =>
      _injectedSession ??
      _resolveSession?.call() ??
      const UnavailableProfileSession();

  ProfileMonth _month;
  bool _visible = false;
  bool _disposed = false;

  /// 读取世代号：刷新、跨月、退出都会递增，使在途的旧响应被丢弃。
  int _epoch = 0;
  bool _profileInFlight = false;
  bool _activityInFlight = false;

  ProfileRegionPhase _profilePhase = ProfileRegionPhase.idle;
  Object? _profileError;
  ProfileUser? _user;

  ProfileRegionPhase _activityPhase = ProfileRegionPhase.idle;
  Object? _activityError;
  ProfileMonthlyStats? _activity;

  ProfileDraft _draft = const ProfileDraft();
  bool _hasDraft = false;
  Map<ProfileField, String> _draftErrors = const <ProfileField, String>{};

  ProfileSubmitPhase _savePhase = ProfileSubmitPhase.idle;
  Object? _saveError;

  ProfileAvatarPhase _avatarPhase = ProfileAvatarPhase.idle;
  Object? _avatarError;
  Uint8List? _avatarPreview;
  int _avatarRevision = 0;

  ProfileSubmitPhase _passwordPhase = ProfileSubmitPhase.idle;
  Object? _passwordError;
  Map<ProfilePasswordField, String> _passwordErrors =
      const <ProfilePasswordField, String>{};
  bool _passwordReauthRequired = false;
  Object? _passwordSessionClearError;

  ProfileLogoutPhase _logoutPhase = ProfileLogoutPhase.idle;
  Object? _logoutError;
  bool _sessionRevoked = false;

  // ---------------------------------------------------------------- 只读状态

  /// 统计窗口（东八区当前自然月）。
  ProfileMonth get month => _month;

  ProfileRegionPhase get profilePhase => _profilePhase;
  Object? get profileError => _profileError;
  ProfileUser? get user => _user;

  ProfileRegionPhase get activityPhase => _activityPhase;
  Object? get activityError => _activityError;
  ProfileMonthlyStats? get activity => _activity;

  ProfileDraft get draft => _draft;

  /// 是否处于编辑中（与「草稿为空」不是一回事）。
  bool get hasDraft => _hasDraft;

  /// 草稿是否与最近一次读取/保存的服务端资料不同。
  ///
  /// 只比较本人可写字段：姓名与身份证号是管理员管辖的身份字段，不参与
  /// 「草稿是否变脏」的判断。
  bool get draftDirty {
    if (!_hasDraft) return false;
    final ProfileUser? current = _user;
    if (current == null) return !_draft.isEmpty;
    final String? currentMbti =
        current.mbti == null || current.mbti!.trim().isEmpty
        ? null
        : current.mbti!.trim().toUpperCase();
    final DateTime? currentBirthday = current.birthday;
    final DateTime? birthday = _draft.birthday;
    final bool birthdayChanged =
        (birthday == null) != (currentBirthday == null) ||
        (birthday != null &&
            currentBirthday != null &&
            (birthday.year != currentBirthday.year ||
                birthday.month != currentBirthday.month ||
                birthday.day != currentBirthday.day));
    return _draft.email.trim() != (current.email ?? '').trim() ||
        birthdayChanged ||
        _draft.phone.trim() != (current.phone ?? '').trim() ||
        _draft.normalizedMbti != currentMbti;
  }

  Map<ProfileField, String> get draftErrors => _draftErrors;

  ProfileSubmitPhase get savePhase => _savePhase;
  Object? get saveError => _saveError;
  bool get isSaving => _savePhase == ProfileSubmitPhase.submitting;

  ProfileAvatarPhase get avatarPhase => _avatarPhase;
  Object? get avatarError => _avatarError;
  bool get isUploadingAvatar => _avatarPhase == ProfileAvatarPhase.uploading;

  /// 上传中的本地预览；失败时必须清掉，旧头像继续显示。
  Uint8List? get avatarPreview => _avatarPreview;

  /// 上传成功或需要强制重读时递增，传给统一头像组件。
  int get avatarRevision => _avatarRevision;

  ProfileSubmitPhase get passwordPhase => _passwordPhase;
  Object? get passwordError => _passwordError;
  Map<ProfilePasswordField, String> get passwordErrors => _passwordErrors;

  /// 改密已成功、但本机会话未能自动清除时为 true：不得提示“可继续使用
  /// 当前会话”，应引导用户用新密码重新登录。
  bool get passwordReauthRequired => _passwordReauthRequired;
  Object? get passwordSessionClearError => _passwordSessionClearError;

  ProfileLogoutPhase get logoutPhase => _logoutPhase;
  Object? get logoutError => _logoutError;

  /// 服务端是否已确认当前会话凭据失效。
  bool get sessionRevoked => _sessionRevoked;

  bool get isSignedOut => _logoutPhase == ProfileLogoutPhase.signedOut;

  bool get isLoggingOut =>
      _logoutPhase == ProfileLogoutPhase.revoking ||
      _logoutPhase == ProfileLogoutPhase.clearing;

  // -------------------------------------------------------------------- 读取

  /// 页面可见性。不可见时不发请求；重新可见时重新读取（可能是新的自然月）。
  void setVisible(bool visible) {
    if (_visible == visible) return;
    _visible = visible;

    if (visible) {
      load();
      return;
    }

    // 离开可见范围：作废在途响应，并把「进行中」按真实原因结束，不留常驻加载态。
    _epoch++;
    bool changed = false;
    if (_profilePhase == ProfileRegionPhase.loading ||
        _profilePhase == ProfileRegionPhase.refreshing) {
      _profilePhase = _user == null
          ? ProfileRegionPhase.idle
          : ProfileRegionPhase.ready;
      changed = true;
    }
    if (_activityPhase == ProfileRegionPhase.loading ||
        _activityPhase == ProfileRegionPhase.refreshing) {
      _activityPhase = _activity == null
          ? ProfileRegionPhase.idle
          : ProfileRegionPhase.ready;
      changed = true;
    }
    if (changed) _notify();
  }

  /// 读取本人资料与当月统计。
  ///
  /// 两个区域各自独立成败、互不替代；同一区域已有在途请求时合并为一次，
  /// `refresh: true` 作废旧轮次（含在途请求）。
  Future<void> load({bool refresh = false}) async {
    // 已退出登录后不再读取：上一用户的会话已失效，重读只会得到失败。
    if (_disposed || !_visible || isSignedOut) return;

    final ProfileMonth current = _clock.currentMonth();
    if (current != _month) {
      // 跨月：窗口自动切到新月份，并作废旧月份的轮次（不呈现过期数值）。
      _month = current;
      refresh = true;
    }
    if (refresh) _epoch++;
    final int token = _epoch;

    await Future.wait<void>(<Future<void>>[
      if (refresh || !_profileInFlight) _loadProfile(token),
      if (refresh || !_activityInFlight) _loadActivity(token),
    ]);
  }

  Future<void> _loadProfile(int token) async {
    _profileInFlight = true;
    _profilePhase = _user == null
        ? ProfileRegionPhase.loading
        : ProfileRegionPhase.refreshing;
    _profileError = null;
    _notify();

    try {
      final ProfileUser loaded = await _repository.readOwnProfile();
      if (_isStale(token)) return;
      _user = loaded;
      if (!_hasDraft) _draft = loaded.toDraft();
      _profilePhase = ProfileRegionPhase.ready;
      _profileError = null;
    } catch (error) {
      if (_isStale(token)) return;
      // 读取失败不保留旧资料：避免把上一轮的值当成本次结果呈现。
      _user = null;
      _profileError = error;
      _profilePhase = _phaseFor(error);
    } finally {
      _profileInFlight = false;
    }

    _notify();
  }

  Future<void> _loadActivity(int token) async {
    _activityInFlight = true;
    final ProfileMonth requested = _month;
    _activityPhase = _activity == null
        ? ProfileRegionPhase.loading
        : ProfileRegionPhase.refreshing;
    _activityError = null;
    _notify();

    try {
      final ProfileMonthlyStats loaded = await _repository.readMonthlyStats(
        requested,
      );
      if (_isStale(token)) return;
      if (loaded.month != _month) {
        // 过期月份的读数：丢弃并不显示任何数值（统计不得呈现过期数值）。
        _activity = null;
        _activityError = const ProfileFailure(
          ProfileFailureKind.unknown,
          message: '本月统计读取失败，请重新读取。',
        );
        _activityPhase = ProfileRegionPhase.failed;
      } else {
        _activity = loaded;
        _activityPhase = ProfileRegionPhase.ready;
        _activityError = null;
      }
    } catch (error) {
      if (_isStale(token)) return;
      _activity = null;
      _activityError = error;
      _activityPhase = _phaseFor(error);
    } finally {
      _activityInFlight = false;
    }

    _notify();
  }

  ProfileRegionPhase _phaseFor(Object error) {
    if (error is ProfileFailure) {
      switch (error.kind) {
        case ProfileFailureKind.unauthenticated:
          return ProfileRegionPhase.unauthenticated;
        case ProfileFailureKind.forbidden:
          return ProfileRegionPhase.denied;
        default:
          return ProfileRegionPhase.failed;
      }
    }
    return ProfileRegionPhase.failed;
  }

  // -------------------------------------------------------------------- 草稿

  /// 进入编辑。
  ///
  /// 已有未保存草稿时**不覆盖**（刷新、切走再回来都保留用户输入）；
  /// 没有草稿时以当前服务端资料为基线。资料尚未读取到时**不**把空表单标记为
  /// 「用户的草稿」—— 等读取完成后按服务端值初始化，避免把空值当成编辑内容。
  void beginEdit() {
    if (!_hasDraft) {
      final ProfileUser? current = _user;
      if (current != null) {
        _draft = current.toDraft();
        _hasDraft = true;
      }
    }
    _draftErrors = const <ProfileField, String>{};
    if (_savePhase == ProfileSubmitPhase.succeeded) {
      _savePhase = ProfileSubmitPhase.idle;
    }
    _notify();
  }

  void updateDraft(ProfileDraft draft) {
    // 光标/选择变化也会通知输入框监听者：草稿没变就不算编辑，
    // 否则刚拿到的失败提示与字段错误会被无意义地清掉。
    if (_hasDraft && draft == _draft) return;
    _draft = draft;
    _hasDraft = true;
    if (_savePhase != ProfileSubmitPhase.submitting) {
      _savePhase = ProfileSubmitPhase.idle;
      _saveError = null;
    }
    // 输入即清掉上一次的字段错误，避免错误文字停在已经改过的字段上。
    _draftErrors = const <ProfileField, String>{};
    _notify();
  }

  /// 放弃未保存编辑，草稿回到服务端资料。
  void discardDraft() {
    _draft = _user?.toDraft() ?? const ProfileDraft();
    _hasDraft = false;
    _draftErrors = const <ProfileField, String>{};
    _savePhase = ProfileSubmitPhase.idle;
    _saveError = null;
    _notify();
  }

  // -------------------------------------------------------------- 保存资料

  /// 保存本人资料。校验失败不发请求；失败保留草稿且不伪装成功。
  Future<bool> saveProfile() async {
    if (_disposed) return false;
    if (_savePhase == ProfileSubmitPhase.submitting) return false;
    if (!_hasDraft) {
      final ProfileUser? current = _user;
      // 资料还没读到：没有可提交的基线，不凭空保存。
      if (current == null) return false;
      _draft = current.toDraft();
      _hasDraft = true;
    }

    // 生日的「不晚于今天」按控制器持有的业务时钟判定，与页面日期上限同源。
    final Map<ProfileField, String> errors = _draft.validate(
      today: _clock.now(),
    );
    if (errors.isNotEmpty) {
      _draftErrors = errors;
      _savePhase = ProfileSubmitPhase.failed;
      _saveError = const ProfileFailure(
        ProfileFailureKind.validation,
        message: '请先修正表单中标出的问题',
      );
      _notify();
      return false;
    }

    _draftErrors = const <ProfileField, String>{};
    _savePhase = ProfileSubmitPhase.submitting;
    _saveError = null;
    _notify();

    try {
      final ProfileUser updated = await _repository.updateOwnProfile(_draft);
      _user = updated;
      _draft = updated.toDraft();
      _hasDraft = false;
      _profilePhase = ProfileRegionPhase.ready;
      _profileError = null;
      _savePhase = ProfileSubmitPhase.succeeded;
      _notify();
      return true;
    } catch (error) {
      _savePhase = ProfileSubmitPhase.failed;
      _saveError = error;
      if (error is ProfileFailure && error.fieldErrors.isNotEmpty) {
        _draftErrors = profileFieldErrors(error.fieldErrors);
      }
      _notify();
      return false;
    }
  }

  // -------------------------------------------------------------- 本人头像

  /// 上传本人头像：先做 2 MiB/PNG/JPEG 预检，再立即上传。
  ///
  /// 没有审核阶段；失败时清掉本地预览、保留上传前头像与资料，并暴露可重试
  /// 的失败状态。成功才递增 [avatarRevision] 让统一头像组件重读。
  Future<bool> uploadAvatar(Uint8List bytes) async {
    if (_disposed || _avatarPhase == ProfileAvatarPhase.uploading) {
      return false;
    }
    final String? invalid = AvatarRules.validate(bytes);
    if (invalid != null) {
      _avatarPhase = ProfileAvatarPhase.failed;
      _avatarError = ProfileFailure(
        ProfileFailureKind.validation,
        message: invalid,
      );
      _avatarPreview = null;
      _notify();
      return false;
    }

    _avatarPreview = Uint8List.fromList(bytes);
    _avatarPhase = ProfileAvatarPhase.uploading;
    _avatarError = null;
    _notify();

    try {
      await _repository.uploadOwnAvatar(bytes);
      if (_disposed) return true;
      _avatarPreview = null;
      _avatarPhase = ProfileAvatarPhase.idle;
      _avatarError = null;
      _avatarRevision++;
      _notify();
      return true;
    } catch (error) {
      if (_disposed) return false;
      // 失败保留旧头像：清掉预览，后续由统一头像组件显示上传前的真实值。
      _avatarPreview = null;
      _avatarPhase = ProfileAvatarPhase.failed;
      _avatarError = error;
      _notify();
      return false;
    }
  }

  /// 选图器失败/用户取消后的错误呈现；取消时不应调用。
  void reportAvatarSelectionError(Object error) {
    if (_disposed) return;
    _avatarPreview = null;
    _avatarPhase = ProfileAvatarPhase.failed;
    _avatarError = error;
    _notify();
  }

  // -------------------------------------------------------------- 本人改密

  /// 清掉上一次改密的结果提示（进入改密子页时调用；不动任何密码内容）。
  void resetPasswordResult() {
    _passwordPhase = ProfileSubmitPhase.idle;
    _passwordError = null;
    _passwordErrors = const <ProfilePasswordField, String>{};
    _passwordReauthRequired = false;
    _passwordSessionClearError = null;
    _notify();
  }

  /// 修改本人密码。
  ///
  /// 草稿只作为本次提交的参数，**不保存在控制器里**；成功与失败都不回显密码内容。
  Future<bool> changeOwnPassword(ProfilePasswordDraft draft) async {
    if (_disposed) return false;
    if (_passwordPhase == ProfileSubmitPhase.submitting) return false;

    final Map<ProfilePasswordField, String> errors = draft.validate();
    if (errors.isNotEmpty) {
      _passwordErrors = errors;
      _passwordPhase = ProfileSubmitPhase.failed;
      _passwordError = const ProfileFailure(
        ProfileFailureKind.validation,
        message: '请先修正表单中标出的问题',
      );
      _notify();
      return false;
    }

    _passwordErrors = const <ProfilePasswordField, String>{};
    _passwordPhase = ProfileSubmitPhase.submitting;
    _passwordError = null;
    _passwordReauthRequired = false;
    _passwordSessionClearError = null;
    _notify();

    // 改密成功后服务端会撤销全部 session；这里预先固定会话端口，避免
    // 请求期间运行时依赖变化后拿到另一实例。
    final ProfileSessionPort session = sessionPort;
    try {
      await _repository.changeOwnPassword(
        ProfilePasswordChange(
          currentPassword: draft.currentPassword,
          newPassword: draft.newPassword,
        ),
      );
      _passwordPhase = ProfileSubmitPhase.succeeded;
      _passwordError = null;
      _notify();
      // 服务端已经明确成功：不再发 logout 假请求，只清本机会话并回登录。
      try {
        await session.clearLocalSessionAfterPasswordChange();
      } catch (error) {
        if (_disposed) return true;
        // 改密成功是已经发生的事实，不能因为本机清理失败改判为改密失败。
        _passwordReauthRequired = true;
        _passwordSessionClearError = error;
        _notify();
      }
      return true;
    } catch (error) {
      _passwordPhase = ProfileSubmitPhase.failed;
      _passwordError = error;
      if (error is ProfileFailure && error.fieldErrors.isNotEmpty) {
        _passwordErrors = passwordFieldErrors(error.fieldErrors);
      }
      _notify();
      return false;
    }
  }

  // -------------------------------------------------------------- 退出登录

  /// 确认退出：先让服务端撤销会话凭据，确认失效后才清理本机并进入退出完成状态。
  ///
  /// 任何一步失败都如实失败（可重试），**不宣称退出完成**，也不清掉当前展示的资料
  /// 来假装已退出。
  Future<bool> confirmLogout() async {
    if (_disposed) return false;
    if (_logoutPhase == ProfileLogoutPhase.signedOut) return true;
    if (isLoggingOut) return false;

    // 本次退出固定使用同一个端口实例（解析结果可能来自运行时会话）。
    final ProfileSessionPort session = sessionPort;

    if (!_sessionRevoked) {
      _logoutPhase = ProfileLogoutPhase.revoking;
      _logoutError = null;
      _notify();
      try {
        // 服务端撤销：未获确认即抛错，此时本机凭据与用户状态保持不变。
        await session.revokeCurrentSession();
        _sessionRevoked = true;
      } catch (error) {
        if (_disposed) return false;
        _logoutPhase = ProfileLogoutPhase.failed;
        _logoutError = error;
        _notify();
        return false;
      }
    }

    _logoutPhase = ProfileLogoutPhase.clearing;
    _logoutError = null;
    _notify();
    try {
      // 撤销已确认：清除本端登录凭据（适配器保证幂等）。
      await session.clearLocalSession();
    } catch (error) {
      if (_disposed) return false;
      _logoutPhase = ProfileLogoutPhase.failed;
      _logoutError = error;
      _notify();
      return false;
    }

    if (_disposed) return false;
    _clearLocalState();
    _logoutPhase = ProfileLogoutPhase.signedOut;
    _notify();
    return true;
  }

  /// 清空本机展示状态：上一用户的资料、统计与草稿不得在退出后继续可见。
  void _clearLocalState() {
    _epoch++; // 在途响应作废，不得把上一用户的数据写回来
    _user = null;
    _activity = null;
    _profilePhase = ProfileRegionPhase.idle;
    _activityPhase = ProfileRegionPhase.idle;
    _profileError = null;
    _activityError = null;
    _draft = const ProfileDraft();
    _hasDraft = false;
    _draftErrors = const <ProfileField, String>{};
    _savePhase = ProfileSubmitPhase.idle;
    _saveError = null;
    _avatarPhase = ProfileAvatarPhase.idle;
    _avatarError = null;
    _avatarPreview = null;
    _avatarRevision = 0;
    _passwordPhase = ProfileSubmitPhase.idle;
    _passwordError = null;
    _passwordErrors = const <ProfilePasswordField, String>{};
    _passwordReauthRequired = false;
    _passwordSessionClearError = null;
  }

  // ------------------------------------------------------------------ 生命周期

  bool _isStale(int token) => _disposed || token != _epoch;

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
