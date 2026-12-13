import '../../../../core/api/generated/openapi.swagger.dart' as api;
import '../../../../core/errors/app_failure.dart';
import '../../api/admin_api.dart';
import '../customer_import.dart';

/// Preserve an omitted notes field separately from an explicit null.
class _CustomerImportWireRequest extends api.CustomerImportRequest {
  const _CustomerImportWireRequest(this.importRows);

  final List<Map<String, Object?>> importRows;

  @override
  Map<String, dynamic> toJson() => {'rows': importRows};
}

final class AdminCustomerImportRepository implements CustomerImportGateway {
  const AdminCustomerImportRepository(this._api);
  final AdminApi _api;

  @override
  Future<Map<String, dynamic>> previewCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => _response(
    await _api.invoke(
      (client, auth) => client.apiCustomersImportPreviewPost(
        authorization: auth,
        body: _CustomerImportWireRequest(rows),
      ),
    ),
  );

  @override
  Future<Map<String, dynamic>> commitCustomerImport(
    List<Map<String, Object?>> rows,
  ) async => _response(
    await _api.invoke(
      (client, auth) => client.apiCustomersImportPost(
        authorization: auth,
        body: _CustomerImportWireRequest(rows),
      ),
    ),
  );

  static Map<String, dynamic> _response(Object? data) {
    if (data is Map<String, dynamic>) return data;
    throw AppFailure.malformedResponse();
  }
}
