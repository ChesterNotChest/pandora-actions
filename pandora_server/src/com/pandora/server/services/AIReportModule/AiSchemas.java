package com.pandora.server.services.AIReportModule;

import com.pandora.server.services.*;

import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.requests.ReportContent;
import tools.jackson.core.StreamReadFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * 报告 JSON 的合同：键集合、类型、非空、要点结构与长度。
 *
 * <h2>判据只有这一份</h2>
 *
 * <p>不管请求外部模型时用 JSON Schema 模式还是 JSON Object 模式，服务端
 * 写入前的校验都是这里的同一套判据。各平台对 schema 关键字的支持范围并不
 * 一致，所以「该长什么样」既在提示词里逐字给出，也在这里逐条校验 ——
 * 指望供应商替我们守合同，等于把合同交给了别人。
 *
 * <h2>不合格就是不写入</h2>
 *
 * <p>校验不过时抛 {@code AI_UPSTREAM_FAILED}，不修补内容、不补默认值、
 * 不取部分字段。半个报告比没有报告更误导人。
 */
public final class AiSchemas {

    private AiSchemas() {
        // 合同集合，不实例化。
    }

    /** 顶层固定键，逐字一致且恰好三个。 */
    public static final List<String> KEYS = List.of("portrait", "recentAdvice", "careerAdvice");

    /** 每个键允许的要点条数下界。 */
    public static final int MIN_BULLETS = 1;

    /** 每个键允许的要点条数上界。 */
    public static final int MAX_BULLETS = 6;

    /** 单条要点的长度上界，按 Unicode 码点计。 */
    public static final int MAX_BULLET_CODE_POINTS = 80;

    /** 单个字段取值的长度上界，按 Unicode 码点计。 */
    public static final int MAX_FIELD_CODE_POINTS = 500;

    /** 要点行前缀。 */
    private static final String BULLET_PREFIX = "- ";

    /** 要点行里不允许出现的 Markdown 结构。 */
    private static final Pattern FORBIDDEN_MARKERS = Pattern.compile("^\\s*(#{1,6}\\s|```|\\|)");

    /**
     * 解析器。
     *
     * <p>打开<b>重复键检测</b>：默认行为是「后者覆盖前者」并悄悄放行，而
     * 同一个对象里出现两个同名键本身就该判不合格 —— 覆盖之后没人知道到底
     * 采信了哪一个。
     */
    private static final JsonMapper MAPPER = JsonMapper.builder()
            .enable(StreamReadFeature.STRICT_DUPLICATE_DETECTION)
            .build();

    /**
     * 提示词里逐字给出的输出合同。
     *
     * <p>与下面的校验同源：改这里必须同时改校验，故两者紧挨着放。
     */
    public static final String OUTPUT_CONTRACT = """
            只输出一个 JSON 对象，顶层恰好包含且仅包含以下三个键，键名逐字一致：
            - "portrait"：个人画像
            - "recentAdvice"：近期建议
            - "careerAdvice"：职业规划建议

            三个键的取值都是字符串，都不能为空。每个取值的写法：
            - 由 %d 至 %d 条要点组成，每条要点独占一行，以 "%s" 开头；
            - 要点内部不换行；
            - 单条要点不超过 %d 个字符，整个字段不超过 %d 个字符；
            - 不使用 Markdown 标题、代码块或表格。
            不要输出这三个键以外的任何键，不要输出解释性文字或代码块围栏。
            """.formatted(MIN_BULLETS, MAX_BULLETS, BULLET_PREFIX,
            MAX_BULLET_CODE_POINTS, MAX_FIELD_CODE_POINTS);

    /** 已有报告内容时唯一允许调用的修订工具名。 */
    public static final String REVISION_TOOL_NAME = "revise_report";

    /** 修订工具的说明，供模型理解「只提交要改的完整字段」。 */
    public static final String REVISION_TOOL_DESCRIPTION =
            "重新核验已有报告全部三个字段，以最新正文而非旧报告为事实依据。"
                    + "撤回失效或无依据的归因，尤其区分团队成果与本人动作；相关职业建议也必须同步纠正。"
                    + "只提交需修改字段的完整文本，省略表示已核验且仍有依据。"
                    + "仅全部核验后均无需修改时可提交空对象 {}。每次只调用一次。";

    /** 修订工具的参数 schema：三键任意子集，空对象允许，未知键由服务端再拒绝。 */
    public static final String REVISION_TOOL_SCHEMA = """
            {
              "type": "object",
              "minProperties": 0,
              "additionalProperties": false,
              "properties": {
                "portrait": {"type": "string", "description": "重新核验画像，删除不再成立的个人归因；材料不足时明确不足", "minLength": 1, "maxLength": %d},
                "recentAdvice": {"type": "string", "description": "依据最新正文给出建议，区分事实与建议，不无依据判断比例高低", "minLength": 1, "maxLength": %d},
                "careerAdvice": {"type": "string", "description": "复核职业建议的事实前提，旧个人贡献被更正时同步改写", "minLength": 1, "maxLength": %d}
              }
            }
            """.formatted(MAX_FIELD_CODE_POINTS, MAX_FIELD_CODE_POINTS, MAX_FIELD_CODE_POINTS);

