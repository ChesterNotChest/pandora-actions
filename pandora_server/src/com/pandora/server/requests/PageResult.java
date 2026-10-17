package com.pandora.server.requests;

import java.util.List;

/**
 * 集合读取的统一形状。
 *
 * <p>{@code last} 是分页的<b>结束判据</b>：客户端据此停止翻页，
 * 不需要靠「返回条数是否等于页大小」去猜 —— 猜法在最后一页刚好塞满时
 * 会多翻一次。字段名与 {@code backend--goal}、{@code backend--journal}
 * 的集合读取一致，同一套读取合同只有这一个形状。
 *
 * <p>{@code total} 给出总量，便于列表页展示。排序由调用方给定，且必须以
 * 唯一键兜底，保证跨页不重不漏。
 *
 * @param items 本页摘要条目；无匹配时为空列表，不是 {@code null}
 * @param page  当前页码，从 0 起
 * @param size  页大小
 * @param total 过滤后的总条数
 * @param last  是否已经是最后一页
 * @param <T>   摘要条目类型
 */
public record PageResult<T>(
        List<T> items,
        int page,
        int size,
        long total,
        boolean last
) {

    /** 紧凑构造：条目永不为 {@code null}，调用方不必做空判。 */
    public PageResult {
        items = items == null ? List.of() : List.copyOf(items);
    }

    /**
     * 按页码、页大小与总量构造，结束判据在这里算，调用方不重复推导。
     *
     * @param items 本页条目
     * @param page  页码，从 0 起
     * @param size  页大小
     * @param total 总条数
     */
    public static <T> PageResult<T> of(List<T> items, int page, int size, long total) {
        long consumed = (long) (page + 1) * size;
        return new PageResult<>(items, page, size, total, consumed >= total);
    }
}
