import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:pandora_actions/core/theme/app_theme.dart';
import 'package:pandora_actions/core/avatar/avatar_repository.dart';

/// 统一头像：真实图片只经认证端口读取，失败/未设置回退姓名首字。
///
/// 不把 `NetworkImage` 或公开 URL 作为兜底路径；调用方负责提供用户 id 与姓名。
class UserAvatar extends StatefulWidget {
  const UserAvatar({
    super.key,
    required this.userId,
    required this.name,
    this.radius = 28,
    this.repository,
    this.onTap,
    this.isUploading = false,
    this.previewBytes,
    this.refreshToken = 0,
    this.fallbackTextKey,
    this.fallbackBackgroundColor,
  });

  final String userId;
  final String name;
  final double radius;
  final AvatarRepository? repository;

  /// 可点击时的动作（本人头像更换）。
  final VoidCallback? onTap;

  /// 上传进行中：禁用重复点击并显示轻量进度。
  final bool isUploading;

  /// 本地预览（上传中）。失败时调用方必须清掉它，使旧头像继续显示。
  final Uint8List? previewBytes;

  /// 上传成功或需要强制刷新时递增；组件会重读该用户头像。
  final int refreshToken;

  /// 文字回退 Text 的稳定 key（保留既有「我的」测试/语义槽位）。
  final Key? fallbackTextKey;

  /// 无图/读取失败时首字底色的可选覆盖；默认保持主题 `butter`。
  final Color? fallbackBackgroundColor;

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  AvatarRepository? _repository;
  Listenable? _updates;
  Future<Uint8List?>? _future;
  int _generation = 0;
  bool _forceRefresh = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AvatarRepository? resolved =
        widget.repository ?? AvatarRepositoryScope.maybeOf(context);
    if (!identical(resolved, _repository)) {
      _repository = resolved;
      _bindUpdates(resolved);
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId ||
        !identical(widget.repository, oldWidget.repository)) {
      _repository = widget.repository ?? _repository;
      _bindUpdates(_repository);
      _forceRefresh = true;
      _load();
      return;
    }
    if (widget.refreshToken != oldWidget.refreshToken) {
      // 上传成功后端口已把新字节写入本会话缓存；这里读缓存即可立即生效。
      // 若此时再次强制走网络，回读失败会把已成功的上传显示成文字回退。
      _load();
    }
  }

  /// 订阅头像端口的字节变化：本人上传成功后，首页等已挂载的头像不必重建
  /// 也能重读会话缓存拿到新图。
  void _bindUpdates(AvatarRepository? repository) {
    final Listenable? next = repository?.updates;
    if (identical(next, _updates)) return;
    _updates?.removeListener(_onUpdates);
    _updates = next;
    _updates?.addListener(_onUpdates);
  }

  void _onUpdates() {
    if (!mounted) return;
    _load();
  }

  @override
  void dispose() {
    _updates?.removeListener(_onUpdates);
    _updates = null;
    super.dispose();
  }

  void _load() {
    final AvatarRepository? repository = _repository;
    if (repository == null || widget.userId.trim().isEmpty) {
      setState(() {
        _future = null;
        _generation++;
      });
      return;
    }
    final int generation = ++_generation;
    final bool refresh = _forceRefresh;
    _forceRefresh = false;
    final Future<Uint8List?> future = repository.read(
      widget.userId,
      refresh: refresh,
    );
    setState(() {
      _future = future;
    });
    future.catchError((Object error) {
      // FutureBuilder 会展示回退；这里只避免未处理异常进入测试/日志。
      if (mounted && generation == _generation) {
        setState(() {});
      }
      return null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Uint8List? preview = widget.previewBytes;
    final Widget fallback = _fallback(context);
    final Widget child = preview != null
        ? _image(preview, fallback)
        : FutureBuilder<Uint8List?>(
            // userId 变化时强制新的 FutureBuilder 状态：新头像 future 未完成
            // 前不能沿用上一用户的 snapshot。
            key: ValueKey<String>('user-avatar-${widget.userId}'),
            future: _future,
            builder:
                (BuildContext context, AsyncSnapshot<Uint8List?> snapshot) {
                  final Uint8List? bytes = snapshot.data;
                  if (bytes == null || bytes.isEmpty) return fallback;
                  return _image(bytes, fallback);
                },
          );

    return Semantics(
      label: '头像',
      button: widget.onTap != null,
      hint: widget.onTap == null ? null : '点击更换头像',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.isUploading ? null : widget.onTap,
        child: SizedBox(
          width: widget.radius * 2,
          height: widget.radius * 2,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              child,
              if (widget.isUploading)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: SizedBox(
                        width: widget.radius * 0.85,
                        height: widget.radius * 0.85,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _image(Uint8List bytes, Widget fallback) => ClipOval(
    child: Image.memory(
      bytes,
      width: widget.radius * 2,
      height: widget.radius * 2,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          fallback,
    ),
  );

  Widget _fallback(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: widget.fallbackBackgroundColor ?? colors.butter,
      foregroundColor: colors.ink,
      child: Text(
        _initial(widget.name),
        key: widget.fallbackTextKey,
        style: text.section.copyWith(color: colors.ink),
      ),
    );
  }

  static String _initial(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first);
  }
}
