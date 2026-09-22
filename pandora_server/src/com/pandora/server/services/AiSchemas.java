package com.pandora.server.services;

import java.util.Set;

/**
 * AI 输出的<b>固定键集合</b>。
 *
 * <p>{@code ai-insight} 要求「键 SHALL 取自一个固定集合，SHALL NOT 由模型自由
 * 发明」。集合内容规格未列举，本类给出取值 —— 见仓库根 {@code QUESTIONS.md}
 * 的 Q-43。内容的取值可以尽量丰富，但<b>键不能超纲</b>：解析后逐键校验，
 * 出现集合之外的键即判为不合格响应。
 *
 * <p>三个用途各有一套集合：
 *
 * <table border="1">
 *   <caption>固定键集合</caption>
 *   <tr><th>用途</th><th>键</th></tr>
 *   <tr><td>拆解（新建）</td><td>{@code entries[]}，每项 {@code taskId} + {@code content}</td></tr>
 *   <tr><td>拆解（编辑）</td><td>{@code add[]} / {@code update[]} / {@code delete[]}</td></tr>
 *   <tr><td>分析报告</td><td>{@code portrait} / {@code recentAdvice} / {@code careerAdvice}</td></tr>
 * </table>
 */
public final class AiSchemas {

    private AiSchemas() {
    }

    // ── 拆解：新建时的「插入」形态 ────────────────────────────────
    public static final String KEY_ENTRIES = "entries";
    public static final String KEY_TASK_ID = "taskId";
    public static final String KEY_CONTENT = "content";

    public static final Set<String> INSERT_TOP_LEVEL_KEYS = Set.of(KEY_ENTRIES);
    public static final Set<String> INSERT_ENTRY_KEYS = Set.of(KEY_TASK_ID, KEY_CONTENT);

    // ── 拆解：编辑时的「批量修改」形态 ────────────────────────────
    public static final String KEY_ADD = "add";
    public static final String KEY_UPDATE = "update";
    public static final String KEY_DELETE = "delete";
    public static final String KEY_ENTRY_ID = "entryId";

    public static final Set<String> MODIFY_TOP_LEVEL_KEYS = Set.of(KEY_ADD, KEY_UPDATE, KEY_DELETE);
    public static final Set<String> MODIFY_ADD_ENTRY_KEYS = Set.of(KEY_TASK_ID, KEY_CONTENT);
    public static final Set<String> MODIFY_UPDATE_ENTRY_KEYS = Set.of(KEY_ENTRY_ID, KEY_TASK_ID, KEY_CONTENT);
    public static final Set<String> MODIFY_DELETE_ENTRY_KEYS = Set.of(KEY_ENTRY_ID);

    // ── 分析报告 ──────────────────────────────────────────────────
    public static final String KEY_PORTRAIT = "portrait";
    public static final String KEY_RECENT_ADVICE = "recentAdvice";
    public static final String KEY_CAREER_ADVICE = "careerAdvice";

    public static final Set<String> REPORT_KEYS =
            Set.of(KEY_PORTRAIT, KEY_RECENT_ADVICE, KEY_CAREER_ADVICE);
}
