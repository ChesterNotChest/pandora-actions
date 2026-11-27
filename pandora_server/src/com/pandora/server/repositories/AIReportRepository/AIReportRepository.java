package com.pandora.server.repositories.AIReportRepository;


import com.pandora.server.schema.AIReport;
import com.pandora.server.schema.AccountStatus;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import com.pandora.server.repositories.shared.LogicalRepository;

/**
 * 报告表的数据访问。以「持有者 + 报告日期」唯一检索。
 *
 * <h2>写入为什么只有一条语句</h2>
 *
 * <p>唯一键 {@code uk(holder_id, report_date)} 保证「一天一份」，但它只挡重复
 * 行，<b>不挡「旧结果覆盖新结果」</b>：两次生成并发完成时，先落库的可能是
 * 先发起的那次。规格要求提交报告前核验输入仍是当前已保存原文，因此写入
 * 与核验必须是<b>同一条语句</b> —— 分成「先查再写」，两步之间就有窗口。
 *
 * <p>{@link #writeIfSourceCurrent} 把核验放进 {@code INSERT ... SELECT ...
 * WHERE}：日志表里那一行的内容一旦变了，这条语句影响 0 行，报告保持不动。
 */
public interface AIReportRepository extends LogicalRepository<AIReport, Long> {

    /**
     * 按持有者与日期取仍启用的报告。
     *
     * <p>逻辑停用的报告不参与读取，也不作为已有内容参与修订；这与全局
     * 逻辑删除约定一致。更新路径会把再次生成的报告重新置为 {@code ENABLED}。
     *
     * @param holderId   被分析用户
     * @param reportDate 报告日期
     */
    default Optional<AIReport> findByHolderIdAndReportDate(Long holderId, LocalDate reportDate) {
        return findByHolderIdAndReportDateAndStatus(holderId, reportDate, AccountStatus.ENABLED);
    }

    /** 按持有者、日期与状态取报告。 */
    Optional<AIReport> findByHolderIdAndReportDateAndStatus(
            Long holderId, LocalDate reportDate, AccountStatus status);

    /**
     * 取某持有者仍启用的全部报告，按日期倒序。
     *
     * @param holderId 被分析用户
     */
    default List<AIReport> findByHolderIdOrderByReportDateDesc(Long holderId) {
        return findByHolderIdAndStatusOrderByReportDateDesc(holderId, AccountStatus.ENABLED);
    }

    /** 取某持有者指定状态的全部报告，按日期倒序。 */
    List<AIReport> findByHolderIdAndStatusOrderByReportDateDesc(Long holderId, AccountStatus status);

    /** 取某持有者最近一次仍启用的成功报告，用于给出「报告日期」。 */
    default Optional<AIReport> findFirstByHolderIdOrderByReportDateDesc(Long holderId) {
        return findFirstByHolderIdAndStatusOrderByReportDateDesc(holderId, AccountStatus.ENABLED);
    }

    /** 取某持有者指定状态最近一次成功报告。 */
    Optional<AIReport> findFirstByHolderIdAndStatusOrderByReportDateDesc(
            Long holderId, AccountStatus status);

    /**
     * 当前原文仍是已保存内容时，写入（或整体替换）该人该日的报告。
     *
     * <p>新增与更新走同一条语句：没有报告行时插入，有则整体替换，主键与
     * 持有者保持不变。并发插入由唯一键收敛，后到者转为更新。
     *
     * @param holderId      被分析用户
     * @param reportDate    报告日期
     * @param reportContent 已通过固定键校验的 JSON
     * @param sourceDigest  被分析原文的摘要，用于回答「这份报告由哪版原文生成」
     * @param journalId     日志行标识
     * @param journalContent 生成时使用的原文；与库中当前内容不一致即视为过时
     * @return 影响行数；{@code 0} 表示输入已被新原文取代，本次结果不得写入
     */
    // 原生语句绕过了 Hibernate，清空持久化上下文，避免随后的读取拿到旧实体。
    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query(value = "insert into ai_report "
            + "(holder_id, report_date, report_content, source_digest, status, created_at, updated_at) "
            + "select :holderId, :reportDate, :reportContent, :sourceDigest, 'ENABLED', now(3), now(3) "
            // 逐字节比较：库的排序规则是 utf8mb4_unicode_ci，直接用 `=` 会忽略大小写、
            // 重音与尾随空格 —— 那时「只改了大小写」的旧结果会被当成当前原文写回去。
            + "from journal j where j.id = :journalId and j.content = cast(:journalContent as binary) "
            + "on duplicate key update "
            + "report_content = values(report_content), source_digest = values(source_digest), "
            + "status = 'ENABLED', updated_at = now(3)", nativeQuery = true)
    int writeIfSourceCurrent(@Param("holderId") Long holderId,
            @Param("reportDate") LocalDate reportDate,
            @Param("reportContent") String reportContent,
            @Param("sourceDigest") String sourceDigest,
            @Param("journalId") long journalId,
            @Param("journalContent") String journalContent);
}
