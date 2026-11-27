package com.pandora.server.services.UserModule;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
/** 组织模块当前操作者，必须通过共享认证取得。 */
public interface CurrentOperatorProvider { UserFact currentOperator(); }
