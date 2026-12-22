package com.pandora.server.services;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

/**
 * 客户资料的公开事务门面。
 *
 * <p>业务、字段投影与范围过滤集中在 {@link CustomerOperations}；本类只保留
 * Controller 可调用的认证上下文与只读/写事务边界，避免把领域实现散落到
 * 多个逐动作服务。
 */
@Service
@Transactional
public class CustomerService {

    private final CustomerOperations operations;

    public CustomerService(CustomerOperations operations) {
        this.operations = operations;
    }

    @Transactional(readOnly = true)
    public PageResult<Map<String, Object>> page(PermissionEvaluator.UserFact actor,
                                                String keyword, int page, int size) {
        return operations.page(actor, keyword, page, size);
    }

    @Transactional(readOnly = true)
    public CustomerDtos.DirectoryView directory(PermissionEvaluator.UserFact actor,
                                                 String keyword, int page, int size) {
        return operations.directory(actor, keyword, null, page, size);
    }

    @Transactional(readOnly = true)
    public CustomerDtos.DirectoryView directory(PermissionEvaluator.UserFact actor,
                                                 String keyword, String customerType, int page, int size) {
        return operations.directory(actor, keyword, customerType, page, size);
    }

    @Transactional(readOnly = true)
    public Map<String, Object> get(PermissionEvaluator.UserFact actor, long id) {
        return operations.get(actor, id);
    }

    public Map<String, Object> create(PermissionEvaluator.UserFact actor,
                                      CustomerDtos.CreateRequest request) {
        return operations.create(actor, request);
    }

    public Map<String, Object> patch(PermissionEvaluator.UserFact actor, long id,
                                     CustomerDtos.UpdateRequest request) {
        return operations.patch(actor, id, request);
    }
}