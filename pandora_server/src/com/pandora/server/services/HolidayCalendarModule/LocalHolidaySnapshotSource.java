package com.pandora.server.services.HolidayCalendarModule;


import org.springframework.core.io.ClassPathResource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/** 从本地快照读取统一日历数据；不支持网络地址。 */
public final class LocalHolidaySnapshotSource implements HolidayCalendarSource {
    private static final int MAX_BYTES = 1_048_576;
    private final String location;
    private final String sourceId;
    private final JsonMapper mapper = new JsonMapper();

    public LocalHolidaySnapshotSource(String location) {
        this(location, "local-snapshot");
    }

    public LocalHolidaySnapshotSource(String location, String sourceId) {
        if (location == null || location.isBlank()) {
            throw new IllegalArgumentException("节假日快照路径不能为空");
        }
        if (sourceId == null || sourceId.isBlank()) {
            throw new IllegalArgumentException("节假日来源标识不能为空");
        }
        this.location = location.strip();
        this.sourceId = sourceId.strip();
    }

    @Override
    public String sourceId() {
        return sourceId;
    }

    @Override
    public HolidayCalendarSourceData load() {
        try (InputStream input = openLocal()) {
            byte[] bytes = input.readNBytes(MAX_BYTES + 1);
            if (bytes.length > MAX_BYTES) {
                throw new HolidayCalendarDataException("节假日快照超过大小上限");
            }
            JsonNode root = mapper.readTree(bytes);
            if (root == null || !root.isObject()) {
                throw new HolidayCalendarDataException("节假日快照不是对象");
            }
            JsonNode coverage = root.get("coverage");
            JsonNode entries = root.get("entries");
            if (coverage == null || !coverage.isObject() || entries == null || !entries.isArray()) {
                throw new HolidayCalendarDataException("节假日快照缺少覆盖范围或日期列表");
            }
            String version = requiredText(root, "version");
            Instant verifiedAt = Instant.parse(requiredText(root, "verifiedAt"));
            HolidayCalendarCoverage interval = new HolidayCalendarCoverage(
                    LocalDate.parse(requiredText(coverage, "startInclusive")),
                    LocalDate.parse(requiredText(coverage, "endExclusive")));
            List<HolidayCalendarEntry> parsed = new ArrayList<>();
            for (JsonNode entry : entries) {
                if (!entry.isObject()) {
                    throw new HolidayCalendarDataException("节假日日期项不是对象");
                }
                LocalDate date = LocalDate.parse(requiredText(entry, "date"));
                HolidayCalendarDayType type = HolidayCalendarDayType.valueOf(requiredText(entry, "type"));
                JsonNode nameNode = entry.get("name");
                String name = nameNode == null || nameNode.isNull() ? null : requiredText(entry, "name");
                parsed.add(new HolidayCalendarEntry(date, type, name));
            }
            return new HolidayCalendarSourceData(version, interval, parsed, verifiedAt);
        } catch (IOException ex) {
            throw new HolidayCalendarSourceException("本地节假日快照无法读取", ex);
        } catch (HolidayCalendarDataException ex) {
            throw ex;
        } catch (RuntimeException ex) {
            throw new HolidayCalendarDataException("本地节假日快照格式无效", ex);
        }
    }

    private InputStream openLocal() throws IOException {
        if (location.startsWith("classpath:")) {
            return new ClassPathResource(location.substring("classpath:".length())).getInputStream();
        }
        if (location.contains("://")) {
            throw new HolidayCalendarDataException("节假日快照不允许使用网络地址");
        }
        return Files.newInputStream(Path.of(location));
    }

    private static String requiredText(JsonNode node, String key) {
        JsonNode value = node.get(key);
        if (value == null || !value.isString() || value.asText().isBlank()) {
            throw new HolidayCalendarDataException("节假日快照缺少字段: " + key);
        }
        return value.asText();
    }
}
