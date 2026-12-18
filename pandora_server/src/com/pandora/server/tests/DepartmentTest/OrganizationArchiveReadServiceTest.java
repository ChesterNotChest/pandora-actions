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
        for (var call : java.util.List.<org.junit.jupiter.api.function.Executable>of(
                () -> service.departments(actor, Integer.MAX_VALUE, 100),
                () -> service.teams(actor, Integer.MAX_VALUE, 100))) {
            com.pandora.server.services.shared.ApiException failure =
                    assertThrows(com.pandora.server.services.shared.ApiException.class,
                            call::execute);
            org.junit.jupiter.api.Assertions.assertEquals(
                    com.pandora.server.services.shared.ErrorCode.VALIDATION_FAILED,
                    failure.getCode());
            org.junit.jupiter.api.Assertions.assertTrue(
                    failure.getFields().containsKey("page"));
        }
        verifyNoInteractions(departments, teams);
    }

}
