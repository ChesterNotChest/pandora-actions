package com.pandora.server.tests.AdminAuditLogTest;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessTime;

import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;
import java.time.*;
import java.util.*;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.*;
public class OrganizationAuditActorTest {
    @Test void migrationActorIsReturnedFromSnapshotWithoutAccountLookup(){
        var logs=mock(BusinessAuditLogRepository.class);var permissions=mock(PermissionService.class);
        var clock=Clock.fixed(Instant.parse("2026-11-21T00:00:00Z"),ZoneOffset.UTC);
        var row=new BusinessAuditLog(clock.instant(),0,"数据迁移","SYSTEM",AuditAction.LEGACY_AFFILIATION_EXPORT,AuditTargetType.DEPARTMENT,10L,AuditRelatedType.USER,3L,true,null,null,"{\"legacyTable\":\"user_department\",\"legacyRowId\":1}",null,false,false);
        when(logs.count(any(),any(),any(),any(),any(),any())).thenReturn(1L);
        when(logs.page(any(),any(),any(),any(),any(),any(),anyInt(),anyInt())).thenReturn(List.of(row));
        var service=new AuditLogService(logs,permissions,new BusinessDate(clock,"+08:00"),new BusinessTime(clock,ZoneOffset.ofHours(8)));
        var item=service.page(new UserFact(1L,Role.ADMIN),null,null,null,"LEGACY_AFFILIATION_EXPORT",null,0,20).items().get(0);
        assertThat(item.actorUserId()).isZero();assertThat(item.actorName()).isEqualTo("数据迁移");assertThat(item.actorPosition()).isEqualTo("SYSTEM");assertThat(item.beforeJson()).containsEntry("legacyRowId",1);
    }
}
