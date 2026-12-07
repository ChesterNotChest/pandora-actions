package com.pandora.server.services;

import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Liaison;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.Paging;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/**
 * 客户对接记录的只读分页查询。
 *
 * <p>授权入口与客户详情共用 {@link CustomerOperations#requireVisibleCustomer}：
 * 创始人可读任意存在客户，其他在职人员必须先有本人当前有效 {@code customer_user}。
 * 作者身份只用于展示，不参与客户可见性判断。本服务不写入客户、授权或对接记录。
 */
@Service
@Transactional(readOnly = true)
public class CustomerLiaisonService {

    private final CustomerOperations access;
    private final CustomerLiaisonRepository liaisons;

    public CustomerLiaisonService(CustomerOperations access, CustomerLiaisonRepository liaisons) {
        this.access = access;
        this.liaisons = liaisons;
    }

    public PageResult<CustomerDtos.LiaisonItem> page(PermissionEvaluator.UserFact actor,
                                                     long customerId, int page, int size) {
        access.requireVisibleCustomer(actor, customerId);
        Paging.requireValid(page, size);
        long total = liaisons.countByCustomerId(customerId);
        List<Object[]> rows = (long) page * size >= total
                ? List.of()
                : liaisons.findPageWithAuthorName(customerId, PageRequest.of(page, size));
        return PageResult.of(rows.stream().map(CustomerLiaisonService::item).toList(),
                page, size, total);
    }

    private static CustomerDtos.LiaisonItem item(Object[] row) {
        Liaison liaison = (Liaison) row[0];
        String projectedName = (String) row[1];
        String authorName = projectedName == null || projectedName.isBlank()
                ? String.valueOf(liaison.getAuthorUserId())
                : projectedName;
        return new CustomerDtos.LiaisonItem(liaison.getId(), liaison.getCustomerId(),
                liaison.getAuthorUserId(), authorName, liaison.getLiaisonAt(),
                liaison.getContent());
    }
}
