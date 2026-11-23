package com.pandora.server.tests;

import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.schema.Role;
import com.pandora.server.services.OrganizationArchiveReadService;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.*;

class OrganizationArchiveReadServiceTest {
    @Test void nonAdminCannotReadEitherArchive() {
        var departments = mock(DepartmentRepository.class);
        var teams = mock(TeamRepository.class);
        var service = new OrganizationArchiveReadService(departments, teams);
        var actor = new UserFact(2, Role.FOUNDER);
        assertThrows(RuntimeException.class, () -> service.departments(actor, 0, 20));
        assertThrows(RuntimeException.class, () -> service.teams(actor, 0, 20));
        verifyNoInteractions(departments, teams);
    }
}