    /** 修订模式的提示词合同；与首次生成的完整 JSON 合同分开。 */
    public static final String REVISION_CONTRACT = """
            报告已经存在。你只能调用一次 %s 工具提交本次需要修改的字段：
            - 必须复核全部三个字段的事实前提，而不是只追加新信息；旧报告不是事实来源；
            - 最新正文更正或删去旧事实时，撤回所有相关归因和建议，不能因省略字段而保留错误；
            - 团队/他人的成果不等于本人完成；日志短或只有引用时，不凭空推断稳定人格或个人业绩；
            - 区分明确事实、未知内容与建议；没有目标、样本量、截止时间时，不评价回收比例高低；
            - 只提交 "portrait"、"recentAdvice"、"careerAdvice" 中需要修改的键；
            - 省略的键保留既有报告原值；
            - 没有需要修改时可提交空对象 {}，表示保留全部字段；
            - 每个提交的键必须是完整的新文本，不是差异补丁；
            - 字段格式与首次生成相同：由 %d 至 %d 条要点组成，每条独占一行并以 "%s" 开头，
              单条要点不超过 %d 个字符，整个字段不超过 %d 个字符，不使用 Markdown 标题、代码块或表格；
            - 不要输出普通 JSON 文本，不要调用其它工具，不要连续调用多个工具，不要发起第二轮。
            """.formatted(REVISION_TOOL_NAME, MIN_BULLETS, MAX_BULLETS, BULLET_PREFIX,
            MAX_BULLET_CODE_POINTS, MAX_FIELD_CODE_POINTS);

    /**
     * JSON Schema 模式使用的 schema 文本。
     *
     * <p>仅在部署配置选择 {@code json_schema} 模式时随请求发出；
     * 不论是否发出，写入前的校验仍以本类为准。
     */
    public static final String JSON_SCHEMA = """
            {
              "type": "object",
              "additionalProperties": false,
              "required": ["portrait", "recentAdvice", "careerAdvice"],
              "properties": {
                "portrait": {"type": "string", "minLength": 1, "maxLength": %d},
                "recentAdvice": {"type": "string", "minLength": 1, "maxLength": %d},
                "careerAdvice": {"type": "string", "minLength": 1, "maxLength": %d}
              }
            }
            """.formatted(MAX_FIELD_CODE_POINTS, MAX_FIELD_CODE_POINTS, MAX_FIELD_CODE_POINTS);

    /**
     * 校验模型返回并转成三板块内容。
     *
     * @param raw 模型返回的原始文本
     * @return 已校验通过的内容
     * @throws BusinessException {@code AI_UPSTREAM_FAILED}，任何一条判据不过
     */
    public static ReportContent parseAndValidate(String raw) {
        if (raw == null || raw.isBlank()) {
            throw fail("模型返回为空");
        }

        JsonNode root;
        try {
            root = MAPPER.readTree(stripFence(raw));
        } catch (RuntimeException ex) {
            throw fail("模型返回无法解析为 JSON");
        }
        if (root == null || !root.isObject()) {
            throw fail("模型返回的顶层不是 JSON 对象");
        }

        List<String> present = new ArrayList<>();
        Iterator<String> names = root.propertyNames().iterator();
        while (names.hasNext()) {
            present.add(names.next());
        }
        if (present.size() != KEYS.size() || !present.containsAll(KEYS)) {
            throw fail("模型返回的键不是固定集合");
        }

        String portrait = requirePoints(root, "portrait");
        String recentAdvice = requirePoints(root, "recentAdvice");
        String careerAdvice = requirePoints(root, "careerAdvice");
        return new ReportContent(portrait, recentAdvice, careerAdvice);
    }

    /**
     * 把修订工具提交的字段合并进既有报告，再按完整三字段判据统一校验。
     *
     * <p>省略字段保留既有值；提交字段必须是完整的新文本，不是差异补丁。
     * 空对象表示无需修改，保留既有三字段。未知键、`null`、空串、纯空白与
     * 非字符串一律拒绝，不写入部分字段，也不以既有值掩盖无效提交。
     *
     * @param current         既有报告内容
     * @param rawArguments    修订工具的参数 JSON
     * @return 合并并校验通过的完整内容
     * @throws BusinessException {@code AI_UPSTREAM_FAILED}，任何一条判据不过
     */
    public static ReportContent mergeRevision(ReportContent current, String rawArguments) {
        if (current == null) {
            throw fail("没有已有报告可供修订");
        }
        if (rawArguments == null || rawArguments.isBlank()) {
            throw fail("修订参数为空");
        }

        JsonNode root;
        try {
            root = MAPPER.readTree(stripFence(rawArguments));
        } catch (RuntimeException ex) {
            throw fail("修订参数无法解析为 JSON");
        }
        if (root == null || !root.isObject()) {
            throw fail("修订参数的顶层不是 JSON 对象");
        }

        List<String> submitted = new ArrayList<>();
        Iterator<String> names = root.propertyNames().iterator();
        while (names.hasNext()) {
            submitted.add(names.next());
        }

        Map<String, String> merged = new LinkedHashMap<>();
        merged.put("portrait", current.portrait());
        merged.put("recentAdvice", current.recentAdvice());
        merged.put("careerAdvice", current.careerAdvice());
        for (String key : submitted) {
            if (!KEYS.contains(key)) {
                throw fail("修订包含固定集合之外的键");
            }
            JsonNode node = root.get(key);
            if (node == null || node.isNull() || !node.isString()) {
                throw fail("修订字段 " + key + " 缺失或不是字符串");
            }
            String value = node.asString();
            if (value == null || value.isBlank()) {
                throw fail("修订字段 " + key + " 的取值为空");
            }
            merged.put(key, value);
        }

        try {
            return parseAndValidate(MAPPER.writeValueAsString(merged));
        } catch (RuntimeException ex) {
            if (ex instanceof BusinessException business) {
                throw business;
            }
            throw fail("修订合并后的报告无法序列化");
        }
    }

