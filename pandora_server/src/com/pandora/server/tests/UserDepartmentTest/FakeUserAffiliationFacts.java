package com.pandora.server.tests.UserDepartmentTest;

import com.pandora.server.services.UserDepartmentModule.UserAffiliationFacts;
import com.pandora.server.requests.DepartmentSummary;
import com.pandora.server.requests.TeamSummary;
import com.pandora.server.schema.Position;

import java.util.List;
import com.pandora.server.services.RolePermissionModule.OrganizationPositionLimits;

/**
 * 组织归属窄事实的测试替身。
 *
 * <p>它只登记测试场景需要的归属快照和职位兼容性结论，不复制组织层级规则；
 * 负责人精确职位与普通成员上限的真实规则由 {@code OrganizationPositionLimits}
 * 和 SQLite 事实测试验证。
 */
public final class FakeUserAffiliationFacts implements UserAffiliationFacts {

    private Affiliations affiliations = Affiliations.empty();
    private boolean positionFits = true;
    private int findCalls;
    private int fitCalls;
    private long lastFitUserId;
    private Position lastFitPosition;

    public FakeUserAffiliationFacts withDepartments(DepartmentSummary... departments) {
        affiliations = new Affiliations(
                List.of(departments), affiliations.teams(),
                affiliations.ledDepartmentIds(), affiliations.ledTeamIds());
        return this;
    }

    public FakeUserAffiliationFacts withTeams(TeamSummary... teams) {
        affiliations = new Affiliations(
                affiliations.departments(), List.of(teams),
                affiliations.ledDepartmentIds(), affiliations.ledTeamIds());
        return this;
    }

    public FakeUserAffiliationFacts withLedDepartments(Integer... departmentIds) {
        affiliations = new Affiliations(
                affiliations.departments(), affiliations.teams(),
                List.of(departmentIds), affiliations.ledTeamIds());
        return this;
    }

    public FakeUserAffiliationFacts withLedTeams(Integer... teamIds) {
        affiliations = new Affiliations(
                affiliations.departments(), affiliations.teams(),
                affiliations.ledDepartmentIds(), List.of(teamIds));
        return this;
    }

    public FakeUserAffiliationFacts withPositionFits(boolean fits) {
        this.positionFits = fits;
        return this;
    }

    public int findCalls() {
        return findCalls;
    }

    public int fitCalls() {
        return fitCalls;
    }

    public long lastFitUserId() {
        return lastFitUserId;
    }

    public Position lastFitPosition() {
        return lastFitPosition;
    }

    @Override
    public Affiliations find(long userId) {
        findCalls++;
        return affiliations;
    }

    @Override
    public boolean fitsPosition(long userId, Position position) {
        fitCalls++;
        lastFitUserId = userId;
        lastFitPosition = position;
        return positionFits;
    }
}
