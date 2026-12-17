package com.pandora.server.services.shared;

import com.pandora.server.services.*;

/**
 * 分页参数的口径，只写一份。
 *
 * <p>页码从 0 起、每页上限 100。上限存在的理由不是性能调优，而是让「一页取全表」
 * 这种请求不可能发出去；页码从 0 起是 {@code standard--api-read-pattern} 下本仓库
 * 已采用的口径（见 {@code QUESTIONS.md} Q-108）。
 *
 * <p>多个模块各写一份校验时，最容易漂移的是上限值：一个模块放宽到 500，
 * 客户端就会以为所有集合都允许 500。故 100 只在这里定义。
 */
public final class Paging {

    /** 一页最多取回的条数。 */
    public static final int MAX_PAGE_SIZE = 100;

    private Paging() {
    }

    /**
     * 校验分页参数，失败归入 {@code VALIDATION_FAILED} 并指明字段。
     */
    public static void requireValid(int page, int size) {
        if (page < 0) {
            throw ApiException.validation("page", "页码不能为负");
        }
        if (size < 1 || size > MAX_PAGE_SIZE) {
            throw ApiException.validation("size", "每页条数须在 1 到 " + MAX_PAGE_SIZE + " 之间");
        }
    }

    /** 长整型分页偏移，避免 int 乘法溢出。 */
    public static long offset(int page, int size) {
        return (long) page * size;
    }

    /** 偏移是否超出 JPA 整型 firstResult 可表示范围。 */
    public static boolean beyondIntOffset(long offset) {
        return offset > Integer.MAX_VALUE;
    }

    /**
     * 校验分页参数并拒绝无法用整型偏移表示的组合，失败归入
     * {@code VALIDATION_FAILED} 并指明 {@code page}。
     */
    public static void requireSafeOffset(int page, int size) {
        // 偏移溢出优先归到 page 字段：page=size=Integer.MAX_VALUE 时
        // size 虽超上限，但场景要求 error.fields.page 而不是 fields.size。
        if (page >= 0 && size >= 1 && beyondIntOffset(offset(page, size))) {
            throw ApiException.validation("page", "分页偏移超出可表示范围");
        }
        requireValid(page, size);
    }
}
