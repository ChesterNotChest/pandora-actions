import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'paper_density.dart';

/// 文本输入 —— 内容表面、主文字色文字、次要文字色 `1` 像素轮廓、圆角 `12`；
/// 获得焦点时采用主文字色 `2` 像素轮廓；校验失败给出**明确错误文字**，
/// 不只表现为边框变色，也不被装饰覆盖。
class PaperTextField extends StatefulWidget {
  const PaperTextField({
    super.key,
    this.label,
    this.semanticLabel,
    this.dense,
    this.contentPadding,
    this.hintText,
    this.helperText,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.initialValue,
    this.onChanged,
    this.onFieldSubmitted,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enabled = true,
    this.readOnly = false,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.counterText,
    this.validator,
    this.autovalidateMode = AutovalidateMode.disabled,
    this.inputFormatters,
    this.prefixIcon,
    this.suffixIcon,
    this.textCapitalization = TextCapitalization.none,
    this.fieldKey,
  });

  /// 可访问名称；也是校验失败时的定位依据。
  final String? label;
  final String? semanticLabel;
  final bool? dense;
  final EdgeInsetsGeometry? contentPadding;

  final String? hintText;
  final String? helperText;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool enabled;
  final bool readOnly;
  final int? maxLines;
  final int? minLines;
  final int? maxLength;

  /// 显式附带的计数文字（如 `12/200`）。
  ///
  /// 用于按 UTF-16 码元展示任务文本上限；调用方不得用 [maxLength] 代替，
  /// 因为 Flutter 默认按可见字素计数，口径与 Java/Dart `String.length` 不同。
  final String? counterText;

  /// 返回错误文字；返回 `null` 表示通过。
  final FormFieldValidator<String>? validator;

  final AutovalidateMode autovalidateMode;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final TextCapitalization textCapitalization;

  /// 供页面在提交失败后聚焦到具体字段。
  final Key? fieldKey;

  @override
  State<PaperTextField> createState() => PaperTextFieldState();
}

class PaperTextFieldState extends State<PaperTextField> {
  late TextEditingController _controller;
  bool _ownsController = false;

  /// 当前展示的错误文字（外部传入优先；校验文字由 [FormField] 自身呈现）。
  String? get errorText => widget.errorText;

  @override
  void initState() {
    super.initState();
    _bindController();
  }

  @override
  void didUpdateWidget(PaperTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.initialValue != widget.initialValue) {
      _unbindController();
      _bindController();
    }
  }

  @override
  void dispose() {
    _unbindController();
    super.dispose();
  }

  void _bindController() {
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = TextEditingController(text: widget.initialValue);
      _ownsController = true;
    }
  }

  void _unbindController() {
    if (_ownsController) _controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);
    final bool dense =
        widget.dense ??
        PaperDensityScope.maybeOf(context)?.denseFields ??
        false;

    return KeyedSubtree(
      // 供页面在提交失败后定位到具体字段。
      key: widget.fieldKey,
      child: Semantics(
        textField: true,
        label: widget.semanticLabel ?? widget.label,
        child: TextFormField(
          controller: _controller,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          obscureText: widget.obscureText,
          autocorrect: widget.autocorrect,
          enableSuggestions: widget.enableSuggestions,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          inputFormatters: widget.inputFormatters,
          maxLines: widget.maxLines,
          minLines: widget.minLines,
          maxLength: widget.maxLength,
          style: text.body,
          cursorColor: colors.ink,
          decoration: InputDecoration(
            isDense: dense,
            contentPadding:
                widget.contentPadding ??
                (dense
                    ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
                    : null),
            labelText: widget.label,
            hintText: widget.hintText,
            helperText: widget.helperText,
            helperMaxLines: 3,
            // 明确错误文字：不只靠边框变色。
            errorText: errorText,
            errorMaxLines: 3,
            prefixIcon: widget.prefixIcon,
            prefixIconConstraints: dense && widget.prefixIcon != null
                ? const BoxConstraints(minWidth: 28, minHeight: 28)
                : null,
            suffixIcon: widget.suffixIcon,
            suffixIconConstraints: dense && widget.suffixIcon != null
                ? const BoxConstraints(minWidth: 28, minHeight: 28)
                : null,
            counterText: widget.maxLength == null ? widget.counterText : null,
            counterStyle: text.dense,
          ),
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onFieldSubmitted,
          validator: widget.validator,
          autovalidateMode: widget.autovalidateMode,
        ),
      ),
    );
  }
}

/// 下拉选项。
@immutable
class PaperDropdownItem<T> {
  const PaperDropdownItem({
    required this.value,
    required this.label,
    this.enabled = true,
  });

  final T value;
  final String label;
  final bool enabled;
}

/// 下拉选择 —— 与输入框同一套外观；失败给文字并保留已选值。
class PaperDropdownField<T> extends StatelessWidget {
  const PaperDropdownField({
    super.key,
    required this.items,
    required this.onChanged,
    this.label,
    this.semanticLabel,
    this.dense,
    this.value,
    this.errorText,
    this.hintText,
    this.textStyle,
    this.iconSize,
    this.enabled = true,
  });

