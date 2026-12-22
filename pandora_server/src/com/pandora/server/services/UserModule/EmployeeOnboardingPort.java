package com.pandora.server.services.UserModule;

import com.pandora.server.requests.UserDtos;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;

/**
 * 管理员新增员工与首份劳动合同原子落库的跨模块端口。
 *
 * <p>实现方负责上传管理员行锁、待入职对象复核、人员与合同及两条审计的同一事务，
 * 并在可写事务内执行授权修订失效回调；失败时整体回滚。
 */
public interface EmployeeOnboardingPort {

    UserDtos.InitialPasswordDelivered createEmployeeWithFirstContract(
            UserFact actor, UserDtos.CreateRequest request, Runnable authorizationInvalidator);
}
