import 'package:flutter/foundation.dart';
import 'package:pandora_actions/core/errors/app_failure.dart';

enum PeopleLookupLevel { root, department, departmentPeople, team, other }

@immutable
class PeopleLookupLocation {
  const PeopleLookupLocation.root()
    : level = PeopleLookupLevel.root,
      id = '',
      label = '人员查找';
  const PeopleLookupLocation({
    required this.level,
    required this.id,
    required this.label,
  });
  final PeopleLookupLevel level;
  final String id;
  final String label;
  String get key => '${level.name}:$id';
}

/// 只用于进一步收窄结果，不能替代数据源的服务端授权。
@immutable
class PeopleLookupScope {
  const PeopleLookupScope({
    required this.key,
    this.allowedPersonIds,
    this.requireBusinessAccess = true,
  });
  static const directory = PeopleLookupScope(key: 'directory');
  final String key;
  final Set<String>? allowedPersonIds;

  /// 选人只读取目录候选，不以能否查看其日志/任务决定可选资格。
  final bool requireBusinessAccess;
  bool allows(String id) => allowedPersonIds?.contains(id) ?? true;
}

@immutable
class LookupPerson {
  const LookupPerson({
    required this.id,
    required this.name,
    required this.username,
    required this.position,
    this.canViewBusiness = true,
  });
  final String id;
  final String name;
  final String username;
  final String position;

  /// 日志和人员级任务查询均通过服务端授权，才允许打开员工视图。
  final bool canViewBusiness;
}

@immutable
class PeopleLookupRow {
  const PeopleLookupRow.group({
    required this.label,
    this.subtitle = '',
    required this.destination,
    this.restrictedBusiness = false,
  }) : person = null;
  PeopleLookupRow.person(LookupPerson value)
    : label = value.name,
      subtitle = [
        value.position,
        value.username,
      ].where((part) => part.isNotEmpty).join(' · '),
      person = value,
      destination = null,
      restrictedBusiness = false;
  final String label;
  final String subtitle;
  final LookupPerson? person;
  final PeopleLookupLocation? destination;

  /// 仅根层部门组行由服务端集合提示填充；团队/其他/部门全部人员保持 false。
  final bool restrictedBusiness;
  String get key => person == null ? destination!.key : 'person:${person!.id}';
}

/// 各业务可以注入自己的授权候选数据源；本轮只读浏览，不定义选人结果。
abstract interface class PeopleLookupRepository {
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  });
  void invalidate();
}

class UnavailablePeopleLookupRepository implements PeopleLookupRepository {
  const UnavailablePeopleLookupRepository();
  @override
  Future<List<PeopleLookupRow>> load(
    PeopleLookupLocation location, {
    required String keyword,
    required PeopleLookupScope scope,
  }) async {
    throw AppFailure.backendUnavailable();
  }

  @override
  void invalidate() {}
}
