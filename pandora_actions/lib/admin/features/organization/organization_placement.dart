import 'organization_models.dart';

/// One destination means one atomic command, never a remove/add sequence.
enum OrgPlacementKind {
  pool,
  departmentMember,
  teamMember,
  teamRemoval,
  departmentLeader,
  teamLeader,
}

class OrgPlacement {
  const OrgPlacement.pool()
    : kind = OrgPlacementKind.pool,
      organizationId = null;
  const OrgPlacement.departmentMember(this.organizationId)
    : kind = OrgPlacementKind.departmentMember;
  const OrgPlacement.teamMember(this.organizationId)
    : kind = OrgPlacementKind.teamMember;
  const OrgPlacement.teamRemoval(this.organizationId)
    : kind = OrgPlacementKind.teamRemoval;
  const OrgPlacement.departmentLeader(this.organizationId)
    : kind = OrgPlacementKind.departmentLeader;
  const OrgPlacement.teamLeader(this.organizationId)
    : kind = OrgPlacementKind.teamLeader;
  final OrgPlacementKind kind;
  final String? organizationId;
}

/// Generated-contract adapters implement the atomic affiliation/appointment boundary.
abstract interface class OrganizationPlacementRepository {
  Future<void> placePerson(String userId, OrgPlacement destination);
  Future<void> clearLeader(OrgSelection organization);
}
