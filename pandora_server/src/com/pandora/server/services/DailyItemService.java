package com.pandora.server.services;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;


import com.pandora.server.repositories.DailyItemRepository.DailyItemRepository;
import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import com.pandora.server.requests.DailyItemView;
import com.pandora.server.schema.DailyItem;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.List;

/**
 * 每日事项门面：只有 owner id，不依赖职位或权限矩阵。
 *
 * <p>集合读取按 {@code ownerId} 收窄；PATCH/DELETE 先按 id 锁读归属事实，
 * 再由本层比较 owner。这样同时满足“他人已存在返回 FORBIDDEN”和“不存在返回 NOT_FOUND”，
 * 且主管、管理员、创始人没有职位后门。
 */
@Service
public class DailyItemService {

    private final DailyItemRepository repository;
    private final BusinessTime time;

    public DailyItemService(DailyItemRepository repository, BusinessTime time) {
        this.repository = repository;
        this.time = time;
    }

    @Transactional(readOnly = true)
    public List<DailyItemView> list(long ownerId, Instant from, Instant to) {
        if (from == null) {
            throw ApiException.validation("start_time_from", "开始时间不能为空");
        }
        if (to == null) {
            throw ApiException.validation("start_time_to", "结束时间不能为空");
        }
        if (!from.isBefore(to)) {
            throw ApiException.validation("start_time_to", "结束时间必须晚于开始时间");
        }
        return repository.findActiveByOwnerAndRange(ownerId, from, to).stream()
                .map(DailyItemView::of)
                .toList();
    }

    @Transactional
    public DailyItemView create(long ownerId, DailyItemCreateRequest request) {
        if (request == null) {
            throw ApiException.validation("request", "请求不能为空");
        }
        String content = validateContent(request.content());
        Instant startTime = apiInstant(request.startTime(), "start_time");
        Instant endTime = request.endTime() == null ? startTime : apiInstant(request.endTime(), "end_time");
        validateRange(startTime, endTime);
        DailyItem created = DailyItem.create(ownerId, content, startTime, time.now());
        created.setEndTime(endTime);
        return DailyItemView.of(repository.save(created));
    }

    @Transactional
    public DailyItemView edit(long ownerId, long itemId, DailyItemEditRequest request) {
        if (request == null || (request.content() == null && request.startTime() == null && request.endTime() == null)) {
            throw ApiException.validation("request", "至少提供 content 或 start_time");
        }
        DailyItem item = ownedItem(ownerId, itemId);
        String content = request.content() == null
                ? item.getContent() : validateContent(request.content());
        Instant startTime = request.startTime() == null
                ? item.getStartTime() : apiInstant(request.startTime(), "start_time");
        Instant endTime = request.endTime() == null ? item.getEndTime() : apiInstant(request.endTime(), "end_time");
        validateRange(startTime, endTime);
        item.edit(content, startTime, time.now());
        item.setEndTime(endTime);
        repository.flush();
        return DailyItemView.of(item);
    }

    @Transactional
    public void delete(long ownerId, long itemId) {
        DailyItem item = ownedItem(ownerId, itemId);
        item.disable(time.now());
        repository.flush();
    }

    private DailyItem ownedItem(long ownerId, long itemId) {
        // 固定先锁定归属事实，再锁定目标行；所有写入必须保持此顺序。
        DailyItemRepository.Ownership ownership = repository.lockActiveOwnership(itemId)
                .orElseThrow(ApiException::dailyItemNotFound);
        if (ownership.ownerId() != ownerId) {
            throw ApiException.forbidden();
        }
        return repository.lockActiveByIdAndOwner(itemId, ownerId)
                .orElseThrow(ApiException::dailyItemNotFound);
    }

    private static void validateRange(Instant start, Instant end) {
        if (end.isBefore(start)) {
            throw ApiException.validation("end_time", "结束时间不得早于开始时间");
        }
    }

    private static String validateContent(String content) {
        if (content == null) {
            throw ApiException.validation("content", "内容须为 1 至 200 个 UTF-16 代码单元");
        }
        String clean = content.strip();
        if (clean.isEmpty() || clean.length() > 200) {
            throw ApiException.validation("content", "内容须为 1 至 200 个 UTF-16 代码单元");
        }
        return clean;
    }

    private static Instant apiInstant(OffsetDateTime value, String field) {
        if (value == null) {
            throw ApiException.validation(field, "时间不能为空");
        }
        return BusinessTime.requireMillisecondPrecision(value.toInstant(), field);
    }
}
