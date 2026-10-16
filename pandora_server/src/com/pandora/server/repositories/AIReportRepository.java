package com.pandora.server.repositories;

import com.pandora.server.schema.AIReport;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

/**
 * 报告表的数据访问。以「持有者 + 报告日期」唯一检索。
 *
 * <p>唯一键 {@code uk(holder_id, report_date)} 是「一天一份」的落点：
 * 并发生成时，先到的落库，后到的按更新路径处理，因此无论并发几次，
 * 存储里最多一份 —— 见 {@code InsightService} 的写入顺序。
 */
public interface AIReportRepository extends LogicalRepository<AIReport, Long> {

    /**
     * 按持有者与日期取报告。
     *
     * @param holderId   被分析用户
     * @param reportDate 报告日期
     */
    Optional<AIReport> findByHolderIdAndReportDate(Long holderId, LocalDate reportDate);

    /**
     * 取某持有者的全部报告，按日期倒序。
     *
     * @param holderId 被分析用户
     */
    List<AIReport> findByHolderIdOrderByReportDateDesc(Long holderId);

    /** 取某持有者最近一次成功生成的报告，用于给出「报告日期」。 */
    Optional<AIReport> findFirstByHolderIdOrderByReportDateDesc(Long holderId);
}
