package com.pandora.server.services.holiday;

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
import java.util.HashSet;
import java.util.List;
import java.util.Set;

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
        HolidayCalendarSourceLoad loaded = loadWithConflicts();
        if (!loaded.conflicts().isEmpty()) {
            // 四字段接口无法携带冲突证据；直接调用会静默把冲突日当普通日。
            throw new HolidayCalendarDataException(
                    "节假日快照包含冲突，必须使用 loadWithConflicts");
        }
        return loaded.data();
    }

    @Override
    public HolidayCalendarSourceLoad loadWithConflicts() {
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
            List<HolidayCalendarConflict> conflicts = parseConflicts(root.get("conflicts"), interval);
            Set<LocalDate> conflictDates = new HashSet<>();
            for (HolidayCalendarConflict conflict : conflicts) {
                conflictDates.add(conflict.date());
            }
            List<HolidayCalendarEntry> parsed = new ArrayList<>();
            for (JsonNode entry : entries) {
                if (!entry.isObject()) {
                    throw new HolidayCalendarDataException("节假日日期项不是对象");
                }
                LocalDate date = LocalDate.parse(requiredText(entry, "date"));
                if (conflictDates.contains(date)) {
                    continue; // 冲突日期只以证据形式保留，不进入可发布日类型。
                }
                HolidayCalendarDayType type = HolidayCalendarDayType.valueOf(requiredText(entry, "type"));
                JsonNode nameNode = entry.get("name");
                String name = nameNode == null || nameNode.isNull() ? null : requiredText(entry, "name");
                parsed.add(new HolidayCalendarEntry(date, type, name));
            }
            return new HolidayCalendarSourceLoad(
                    new HolidayCalendarSourceData(version, interval, parsed, verifiedAt),
                    conflicts);
        } catch (IOException ex) {
            throw new HolidayCalendarSourceException("本地节假日快照无法读取", ex);
        } catch (HolidayCalendarDataException ex) {
            throw ex;
        } catch (RuntimeException ex) {
            throw new HolidayCalendarDataException("本地节假日快照格式无效", ex);
        }
    }

    private static List<HolidayCalendarConflict> parseConflicts(
            JsonNode node, HolidayCalendarCoverage coverage) {
        if (node == null || node.isNull()) {
            return List.of();
        }
        if (!node.isArray()) {
            throw new HolidayCalendarDataException("节假日快照 conflicts 不是数组");
        }
        List<HolidayCalendarConflict> conflicts = new ArrayList<>();
        for (JsonNode item : node) {
            if (!item.isObject()) {
                throw new HolidayCalendarDataException("节假日冲突项不是对象");
            }
            LocalDate date = LocalDate.parse(requiredText(item, "date"));
            if (!coverage.covers(date)) {
                throw new HolidayCalendarDataException("冲突日期超出覆盖区间: " + date);
            }
            HolidayCalendarEntry existing = new HolidayCalendarEntry(
                    date,
                    HolidayCalendarDayType.valueOf(requiredText(item, "existingType")),
                    optionalText(item, "existingName"));
            HolidayCalendarEntry candidate = new HolidayCalendarEntry(
                    date,
                    HolidayCalendarDayType.valueOf(requiredText(item, "candidateType")),
                    optionalText(item, "candidateName"));
            conflicts.add(new HolidayCalendarConflict(
                    date, existing, candidate, requiredText(item, "evidence")));
        }
        return List.copyOf(conflicts);
    }

    private static String optionalText(JsonNode node, String key) {
        JsonNode value = node.get(key);
        if (value == null || value.isNull()) {
            return null;
        }
        if (!value.isString()) {
            throw new HolidayCalendarDataException("节假日快照字段不是字符串: " + key);
        }
        String text = value.asText().strip();
        return text.isEmpty() ? null : text;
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
