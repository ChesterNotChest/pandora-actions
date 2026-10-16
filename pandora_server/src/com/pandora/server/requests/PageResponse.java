package com.pandora.server.requests;

import java.util.List;

/**
 * 集合适配读取的响应外壳。
 *
 * <p>三类判据必须让客户端能确定，而不必靠猜：
 * <ul>
 *   <li><b>是否已到末页</b> —— {@code hasNext}，客户端据此停止翻页，不去数返回条数；</li>
 *   <li><b>空结果是成功</b> —— {@code items} 为空数组且 {@code success} 为 true，
 *       与请求出错区分；</li>
 *   <li><b>对象不存在</b> —— 走单对象读取的失败语义，不用空对象冒充存在，
 *       因此本形状只服务集合读取。</li>
 * </ul>
 *
 * <p>{@code total} 是当前过滤条件下的总数，供客户端显示与跳页；分页是否结束不靠它判断，
 * 因为过滤条件在两次请求之间可能变化。
 *
 * <p>见 openspec/specs/standard--api-read-pattern/spec.md 的
 * 「分页结束、空结果与不存在有明确判据」。
 *
 * @param items   当前页的条目，可能为空
 * @param page    页码，从 0 开始
 * @param size    每页条数
 * @param total   过滤条件下的总条数
 * @param hasNext 是否还有下一页
 * @param <T>     条目类型
 */
public record PageResponse<T>(
        List<T> items,
        int page,
        int size,
        long total,
        boolean hasNext
) {

    public static <T> PageResponse<T> of(List<T> items, int page, int size, long total) {
        return new PageResponse<>(List.copyOf(items), page, size, total, hasNext(page, size, total));
    }

    private static boolean hasNext(int page, int size, long total) {
        if (size <= 0) {
            return false;
        }
        return (long) (page + 1) * size < total;
    }
}
