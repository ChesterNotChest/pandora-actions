package com.pandora.server.tests.AIReportTest;

import com.pandora.server.tests.*;

import com.pandora.server.requests.ReportContent;
import com.pandora.server.services.AIReportModule.AiSchemas;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 报告 JSON 的合同校验。
 *
 * <p>判据不过时一律抛 {@code AI_UPSTREAM_FAILED}，且<b>不修补内容</b> ——
 * 大量断言都落在这条上。
 */
class AiSchemasTest {

    private static final String VALID = """
            {"portrait":"- 认真负责\\n- 乐于协作",
             "recentAdvice":"- 保持节奏",
             "careerAdvice":"- 补足系统设计"}
            """;

    private static String json(String portrait, String recentAdvice, String careerAdvice) {
        return "{\"portrait\":\"" + portrait + "\",\"recentAdvice\":\"" + recentAdvice
                + "\",\"careerAdvice\":\"" + careerAdvice + "\"}";
    }

    private static BusinessException expectRejected(String raw) {
        return assertThrows(BusinessException.class, () -> AiSchemas.parseAndValidate(raw));
    }

    @Test
    @DisplayName("合格输出：三键取值按要点还原")
    void validOutputIsAccepted() {
        ReportContent content = AiSchemas.parseAndValidate(VALID);

        assertEquals("- 认真负责\n- 乐于协作", content.portrait());
        assertEquals("- 保持节奏", content.recentAdvice());
        assertEquals("- 补足系统设计", content.careerAdvice());
    }

    @Test
    @DisplayName("缺键：拒绝")
    void missingKeyIsRejected() {
        assertEquals("AI_UPSTREAM_FAILED",
                expectRejected(json("- a", "- b", "")).code());
    }

    @Test
    @DisplayName("集合之外的键：拒绝")
    void extraKeyIsRejected() {
        expectRejected("""
                {"portrait":"- a","recentAdvice":"- b","careerAdvice":"- c","extra":"- d"}
                """);
    }

    @Test
    @DisplayName("关键键缺失：拒绝，不补默认值")
    void missingCareerAdviceIsRejected() {
        expectRejected("{\"portrait\":\"- a\",\"recentAdvice\":\"- b\"}");
    }

    @Test
    @DisplayName("取值是 null 或空串：拒绝")
    void nullOrEmptyValueIsRejected() {
        expectRejected("{\"portrait\":null,\"recentAdvice\":\"- b\",\"careerAdvice\":\"- c\"}");
        expectRejected(json("", "- b", "- c"));
    }

    @Test
    @DisplayName("取值不是字符串：拒绝")
    void nonStringValueIsRejected() {
        expectRejected("{\"portrait\":123,\"recentAdvice\":\"- b\",\"careerAdvice\":\"- c\"}");
    }

    @Test
    @DisplayName("顶层不是对象：拒绝")
    void nonObjectRootIsRejected() {
        expectRejected("[\"- a\"]");
    }

    @Test
    @DisplayName("无法解析为 JSON：拒绝")
    void unparsableIsRejected() {
        expectRejected("portrait: - a");
        expectRejected("");
        expectRejected(null);
    }

    @Test
    @DisplayName("重复键名：判为不合格，而不是后者覆盖前者")
    void duplicateKeysAreRejected() {
        expectRejected("""
                {"portrait":"- a","portrait":"- b","recentAdvice":"- c","careerAdvice":"- d"}
                """);
    }

    @Test
    @DisplayName("要点行未以「- 」开头：拒绝")
    void bulletWithoutMarkerIsRejected() {
        expectRejected(json("这是一句话，不是要点", "- b", "- c"));
    }

    @Test
    @DisplayName("要点条数超出 1 至 6 条：拒绝")
    void tooManyBulletsIsRejected() {
        String seven = "- 一\\n- 二\\n- 三\\n- 四\\n- 五\\n- 六\\n- 七";
        expectRejected(json(seven, "- b", "- c"));
    }

    @Test
    @DisplayName("空要点：拒绝")
    void emptyBulletIsRejected() {
        expectRejected(json("- ", "- b", "- c"));
    }

    @Test
    @DisplayName("单条要点超过 80 个字符：拒绝（按 Unicode 码点计）")
    void tooLongBulletIsRejected() {
        String ok = "- " + "字".repeat(80);
        assertEquals(80, AiSchemas.parseAndValidate(json(ok, "- b", "- c")).portrait()
                .substring(2).codePointCount(0, 80));

        String tooLong = "- " + "字".repeat(81);
        expectRejected(json(tooLong, "- b", "- c"));
    }

    @Test
    @DisplayName("含 Markdown 标题或表格：拒绝")
    void markdownStructureIsRejected() {
        expectRejected(json("- ok\\n## 小标题", "- b", "- c"));
        expectRejected(json("- ok\\n| 列 | 值 |", "- b", "- c"));
    }

