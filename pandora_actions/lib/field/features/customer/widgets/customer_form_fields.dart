import 'package:flutter/material.dart';

import '../../../../core/ui/paper_fields.dart';
import '../customer_models.dart';

class CustomerFormFields extends StatefulWidget {
  const CustomerFormFields({
    super.key,
    required this.initial,
    required this.formKey,
    required this.onChanged,
    this.enabled = true,
  });

  final CustomerInput initial;
  final GlobalKey<FormState> formKey;
  final ValueChanged<CustomerInput> onChanged;
  final bool enabled;

  @override
  State<CustomerFormFields> createState() => _CustomerFormFieldsState();
}

class _CustomerFormFieldsState extends State<CustomerFormFields> {
  late final name = TextEditingController(text: widget.initial.name);
  late final contact = TextEditingController(text: widget.initial.contactName);
  late final phone = TextEditingController(text: widget.initial.contactPhone);
  late final address = TextEditingController(text: widget.initial.address);
  late final notes = TextEditingController(text: widget.initial.notes);
  late final membershipExpiresOn = TextEditingController(
    text: CustomerFieldLimits.dateText(widget.initial.membershipExpiresOn),
  );
  late final benefitsReturnedAmount = TextEditingController(
    text: widget.initial.benefitsReturnedAmount,
  );
  late final activityParticipationCount = TextEditingController(
    text: '${widget.initial.activityParticipationCount}',
  );
  late final noWinCount = TextEditingController(
    text: '${widget.initial.noWinCount}',
  );
  late CustomerType type = widget.initial.customerType;
  bool _phoneTouched = false;

  void _emit() => widget.onChanged((
    name: name.text.trim(),
    customerType: type,
    contactName: contact.text.trim(),
    // 编辑时未触碰电话不发送该字段；空白清空时发送空串以触发 PATCH null。
    contactPhone: _phoneTouched ? phone.text.trim() : null,
    address: address.text.trim(),
    notes: notes.text.trim(),
    membershipExpiresOn: CustomerFieldLimits.parseDate(
      membershipExpiresOn.text,
    ),
    benefitsReturnedAmount: benefitsReturnedAmount.text.trim(),
    activityParticipationCount: CustomerFieldLimits.parseCount(
      activityParticipationCount.text,
    ),
    noWinCount: CustomerFieldLimits.parseCount(noWinCount.text),
  ));

  Widget _field(
    String label,
    TextEditingController controller,
    int limit, {
    Key? fieldKey,
    bool required = false,
    int lines = 1,
    String? Function(String value)? extraValidator,
    FormFieldValidator<String>? validator,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => PaperTextField(
        key: fieldKey,
        label: label,
        controller: controller,
        enabled: widget.enabled,
        maxLines: lines,
        counterText: '${value.text.runes.length}/$limit',
        validator:
            validator ??
            (text) =>
                CustomerFieldLimits.validationError(
                  text ?? '',
                  limit,
                  required: required,
                ) ??
                extraValidator?.call(text ?? ''),
        onChanged: (value) {
          onChanged?.call(value);
          _emit();
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: widget.formKey,
    child: Column(
      children: [
        _field('名称', name, CustomerFieldLimits.name, required: true),
        DropdownButtonFormField<CustomerType>(
          initialValue: type,
          decoration: const InputDecoration(labelText: '客户类型'),
          items: const [
            DropdownMenuItem(value: CustomerType.enterprise, child: Text('企业')),
            DropdownMenuItem(value: CustomerType.ordinary, child: Text('普通')),
          ],
          onChanged: widget.enabled
              ? (value) {
                  if (value == null) return;
                  setState(() => type = value);
                  _emit();
                }
              : null,
        ),
        const SizedBox(height: 12),
        _field('联系人', contact, CustomerFieldLimits.contactName),
        _field(
          '电话',
          phone,
          CustomerFieldLimits.contactPhone,
          validator: (text) =>
              CustomerFieldLimits.contactPhoneError(text ?? ''),
          onChanged: (_) => _phoneTouched = true,
        ),
        _field('地址', address, CustomerFieldLimits.address),
        _field('备注', notes, CustomerFieldLimits.notes, lines: 3),
        _field(
          '会员到期日',
          membershipExpiresOn,
          10,
          fieldKey: const Key('customer-membership-expires-on'),
          extraValidator: CustomerFieldLimits.dateError,
        ),
        _field(
          '权益已返金额',
          benefitsReturnedAmount,
          19,
          fieldKey: const Key('customer-benefits-returned-amount'),
          extraValidator: CustomerFieldLimits.amountError,
        ),
        _field(
          '活动参与次数',
          activityParticipationCount,
          10,
          fieldKey: const Key('customer-activity-participation-count'),
          extraValidator: CustomerFieldLimits.countError,
        ),
        _field(
          '未中奖次数',
          noWinCount,
          10,
          fieldKey: const Key('customer-no-win-count'),
          extraValidator: CustomerFieldLimits.countError,
        ),
      ],
    ),
  );

  @override
  void dispose() {
    for (final controller in [
      name,
      contact,
      phone,
      address,
      notes,
      membershipExpiresOn,
      benefitsReturnedAmount,
      activityParticipationCount,
      noWinCount,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }
}
