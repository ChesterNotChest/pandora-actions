package com.pandora.server.services;
import com.pandora.server.services.PermissionEvaluator.UserFact;
/** 组织模块当前操作者，必须通过共享认证取得。 */
public interface CurrentOperatorProvider { UserFact currentOperator(); }
