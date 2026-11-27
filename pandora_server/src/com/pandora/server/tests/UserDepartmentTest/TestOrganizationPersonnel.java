package com.pandora.server.tests.UserDepartmentTest;
import com.pandora.server.services.UserModule.SessionRevocation;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.tests.UserTest.FakeUserDepartureRelations;


import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.UserDepartmentModule.OrganizationPersonnelOperations;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
/** User-service tests isolate the command dependency. Real behavior/rollback is covered separately. */
public final class TestOrganizationPersonnel {
    private TestOrganizationPersonnel(){}
    public static OrganizationPersonnelOperations service(UserRepository users,SessionRevocation sessions,UserLifecycleLockPort locks,FakeUserDepartureRelations monitor){
        var command=mock(OrganizationPersonnelOperations.class);
        doAnswer(a->{long id=a.getArgument(1);locks.lock(id);var u=users.findById(id).orElseThrow(BusinessException::notFound);
            if(u.getPosition()==Position.ADMIN||u.getPosition()==Position.FOUNDER)throw BusinessException.invalid("userId","顶层人员不能离职");
            if(!u.isActive())return null;
            u.setStatus(AccountStatus.DISABLED);u.setPosition(Position.STAFF);users.save(u);monitor.cascadeDeparture(id);sessions.revokeAllOf(id);return null;
        }).when(command).disable(any(),anyLong());
        return command;
    }
}
