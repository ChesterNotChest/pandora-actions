package com.pandora.server.services;

import java.time.LocalDate;

/**
 * 日志原文保存成功的跨模块事件。报告生成的触发点。
 *
 * <h2>为什么用事件而不是让日志模块直接调服务</h2>
 *
 * <p>规格把时序定得很死：<b>原文事务提交成功后</b>才触发，原文保存失败不触发，
 * 报告失败不回滚原文。用 {@code AFTER_COMMIT} 的事件监听，这三条由框架保证 ——
 * 否则日志模块每次保存都要自己记得「先提交、再调用、失败不要回滚」，写漏一处
 * 就会在原文没存住的时候把报告生成了。
 *
 * <p>事件由<b>日志模块</b>在保存成功（含当天改写）后发布，报告模块接收。
 * 两份规格因此不需要互相 import。
 *
 * @param holderId       被分析用户，即日志的创建人
 * @param reportDate     业务日期（服务端时区），即日志的 journal_date
 * @param journalContent 已保存的日志原文，逐字，不经过任何改写
 * @param sourceVersion  输入的版本号，用于挡住过时的生成结果。
 *                       取日志记录本次保存后的 {@code updated_at} 毫秒值即可 ——
 *                       它的单调性正好表达「这是第几版原文」
 */
public record JournalContentSavedEvent(
        Long holderId,
        LocalDate reportDate,
        String journalContent,
        long sourceVersion
) {
}
