package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** The service under test is real; the authority/repository dependencies are controlled facts. */
public class PermissionBoundaryContractTest {
    private final RolePermissionRepository repository = mock(RolePermissionRepository.class);
    private final CurrentActorPort actors = mock(CurrentActorPort.class);
    private final UserFactsPort users = mock(UserFactsPort.class);
    private final PermissionService permissions = new PermissionService(repository, actors, users);
    private final UserFact lead = new UserFact(7L, Role.TEAM_LEAD);
    private final UserFact staff = new UserFact(8L, Role.EMPLOYEE);

    private void rule(String value) {
        RolePermission row = mock(RolePermission.class);
        when(row.getPermissionEntityName()).thenReturn(value);
        when(repository.findActive(Role.TEAM_LEAD, "view", "task")).thenReturn(Optional.of(row));
    }

    @Test void currentActorNormal() {
        when(actors.authenticatedId("Bearer valid")).thenReturn(7L);
        when(users.find(7L)).thenReturn(Optional.of(lead));
        assertEquals(lead, permissions.currentActor("Bearer valid"));
        verify(users).find(7L);
    }

    @Test void currentActorSmallestId() {
        UserFact first = new UserFact(1L, Role.EMPLOYEE);
        when(actors.authenticatedId("Bearer first")).thenReturn(1L);
        when(users.find(1L)).thenReturn(Optional.of(first));
        assertEquals(first, permissions.currentActor("Bearer first"));
    }

    @Test void currentActorMissing() {
        when(actors.authenticatedId("Bearer departed")).thenReturn(7L);
        when(users.find(7L)).thenReturn(Optional.empty());
        BusinessException ex = assertThrows(BusinessException.class,
                () -> permissions.currentActor("Bearer departed"));
        assertEquals("UNAUTHENTICATED", ex.code());
        assertEquals(401, ex.status());
    }

    @Test void criterionNormal() {
        rule("hie:view:task");
        assertEquals(PermissionCriterion.hie,
                permissions.criterion(Role.TEAM_LEAD, PermissionOperation.view, PermissionResource.task));
    }

    @Test void criterionMissingDefaultsToStop() {
        when(repository.findActive(Role.TEAM_LEAD, "view", "task")).thenReturn(Optional.empty());
        assertEquals(PermissionCriterion.stp,
                permissions.criterion(Role.TEAM_LEAD, PermissionOperation.view, PermissionResource.task));
    }

    @Test void criterionCorruptRow() {
        rule("mng:view:task:trailing");
        assertThrows(IllegalArgumentException.class,
                () -> permissions.criterion(Role.TEAM_LEAD, PermissionOperation.view, PermissionResource.task));
    }

    @Test void requireNormal() {
        rule("mng:view:task");
        assertDoesNotThrow(() -> permissions.require(lead, PermissionOperation.view,
                PermissionResource.task, ResourceFacts.ownedBy(staff)));
    }

    @Test void requireEmptyAssociatedBoundary() {
        rule("slf:view:task");
        assertDoesNotThrow(() -> permissions.require(lead, PermissionOperation.view,
                PermissionResource.task, new ResourceFacts(lead, List.of())));
    }

    @Test void requireDenied() {
        rule("stp:view:task");
        BusinessException ex = assertThrows(BusinessException.class, () -> permissions.require(lead,
                PermissionOperation.view, PermissionResource.task, ResourceFacts.ownedBy(staff)));
        assertEquals("FORBIDDEN", ex.code());
        assertEquals(403, ex.status());
        assertTrue(ex.fields().isEmpty());
    }

    @Test void canNormal() {
        rule("hie:view:task");
        when(users.isAncestorOrSelf(8L, 7L)).thenReturn(true);
        assertTrue(permissions.can(lead, PermissionOperation.view,
                PermissionResource.task, ResourceFacts.ownedBy(staff)));
    }

    @Test void canSelfBoundary() {
        rule("hie:view:task");
        when(users.isAncestorOrSelf(7L, 7L)).thenReturn(true);
        assertTrue(permissions.can(lead, PermissionOperation.view,
                PermissionResource.task, ResourceFacts.ownedBy(lead)));
        verify(users).isAncestorOrSelf(7L, 7L);
        verify(users, never()).subordinateIds(anyLong());
    }

    @Test void canInvalidSelfDenied() {
        rule("hie:view:task");
        when(users.isAncestorOrSelf(7L, 7L)).thenReturn(false);
        assertFalse(permissions.can(lead, PermissionOperation.view,
                PermissionResource.task, ResourceFacts.ownedBy(lead)),
                "hie 本人也必须由有效组织节点原语命中");
    }

    @Test void canUnscopedDenied() {
        rule("hie:view:task");
        when(users.isAncestorOrSelf(8L, 7L)).thenReturn(false);
        assertFalse(permissions.can(lead, PermissionOperation.view,
                PermissionResource.task, ResourceFacts.ownedBy(staff)));
    }
}
