package com.pandora.server.services.HolidayCalendarModule;


/**
 * 可注入的节假日来源统一端口。
 *
 * <p>实现可以读取本地快照，也可以在后台刷新时按年度通过注入的 HTTP 传输访问
 * 第三方；不得提供 HTTP controller，也不得在查询路径中访问网络。来源可以在加载
 * 失败时抛出 {@link HolidayCalendarSourceException}，在数据非法时抛出
 * {@link HolidayCalendarDataException}；服务会保留错误原因，并在没有可用快照时
 * 返回 UNKNOWN，而不是伪造工作日。
 *
 * <p>取得/核验时间必须与数据一起放在 {@link HolidayCalendarSourceData#observedAt()}
 * 中返回。服务不单独调用来源读取时间，避免数据与时间来自不同文件版本。
 * 同一个来源 bean 可能被多个 service 并发调用，实现应线程安全，且每次
 * {@link #load()} 返回独立、不可变的数据。
 */
@FunctionalInterface
public interface HolidayCalendarSource {

    /** 来源标识；默认 unknown，便于匿名测试来源。 */
    default String sourceId() {
        return "unknown";
    }

    /**
     * 读取一份完整数据，包含取得/核验时间。返回 null、抛出异常或数据校验失败
     * 都不会发布部分快照。
     */
    HolidayCalendarSourceData load();
}