    @Test
    @DisplayName("套了代码块围栏：围栏是传输噪声，去掉后仍逐条过同一套校验")
    void fencedOutputIsAccepted() {
        ReportContent content = AiSchemas.parseAndValidate("""
                ```json
                {"portrait":"- a","recentAdvice":"- b","careerAdvice":"- c"}
                ```
                """);

        assertEquals("- a", content.portrait());
    }

    @Test
    @DisplayName("围栏内的内容不合格仍然拒绝：去掉围栏不是放宽判据")
    void fencedButInvalidIsRejected() {
        expectRejected("""
                ```json
                {"portrait":"a","recentAdvice":"- b","careerAdvice":"- c"}
                ```
                """);
    }

    @Test
    @DisplayName("修订只提交变更字段：省略字段逐字保留")
    void revisionKeepsOmittedFields() {
        ReportContent current = AiSchemas.parseAndValidate(VALID);

        ReportContent merged = AiSchemas.mergeRevision(current,
                "{\"recentAdvice\":\"- 调整后的建议\"}");

        assertEquals(current.portrait(), merged.portrait());
        assertEquals("- 调整后的建议", merged.recentAdvice());
        assertEquals(current.careerAdvice(), merged.careerAdvice());
    }

    @Test
    @DisplayName("修订包含未知字段：整次拒绝")
    void revisionRejectsUnknownKey() {
        ReportContent current = AiSchemas.parseAndValidate(VALID);

        expectRejectedRevision(current,
                "{\"portrait\":\"- 新画像\",\"extra\":\"- 未知\"}");
    }

    @Test
    @DisplayName("修订字段为 null、空串、纯空白或非字符串：整次拒绝")
    void revisionRejectsInvalidSubmittedValues() {
        ReportContent current = AiSchemas.parseAndValidate(VALID);

        expectRejectedRevision(current, "{\"portrait\":null}");
        expectRejectedRevision(current, "{\"portrait\":\"\"}");
        expectRejectedRevision(current, "{\"portrait\":\"   \"}");
        expectRejectedRevision(current, "{\"portrait\":123}");
    }

    @Test
    @DisplayName("空修订表示无需修改：保留三字段，仍通过全量校验")
    void revisionKeepsAllFieldsForEmptyPatch() {
        ReportContent current = AiSchemas.parseAndValidate(VALID);

        ReportContent merged = AiSchemas.mergeRevision(current, "{}");

        assertEquals(current, merged);
    }

    @Test
    @DisplayName("修订合并后的字段不合格：整次拒绝，不部分写入")
    void revisionRejectsInvalidMergedField() {
        ReportContent current = AiSchemas.parseAndValidate(VALID);

        expectRejectedRevision(current, "{\"portrait\":\"这不是要点\"}");
    }

    private static BusinessException expectRejectedRevision(ReportContent current, String patch) {
        return assertThrows(BusinessException.class,
                () -> AiSchemas.mergeRevision(current, patch));
    }

    @Test
    @DisplayName("写入的 JSON 恰好三个键，取值逐字保留")
    void serializationKeepsExactlyThreeKeys() {
        ReportContent content = new ReportContent("- 认真", "- 保持", "- 学习");
        String stored = AiSchemas.toJson(content);

        JsonNode root = JsonMapper.builder().build().readTree(stored);
        assertEquals(3, root.propertyNames().size());
        assertEquals("- 认真", AiSchemas.fromJson(stored).portrait());
    }

    @Test
    @DisplayName("存读往返不丢内容")
    void roundTripKeepsContent() {
        ReportContent original = AiSchemas.parseAndValidate(VALID);
        ReportContent restored = AiSchemas.fromJson(AiSchemas.toJson(original));

        assertEquals(original, restored);
    }

    @Test
    @DisplayName("提示词合同与 schema 都给出同一套判据")
    void promptContractMentionsTheRules() {
        assertTrue(AiSchemas.OUTPUT_CONTRACT.contains("portrait"));
        assertTrue(AiSchemas.OUTPUT_CONTRACT.contains("recentAdvice"));
        assertTrue(AiSchemas.OUTPUT_CONTRACT.contains("careerAdvice"));
        assertTrue(AiSchemas.OUTPUT_CONTRACT.contains("- "));
        assertTrue(AiSchemas.JSON_SCHEMA.contains("additionalProperties"));
        assertEquals("revise_report", AiSchemas.REVISION_TOOL_NAME);
        assertTrue(AiSchemas.REVISION_CONTRACT.contains(AiSchemas.REVISION_TOOL_NAME));
        assertTrue(AiSchemas.REVISION_TOOL_SCHEMA.contains("additionalProperties"));
        assertTrue(AiSchemas.REVISION_TOOL_SCHEMA.contains("\"minProperties\": 0"));
        assertTrue(AiSchemas.REVISION_TOOL_SCHEMA.contains("portrait"));
    }
}
