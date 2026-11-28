package com.pandora.server.requests;

import com.pandora.server.services.AIReportModule.AiSchemas;
/**
 * 报告内容的三个板块。
 *
 * <p>对应报告 JSON 的固定键集合，键名逐字一致：
 *
 * <table border="1">
 *   <caption>固定键与板块</caption>
 *   <tr><th>键</th><th>板块</th><th>Java 字段</th></tr>
 *   <tr><td>{@code portrait}</td><td>个人画像</td><td>{@link #portrait()}</td></tr>
 *   <tr><td>{@code recentAdvice}</td><td>近期建议</td><td>{@link #recentAdvice()}</td></tr>
 *   <tr><td>{@code careerAdvice}</td><td>职业规划建议</td><td>{@link #careerAdvice()}</td></tr>
 * </table>
 *
 * <p>三个取值都是「按要点组织的纯文本」：1 至 6 条要点，每条独占一行并以
 * {@code - } 开头，条目内不换行；单条不超过 80 个字符，单字段不超过 500
 * 个字符。校验见 {@code AiSchemas}，本记录<b>只承载已经校验通过的内容</b>。
 *
 * <p>没有第四个字段：模型没返回的键不会在这里被补齐，写入时也不会新增。
 *
 * @param portrait     个人画像
 * @param recentAdvice 近期建议
 * @param careerAdvice 职业规划建议
 */
public record ReportContent(
        String portrait,
        String recentAdvice,
        String careerAdvice
) {
}
