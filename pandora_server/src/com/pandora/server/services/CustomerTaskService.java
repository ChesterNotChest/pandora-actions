package com.pandora.server.services;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.CustomerTaskModule.CustomerTaskOperations;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

/**
 * 任务—客户连接的事务门面；控制器只解析请求。
 *
 * <p>读取不写任务或关系；写入在 {@link CustomerTaskOperations} 内按固定锁序完成
 * 双重资格复核与审计，不经过任务编辑/审核入口。
 */
@Service
public class CustomerTaskService {

    private final CustomerTaskOperations operations;

    public CustomerTaskService(CustomerTaskOperations operations) {
        this.operations = operations;
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.Summary> candidates(long actorId, long taskId,
                                                       String keyword, int page, int size) {
        return operations.candidates(actorId, taskId, keyword, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<CustomerDtos.Summary> creationCandidates(long actorId, String keyword,
                                                               int page, int size) {
        return operations.creationCandidates(actorId, keyword, page, size);
    }

    @Transactional(readOnly = true)
    public PageResult<Map<String, Object>> customers(long actorId, long taskId,
                                                     int page, int size) {
        return operations.customers(actorId, taskId, page, size);
    }

    @Transactional
    public void bind(long actorId, long taskId, long customerId) {
        operations.bind(actorId, taskId, customerId);
    }

    @Transactional
    public void unbind(long actorId, long taskId, long customerId) {
        operations.unbind(actorId, taskId, customerId);
    }
}
