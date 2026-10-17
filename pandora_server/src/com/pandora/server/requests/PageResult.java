package com.pandora.server.requests;

import org.springframework.data.domain.Page;

import java.util.List;
import java.util.function.Function;

/**
 * 集合读取的分页结果。
 *
 * <p>{@code last} 是分页结束判据 —— 客户端据此停止翻页，不必靠返回条数猜测
 * （{@code standard--api-read-pattern} 的「分页结束、空结果与不存在有明确判据」）。
 * 空结果是成功的空集合，不是错误。
 *
 * @param items 当前页的条目
 * @param page  当前页码，从 1 起
 * @param size  每页条数
 * @param total 符合条件的总条数
 * @param last  是否已到最后一页
 * @param <T>   条目类型
 */
public record PageResult<T>(
        List<T> items,
        int page,
        int size,
        long total,
        boolean last
) {

    public PageResult {
        items = List.copyOf(items);
    }

    /** 由 Spring Data 的分页对象装配；摘要字段与排序键均由仓储查询给出。 */
    public static <E, T> PageResult<T> of(Page<E> source, Function<E, T> mapper) {
        return new PageResult<>(
                source.getContent().stream().map(mapper).toList(),
                source.getNumber() + 1,
                source.getSize(),
                source.getTotalElements(),
                !source.hasNext()
        );
    }
}