  final List<PaperDropdownItem<T>> items;
  final ValueChanged<T?> onChanged;
  final String? label;
  final String? semanticLabel;
  final bool? dense;
  final T? value;
  final String? errorText;
  final String? hintText;
  final TextStyle? textStyle;
  final double? iconSize;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final AppTextStyles text = AppTheme.text(context);
    final bool useDense =
        dense ?? PaperDensityScope.maybeOf(context)?.denseFields ?? false;
    return Semantics(
      label: semanticLabel ?? label,
      child: DropdownButtonFormField<T>(
        initialValue: value,
        isExpanded: true,
        style: textStyle ?? text.body,
        iconSize: iconSize ?? 24,
        hint: hintText == null ? null : Text(hintText!, style: text.dense),
        decoration: InputDecoration(
          isDense: useDense,
          contentPadding: useDense
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
              : null,
          labelText: label,
          errorText: errorText,
          errorMaxLines: 3,
        ),
        items: <DropdownMenuItem<T>>[
          for (final PaperDropdownItem<T> item in items)
            DropdownMenuItem<T>(
              value: item.value,
              enabled: item.enabled,
              child: Text(
                item.label,
                style: textStyle ?? text.body,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: enabled ? onChanged : null,
      ),
    );
  }
}

/// 勾选 —— 选中增加明确标记（勾形），不只靠底色变化。
class PaperCheckboxField extends StatelessWidget {
  const PaperCheckboxField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.errorText,
    this.enabled = true,
    this.description,
  });

  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final String? label;
  final String? errorText;
  final bool enabled;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    final Widget row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Checkbox(
          value: value,
          onChanged: enabled ? onChanged : null,
          semanticLabel: label,
        ),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (label != null) Text(label!, style: text.body),
                if (description != null) ...<Widget>[
                  const SizedBox(height: AppSpace.xxs),
                  Text(description!, style: text.dense),
                ],
              ],
            ),
          ),
        ),
      ],
    );

    if (errorText == null) {
      return MergeSemantics(child: row);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        MergeSemantics(child: row),
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.xl),
          child: Text(
            errorText!,
            style: text.dense.copyWith(color: colors.danger),
          ),
        ),
      ],
    );
  }
}

/// 表单容器：校验失败时聚焦首个出错字段并给出文字，不静默失败。
class PaperForm extends StatefulWidget {
  const PaperForm({
    super.key,
    required this.formKey,
    required this.child,
    this.onValidated,
    this.autovalidateMode = AutovalidateMode.disabled,
    this.focusFirstError = true,
  });

  final GlobalKey<FormState> formKey;
  final Widget child;

  /// 校验通过后的动作（通常是提交）。
  final Future<void> Function()? onValidated;

  final AutovalidateMode autovalidateMode;

  /// 校验失败时把键盘焦点移到首个出错字段（错误原因不被装饰或滚动埋掉）。
  final bool focusFirstError;

  @override
  State<PaperForm> createState() => PaperFormState();
}

class PaperFormState extends State<PaperForm> {
  String? _summaryError;
  bool _validating = false;

  /// 当前的表单级错误文字（无字段级错误时才出现）。
  String? get summaryError => _summaryError;

  bool get isValidating => _validating;

  /// 校验并执行提交；失败时聚焦首个出错字段。
  Future<bool> submit() async {
    if (_validating) return false;
    final FormState? form = widget.formKey.currentState;
    if (form == null) return false;

    setState(() {
      _validating = true;
      _summaryError = null;
    });

    try {
      if (!form.validate()) {
        if (widget.focusFirstError) _focusFirstInvalidField(form);
        if (mounted) setState(() => _summaryError = '请先修正标出的字段');
        return false;
      }
      final Future<void> Function()? action = widget.onValidated;
      if (action != null) await action();
      return true;
    } catch (e) {
      if (mounted) setState(() => _summaryError = e.toString());
      return false;
    } finally {
      if (mounted) setState(() => _validating = false);
    }
  }

  /// 在表单子树里找到首个带错误文字的字段并请求焦点。
  ///
  /// 只对公开约定的字段部件生效，不猜测其他自定义控件。
  void _focusFirstInvalidField(FormState form) {
    final BuildContext? formContext = widget.formKey.currentContext;
    if (formContext == null) return;
    FocusNode? target;
    void visit(Element element) {
      if (target != null) return;
      final Widget node = element.widget;
      if (node is PaperTextField &&
          (node.validator?.call(_fieldText(node))) != null) {
        target = node.focusNode;
        return;
      }
      element.visitChildren(visit);
    }

    formContext.visitChildElements(visit);
    target?.requestFocus();
  }

  static String? _fieldText(PaperTextField field) {
    final TextEditingController? controller = field.controller;
    return controller?.text ?? field.initialValue;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors colors = AppTheme.colors(context);
    final AppTextStyles text = AppTheme.text(context);

    return Form(
      key: widget.formKey,
      autovalidateMode: widget.autovalidateMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          widget.child,
          if (_summaryError != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Semantics(
              liveRegion: true,
              label: _summaryError,
              child: Text(
                _summaryError!,
                style: text.dense.copyWith(color: colors.danger),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
