package com.pandora.server.services.EmployeeContractModule;

import com.pandora.server.requests.EmployeeContractDtos;
import com.pandora.server.services.shared.ApiErrors;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ai.OpenAiCompatibleModelClient;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.pdmodel.PDDocument;
import org.apache.pdfbox.pdmodel.common.PDRectangle;
import org.apache.pdfbox.rendering.ImageType;
import org.apache.pdfbox.rendering.PDFRenderer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import tools.jackson.core.StreamReadFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.regex.Pattern;

/**
 * 劳动合同 PDF 页图到六字段候选值的识别编排。
 *
 * <p>只读取、不落库；统一绝对 deadline 覆盖 PDF 逐页渲染、JPEG 编码与单次模型调用，
 * 模型复用现有 pandora.ai.* 配置与 AI_MODEL。整体 JSON 不可解析才失败，单字段无效置 null。
 */
@Component
public class EmployeeContractRecognition {

    private static final Logger log = LoggerFactory.getLogger(EmployeeContractRecognition.class);

    private static final JsonMapper MAPPER = JsonMapper.builder()
            .enable(StreamReadFeature.STRICT_DUPLICATE_DETECTION)
            .build();

    private static final Pattern DATE_PATTERN = Pattern.compile("^\\d{4}-\\d{2}-\\d{2}$");

    private static final float RENDER_DPI = 150f;
    private static final int MAX_IMAGE_LONG_EDGE = 2000;

    static final String SYSTEM_PROMPT = """
            你负责从劳动合同 PDF 页图中提取候选字段。
            只输出一个 JSON 对象，且只包含以下六个键：idCard、name、phone、startsOn、endsOn、salary。
            缺失、不确定或无法确认的字段输出 null，不要猜测，不要编造。
            startsOn、endsOn 使用 yyyy-MM-dd；salary 使用人民币月薪两位小数十进制字符串。
            不要输出解释、Markdown 代码块或其它任何键。
            """;

    static final String JSON_SCHEMA = """
            {
              "type": "object",
              "properties": {
                "idCard": {"type": ["string", "null"]},
                "name": {"type": ["string", "null"]},
                "phone": {"type": ["string", "null"]},
                "startsOn": {"type": ["string", "null"]},
                "endsOn": {"type": ["string", "null"]},
                "salary": {"type": ["string", "null"]}
              },
              "required": ["idCard", "name", "phone", "startsOn", "endsOn", "salary"],
              "additionalProperties": false
            }
            """;

    private final OpenAiCompatibleModelClient model;
    private final Clock clock;

    public EmployeeContractRecognition(OpenAiCompatibleModelClient model, Clock clock) {
        this.model = model;
        this.clock = clock;
    }

    public EmployeeContractDtos.Recognition recognize(byte[] pdfBytes, Instant deadline) {
        long started = System.nanoTime();
        try {
            if (pdfBytes == null || pdfBytes.length == 0 || deadline == null) {
                throw ApiErrors.upstreamFailed("合同识别失败");
            }
            requireRemaining(deadline);
            List<String> pageImages = renderPageImages(pdfBytes, deadline);
            Duration remaining = requireRemaining(deadline);
            String userPrompt = "请按页序阅读上述合同图片，提取劳动者信息、合同起止日期和月薪，返回六字段 JSON。";
            String raw = model.completeJsonWithImages(SYSTEM_PROMPT, userPrompt, pageImages,
                    "employee_contract_recognition", JSON_SCHEMA, remaining);
            EmployeeContractDtos.Recognition result = parse(raw);
            log.info("contract_recognition outcome=SUCCEEDED durationMs={} pages={}",
                    (System.nanoTime() - started) / 1_000_000, pageImages.size());
            return result;
        } catch (BusinessException ex) {
            log.warn("contract_recognition outcome=FAILED reason={} durationMs={}",
                    ex.code(), (System.nanoTime() - started) / 1_000_000);
            if ("AI_UPSTREAM_FAILED".equals(ex.code())) {
                throw ex;
            }
            throw ApiErrors.upstreamFailed("合同识别失败");
        } catch (Exception | LinkageError ex) {
            log.warn("contract_recognition outcome=FAILED reason=INTERNAL durationMs={}",
                    (System.nanoTime() - started) / 1_000_000);
            throw ApiErrors.upstreamFailed("合同识别失败");
        }
    }

