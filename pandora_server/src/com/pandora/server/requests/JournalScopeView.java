package com.pandora.server.requests;

import java.time.LocalDate;

/**
 * 下级日志列表的一条记录。
 *
 * <p>与 {@link JournalView} 的区别只在多了创建人展示信息：列表要让人分清
 * 「这是谁的日志」。按创建人读取的既有接口仍返回 {@code JournalView}，两处
 * 契约不互相牵动。
 *
 * @param id          日志标识
 * @param content     日志正文
 * @param creatorId   创建人标识
 * @param creatorName 创建人姓名
 * @param positionName 创建人职位名（中文）
 * @param date        业务日期
 */
public record JournalScopeView(
        long id,
        String content,
        long creatorId,
        String creatorName,
        String positionName,
        LocalDate date
) {
}
