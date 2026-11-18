package com.pandora.server.services.holiday;

/**
 * 可注入的本地节假日来源。
 *
 * <p>实现只能读取本地资源、内存或已挂载文件，<b>不得访问公网</b>，也不得提供
 * HTTP controller。来源可以在加载失败时抛出 {@link HolidayCalendarSourceException}，
 * 在数据非法时抛出 {@link HolidayCalendarDataException}；服务会保留错误原因，
 * 并在没有可用快照时返回 UNKNOWN，而不是伪造工作日。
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

    /**
     * 加载数据及可选的逐日冲突证据。
     *
     * <p>默认实现保持既有四字段来源兼容；能识别冲突的本地来源应覆盖本方法，
     * 让服务在查询时把冲突日期标为 UNKNOWN，而不是整份丢弃或覆盖旧快照。
     */
    default HolidayCalendarSourceLoad loadWithConflicts() {
        return new HolidayCalendarSourceLoad(load(), java.util.List.of());
    }
}