    private List<String> renderPageImages(byte[] pdfBytes, Instant deadline) throws IOException {
        try (PDDocument document = Loader.loadPDF(pdfBytes)) {
            int pageCount = document.getNumberOfPages();
            if (pageCount <= 0) {
                throw ApiErrors.upstreamFailed("合同识别失败");
            }
            PDFRenderer renderer = new PDFRenderer(document);
            List<String> pageImages = new ArrayList<>(pageCount);
            for (int pageIndex = 0; pageIndex < pageCount; pageIndex++) {
                requireRemaining(deadline);
                PDRectangle crop = document.getPage(pageIndex).getCropBox();
                float scale = renderScale(crop);
                BufferedImage image = renderer.renderImage(pageIndex, scale, ImageType.RGB);
                try {
                    requireRemaining(deadline);
                    ByteArrayOutputStream jpeg = new ByteArrayOutputStream();
                    if (!ImageIO.write(image, "jpeg", jpeg)) {
                        throw ApiErrors.upstreamFailed("合同页图编码失败");
                    }
                    pageImages.add("data:image/jpeg;base64,"
                            + Base64.getEncoder().encodeToString(jpeg.toByteArray()));
                } finally {
                    image.flush();
                }
            }
            return pageImages;
        }
    }

    /** 旋转不改变长边长度。渲染前确定缩放比例，避免分配超大位图。 */
    private static float renderScale(PDRectangle crop) {
        float width = crop.getWidth();
        float height = crop.getHeight();
        if (!Float.isFinite(width) || !Float.isFinite(height) || width <= 0 || height <= 0) {
            throw ApiErrors.upstreamFailed("合同页面尺寸无效");
        }
        return Math.min(RENDER_DPI / 72f, MAX_IMAGE_LONG_EDGE / Math.max(width, height));
    }

    private Duration requireRemaining(Instant deadline) {
        Duration remaining = Duration.between(clock.instant(), deadline);
        if (remaining.isZero() || remaining.isNegative()) {
            throw ApiErrors.upstreamFailed("合同识别超时");
        }
        return remaining;
    }

    private static EmployeeContractDtos.Recognition parse(String raw) {
        if (raw == null || raw.isBlank()) {
            throw ApiErrors.upstreamFailed("合同识别结果无法解析");
        }
        JsonNode root;
        try {
            root = MAPPER.readTree(raw);
        } catch (RuntimeException ex) {
            throw ApiErrors.upstreamFailed("合同识别结果无法解析");
        }
        if (root == null || !root.isObject()) {
            throw ApiErrors.upstreamFailed("合同识别结果无法解析");
        }
        return new EmployeeContractDtos.Recognition(
                textField(root, "idCard"),
                textField(root, "name"),
                textField(root, "phone"),
                dateField(root, "startsOn"),
                dateField(root, "endsOn"),
                salaryField(root, "salary"));
    }

    private static String textField(JsonNode root, String key) {
        JsonNode node = root.get(key);
        if (node == null || node.isNull() || !node.isString()) {
            return null;
        }
        String value = node.asText().trim();
        return value.isEmpty() ? null : value;
    }

    private static LocalDate dateField(JsonNode root, String key) {
        String raw = textField(root, key);
        if (raw == null || !DATE_PATTERN.matcher(raw).matches()) {
            return null;
        }
        try {
            return LocalDate.parse(raw);
        } catch (DateTimeParseException ex) {
            return null;
        }
    }

    private static String salaryField(JsonNode root, String key) {
        JsonNode node = root.get(key);
        if (node == null || node.isNull() || !node.isString()) {
            return null;
        }
        String raw = node.asText().trim();
        if (raw.isEmpty()) {
            return null;
        }
        try {
            return EmployeeContractOperations.normalizeSalary(raw, "salary")
                    .setScale(2, java.math.RoundingMode.UNNECESSARY)
                    .toPlainString();
        } catch (BusinessException ex) {
            return null;
        }
    }
}
