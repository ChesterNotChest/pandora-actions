import 'generated/openapi.swagger.dart' as api;

/// 客户 PATCH 的“出现事实”请求体。
///
/// 生成的 [api.CustomerUpdateRequest] 无法区分“字段省略”和“显式 null”：它的
/// `toJson` 会把未设置字段写成 null，而服务端把 name/type 的 null 视为拒绝、
/// 把可选字段的 null 视为清空。B 端用本类表达：
/// - 只传非 null 的可选值 = 只修改这些字段；
/// - `clearX = true` = 显式传 null 清空该可选字段；
/// - name/customerType 不提供清空入口，与服务端 D1 一致。
///
/// 它仍是生成的 [api.CustomerUpdateRequest] 子类型，可直接传给生成客户端方法，
/// 不粘贴端点、不手改生成文件。
class CustomerUpdatePatch extends api.CustomerUpdateRequest {
  const CustomerUpdatePatch({
    super.name,
    super.customerType,
    super.contactName,
    super.contactPhone,
    super.address,
    super.notes,
    this.clearContactName = false,
    this.clearContactPhone = false,
    this.clearAddress = false,
    this.clearNotes = false,
  });

  final bool clearContactName;
  final bool clearContactPhone;
  final bool clearAddress;
  final bool clearNotes;

  @override
  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (name != null) json['name'] = name;
    if (customerType != null) json['customerType'] = customerType!.value;
    if (contactName != null) json['contactName'] = contactName;
    if (clearContactName) json['contactName'] = null;
    if (contactPhone != null) json['contactPhone'] = contactPhone;
    if (clearContactPhone) json['contactPhone'] = null;
    if (address != null) json['address'] = address;
    if (clearAddress) json['address'] = null;
    if (notes != null) json['notes'] = notes;
    if (clearNotes) json['notes'] = null;
    return json;
  }
}
