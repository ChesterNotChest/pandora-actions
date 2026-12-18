package com.pandora.server.tests.DepartmentTest;

import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository.TeamRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.OrganizationArchiveReadService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

public class OrganizationArchiveReadServiceTest {
    @Test void nonAdminCannotReadEitherArchive() {
        var departments = mock(DepartmentRepository.class);
        var teams = mock(TeamRepository.class);
        var service = new OrganizationArchiveReadService(departments, teams);
        var actor = new UserFact(2, Role.FOUNDER);
        assertThrows(RuntimeException.class, () -> service.departments(actor, 0, 20));
        assertThrows(RuntimeException.class, () -> service.teams(actor, 0, 20));
        verifyNoInteractions(departments, teams);
    }

    @Test void oversizedPageRejected() {
        var departments = mock(DepartmentRepository.class);
        var teams = mock(TeamRepository.class);
        var service = new OrganizationArchiveReadService(departments, teams);
        var actor = new UserFact(1, Role.ADMIN);
        assertThrows(com.pandora.server.services.shared.ApiException.class,
                () -> service.departments(actor, Integer.MAX_VALUE, 100));
        assertThrows(com.pandora.server.services.shared.ApiException.class,
                () -> service.teams(actor, Integer.MAX_VALUE, 100));
        verifyNoInteractions(departments, teams);
    }

}