    /**
     * 把已校验的内容序列化成写入用的 JSON。
     *
     * <p>只含三个键，取值逐字保留模型返回的内容 —— 不补齐、不改写、不新增。
     */
    public static String toJson(ReportContent content) {
        return MAPPER.writeValueAsString(content);
    }

    /** 仅在 mergeRevision 验证通过后调用，与验证复用同一围栏解码规则。 */
    static List<String> submittedRevisionFields(String arguments) {
        JsonNode root = MAPPER.readTree(stripFence(arguments));
        return KEYS.stream().filter(root::has).toList();
    }

    /** 把存储里的 JSON 还原成三板块内容。 */
    public static ReportContent fromJson(String storedJson) {
        if (storedJson == null || storedJson.isBlank()) {
            return null;
        }
        try {
            JsonNode root = MAPPER.readTree(storedJson);
            return new ReportContent(
                    root.path("portrait").asString(""),
                    root.path("recentAdvice").asString(""),
                    root.path("careerAdvice").asString(""));
        } catch (RuntimeException ex) {
            throw ApiErrors.internalError("报告内容无法读取");
        }
    }

    private static String requirePoints(JsonNode root, String key) {
        JsonNode node = root.get(key);
        if (node == null || node.isNull() || !node.isString()) {
            throw fail("键 " + key + " 缺失或不是字符串");
        }
        String value = node.asString();
        if (value == null || value.isBlank()) {
            throw fail("键 " + key + " 的取值为空");
        }
        if (codePoints(value) > MAX_FIELD_CODE_POINTS) {
            throw fail("键 " + key + " 的取值超过 " + MAX_FIELD_CODE_POINTS + " 个字符");
        }

        String[] lines = value.split("\r?\n", -1);
        List<String> bullets = new ArrayList<>();
        for (String line : lines) {
            String trimmed = line.strip();
            if (trimmed.isEmpty()) {
                continue;
            }
            if (!trimmed.startsWith(BULLET_PREFIX)) {
                throw fail("键 " + key + " 的要点行未以 \"" + BULLET_PREFIX + "\" 开头");
            }
            if (FORBIDDEN_MARKERS.matcher(trimmed).find()) {
                throw fail("键 " + key + " 的取值含 Markdown 结构");
            }
            String bullet = trimmed.substring(BULLET_PREFIX.length()).strip();
            if (bullet.isEmpty()) {
                throw fail("键 " + key + " 存在空要点");
            }
            if (codePoints(bullet) > MAX_BULLET_CODE_POINTS) {
                throw fail("键 " + key + " 的单条要点超过 " + MAX_BULLET_CODE_POINTS + " 个字符");
            }
            bullets.add(bullet);
        }
        if (bullets.size() < MIN_BULLETS || bullets.size() > MAX_BULLETS) {
            throw fail("键 " + key + " 的要点条数不在 " + MIN_BULLETS + " 至 " + MAX_BULLETS + " 之间");
        }
        return String.join("\n", bullets.stream().map(bullet -> BULLET_PREFIX + bullet).toList());
    }

    /**
     * 去掉模型偶尔套上的代码块围栏。
     *
     * <p>这不算放宽判据：围栏是传输噪声，去掉后内容仍要逐条过同一套校验。
     */
    private static String stripFence(String raw) {
        String text = raw.strip();
        if (text.startsWith("```")) {
            int firstLineEnd = text.indexOf('\n');
            if (firstLineEnd > 0) {
                text = text.substring(firstLineEnd + 1);
            }
            if (text.endsWith("```")) {
                text = text.substring(0, text.length() - 3);
            }
        }
        return text.strip();
    }

    private static long codePoints(String value) {
        return value.codePointCount(0, value.length());
    }

    private static BusinessException fail(String reason) {
        return ApiErrors.upstreamFailed("分析服务返回的内容不符合约定：" + reason);
    }
}
