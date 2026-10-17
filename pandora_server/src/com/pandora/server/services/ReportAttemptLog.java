package com.pandora.server.services;

import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;

/**
 * 每个「持有者 + 日期」最近一次生成尝试的结局。
 *
 * <h2>为什么需要它</h2>
 *
 * <p>报告表只留成功的结果 —— 不合格的输出不落库。于是读取时会出现一个
 * 说不清的场景：<b>当天已有旧报告，而最近一次生成失败了</b>。只看报告表，
 * 这跟「今天生成成功、只是内容旧」长得一模一样。
 *
 * <p>规格要求两者可区分，且旧报告不能被标成本次结果。故这里单独记一份
 * 「最近一次尝试怎么了」，读取时随报告一起给出。
 *
 * <h2>进程内存储的代价</h2>
 *
 * <p>重启后「上一次失败」这条记录会丢，读取会退化成「有报告 + 无尝试记录」。
 * 这是一处已知限制，登记在仓库根 QUESTIONS.md 的 H-3：彻底解决要么给报告表
 * 加一列失败标记，要么把尝试单独建表，两者都要动设计文档定下的列集。
 */
@Component
public class ReportAttemptLog {

    private final ConcurrentMap<String, GenerationAttempt> attempts = new ConcurrentHashMap<>();

    /**
     * 记一次尝试。
     *
     * @param holderId 被分析用户
     * @param date     报告日期
     * @param attempt  结局
     */
    public void record(Long holderId, LocalDate date, GenerationAttempt attempt) {
        if (holderId == null || date == null || attempt == null) {
            return;
        }
        attempts.put(key(holderId, date), attempt);
    }

    /**
     * 取最近一次尝试。
     *
     * @param holderId 被分析用户
     * @param date     报告日期
     */
    public Optional<GenerationAttempt> last(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        return Optional.ofNullable(attempts.get(key(holderId, date)));
    }

    private static String key(Long holderId, LocalDate date) {
        return holderId + "@" + date;
    }
}
