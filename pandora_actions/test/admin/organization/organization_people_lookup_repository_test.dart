import 'package:flutter_test/flutter_test.dart';
import 'package:pandora_actions/admin/features/organization/organization_models.dart';
import 'package:pandora_actions/admin/features/organization/organization_people_lookup_repository.dart';
import 'package:pandora_actions/core/people_lookup/people_lookup_repository.dart';

void main() {
  test('管理端按账号搜索，回填部门后仍保留账号并遵守候选交集', () async {
    const person = OrgPerson(id: '17', name: '张三', username: 'engineer.alpha');
    final enriched = person.withDepartmentIds({'dept-1'});
    expect(enriched.username, 'engineer.alpha');
    final repository = OrganizationPeopleLookupRepository(
      OrganizationSnapshot(departments: const [], directory: [enriched]),
    );
    final rows = await repository.load(
      const PeopleLookupLocation.root(),
      keyword: ' ENGINEER.ALPHA ',
      scope: PeopleLookupScope.directory,
    );
    expect(rows.single.person!.id, '17');
    expect(rows.single.person!.username, 'engineer.alpha');
    expect(
      await repository.load(
        const PeopleLookupLocation.root(),
        keyword: 'engineer',
        scope: const PeopleLookupScope(
          key: 'excluded',
          allowedPersonIds: {'99'},
        ),
      ),
      isEmpty,
    );
  });
}
