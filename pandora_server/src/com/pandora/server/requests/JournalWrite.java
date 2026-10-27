package com.pandora.server.requests;

import jakarta.validation.constraints.*;
import java.time.LocalDate;
import java.util.List;

/**
 * 日志保存请求。
 *
 * @param initialTagIds 仅创建时生效；更新请求不提供该字段，省略/空数组不清空既有标签
 */
public record JournalWrite(@NotNull @Positive Long creatorId, @NotNull LocalDate date,
                           @NotBlank String content,
                           List<@Positive Long> initialTagIds) {
    public JournalWrite(Long creatorId, LocalDate date, String content) {
        this(creatorId, date, content, null);
    }
}
