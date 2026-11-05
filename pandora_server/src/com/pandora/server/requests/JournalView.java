package com.pandora.server.requests;

import java.time.Instant;
import java.time.LocalDate;

/**
 * 日志视图。
 *
 * <p>{@code createdAt} 是服务端写入的创建时刻（UTC）。客户端据此计算
 * 「新建后 24 小时内」的编辑窗口；最终能否写入仍以服务端复核为准。
 */
public record JournalView(long id, String content, long creatorId, LocalDate date,
                          java.util.List<TagView> tags, Instant createdAt) {
    public JournalView(long id, String content, long creatorId, LocalDate date) {
        this(id, content, creatorId, date, java.util.List.of(), null);
    }

    public JournalView(long id, String content, long creatorId, LocalDate date, Instant createdAt) {
        this(id, content, creatorId, date, java.util.List.of(), createdAt);
    }

    public JournalView(long id, String content, long creatorId, LocalDate date,
                       java.util.List<TagView> tags) {
        this(id, content, creatorId, date, tags, null);
    }
}
