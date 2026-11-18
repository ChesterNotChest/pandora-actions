package com.pandora.server.services.holiday;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicReference;

/**
 * 中国法定节假日/调休工作日公共查询服务。
 *
 * <p>只读取注入的本地来源；不访问网络、不提供 HTTP controller、不依赖数据库。
 * 未注入来源时所有查询返回 {@link HolidayCalendarUnknownReason#NO_SOURCE}。
 *
 * <p>来源返回的数据先在内存中构造完整、不可变的 {@link HolidayCalendarSnapshot}，
 * 校验通过后才以 {@link AtomicReference} 一次性替换。主备两个来源在同一份
 * {@link State} 中原子发布；读者在一次范围查询中只会看到同一份状态，不会把
 * 刷新过程中的新旧主备混在一次结果里。刷新失败的一侧可保留上一份同源完整快照，
 * 但该保留也只在整份新状态发布时生效。
 *
 * <p>范围查询按日期选择来源：主快照可信且覆盖该日时使用主源；否则在该日备选
 * 快照可信、覆盖且未过期时使用备选；两源都不能可信回答该日时返回 UNKNOWN。
 * 同一次范围可以同时包含主源日期、备选日期和 UNKNOWN 日期。只有实际由备选回答
 * 的日期段才会形成 {@link HolidayCalendarDegradation}，并写入范围日志；双源都
 * 没有该日期时不会虚报成功降级。
 *
 * <p>单来源路径保留既有“刷新失败保留旧完整快照”的语义；主备路径每次刷新同时
 * 加载两份快照并原子发布。快照新鲜度按来源声明的 {@code observedAt} 计算，
 * 不按本地 {@code loadedAt} 刷新。任何情况下都不会按星期伪造工作日。
 */
public final class HolidayCalendarService {

    private static final Logger log = LoggerFactory.getLogger(HolidayCalendarService.class);

    /** 默认可用期限：覆盖年度数据通常一年更新一次；超过 400 天视为过期。 */
    public static final Duration DEFAULT_MAX_AGE = Duration.ofDays(400);

    private final Clock clock;
    private final Duration maxAge;
    private final AtomicReference<State> state = new AtomicReference<>(State.empty());

    /** 同一代状态、同一影响范围的降级日志只写一次；刷新换代后允许再次记录。 */
    private final AtomicReference<String> lastRangeFallbackLog = new AtomicReference<>();
    /** 单日查询与范围查询分开去重，避免内部 lookup 吞掉 API range 的影响范围日志。 */
    private final AtomicReference<String> lastLookupFallbackLog = new AtomicReference<>();

    /** 默认无来源、默认可用期限：所有日期 UNKNOWN。 */
    public HolidayCalendarService(Clock clock) {
        this(clock, (HolidayCalendarSource) null, DEFAULT_MAX_AGE);
    }

    /** 注入单一本地来源并立即尝试加载；失败时服务仍可用，查询返回 UNKNOWN。 */
    public HolidayCalendarService(Clock clock, HolidayCalendarSource source) {
        this(clock, source, DEFAULT_MAX_AGE);
    }

    /**
     * 完整构造入口：注入时钟、可选单一本地来源与快照可用期限。
     *
     * @param maxAge 非负；超过该时长视为过期。零表示加载后立即过期（用于测试/严格场景）。
     */
    public HolidayCalendarService(Clock clock,
                                  HolidayCalendarSource source,
                                  Duration maxAge) {
        this(clock, maxAge);
        if (source != null) {
            refresh(source);
        }
    }

    /** 注入主源/备选源组合并立即尝试加载两份快照。 */
    public HolidayCalendarService(Clock clock, HolidayCalendarSourcePlan plan) {
        this(clock, plan, DEFAULT_MAX_AGE);
    }

    /**
     * 完整构造入口：注入时钟、主备来源组合与快照可用期限。
     *
     * <p>两份来源在同一临界区内加载、保留或校验，然后一次性发布；不会在只更新
     * 一侧时对外暴露中间状态。
     */
    public HolidayCalendarService(Clock clock,
                                  HolidayCalendarSourcePlan plan,
                                  Duration maxAge) {
        this(clock, maxAge);
        if (plan != null) {
            refresh(plan);
        }
    }

    private HolidayCalendarService(Clock clock, Duration maxAge) {
        this.clock = Objects.requireNonNull(clock, "clock");
        this.maxAge = Objects.requireNonNull(maxAge, "maxAge");
        if (maxAge.isNegative()) {
            throw new IllegalArgumentException("maxAge 不能为负");
        }
    }

    /**
     * 加载/替换单一来源。刷新串行执行；成功时一次性替换快照，失败时保留旧快照
     * 并记录错误。该入口保留既有单源语义，不产生备选降级。
     */
    public synchronized void refresh(HolidayCalendarSource source) {
        Objects.requireNonNull(source, "source");
        State current = state.get();
        LoadedSource attempt = loadSource(source, clock.instant());
        LoadedSource primary;
        if (attempt.snapshot() != null) {
            if (!attempt.conflicts().isEmpty() && current.primary().snapshot() != null) {
                // 冲突不能覆盖旧完整快照；只把冲突日期作为查询覆盖层。
                primary = current.primary().withConflicts(attempt.conflicts(), attempt.error());
            } else {
                primary = attempt;
            }
        } else if (current.primary().snapshot() != null) {
            primary = current.primary().withError(attempt.error());
        } else {
            primary = attempt;
        }
        state.set(new State(primary, LoadedSource.absent("none"),
                current.generation() + 1));
        logConflicts(primary, LoadedSource.absent("none"), clock.instant());
    }

    /**
     * 同时加载主源和备选源并原子发布。即使主源正常也会加载备选源，因为同一次
     * 范围查询可能包含主源覆盖区间之外的日期。
     *
     * <p>加载失败的一侧不会发布部分数据；若该侧已有同源完整快照则保留，另一侧
     * 成功时仍可用于其明确覆盖且未过期的日期。两源都不可用时保持当前旧状态，
     * 并在日志中记录来源故障。
     */
    public synchronized void refresh(HolidayCalendarSourcePlan plan) {
        Objects.requireNonNull(plan, "plan");
        State current = state.get();
        Instant now = clock.instant();
        LoadedSource primary = plan.primary() == null
                ? LoadedSource.absent("none")
                : loadOrRetain(plan.primary(), current.primary(), now);
        LoadedSource fallback = plan.fallback() == null
                ? LoadedSource.absent("none")
                : loadOrRetain(plan.fallback(), current.fallback(), now);
        State next = new State(primary, fallback, current.generation() + 1);
        state.set(next);
        logRefresh(current, next, now);
    }

    /** 单日查询；默认要求快照新鲜。 */
    public HolidayCalendarLookup lookup(LocalDate date) {
        return lookup(date, HolidayCalendarStalenessPolicy.REQUIRE_FRESH);
    }

    /** 单日查询；调用方显式选择是否接受过期快照。 */
    public HolidayCalendarLookup lookup(LocalDate date,
                                        HolidayCalendarStalenessPolicy stalenessPolicy) {
        Objects.requireNonNull(date, "date");
        Objects.requireNonNull(stalenessPolicy, "stalenessPolicy");
        State current = state.get();
        Instant now = clock.instant();
        SourceView primary = view(current.primary(), now);
        SourceView fallback = view(current.fallback(), now);
        DaySelection selection = selectDay(primary, fallback, date, stalenessPolicy);
        if (selection.fromFallback()) {
            logFallbackUse(current.generation(), stalenessPolicy, primary, fallback,
                    buildDegradation(now, primary, fallback,
                            List.of(new HolidayCalendarDegradationRange(
                                    date, date.plusDays(1),
                                    selection.primaryFailure()))),
                    lastLookupFallbackLog);
        }
        return selection.lookup();
    }

    /**
     * 左闭右开范围查询 {@code [startInclusive, endExclusive)}，默认要求快照新鲜。
     * 整个范围只读取一次状态与两份元数据，因此不会混用不同代快照。
     */
    public List<HolidayCalendarLookup> range(LocalDate startInclusive, LocalDate endExclusive) {
        return rangeWithDiagnostics(startInclusive, endExclusive,
                HolidayCalendarStalenessPolicy.REQUIRE_FRESH).days();
    }

    /** 左闭右开范围查询；调用方显式选择是否接受过期快照。 */
    public List<HolidayCalendarLookup> range(LocalDate startInclusive,
                                             LocalDate endExclusive,
                                             HolidayCalendarStalenessPolicy stalenessPolicy) {
        return rangeWithDiagnostics(startInclusive, endExclusive, stalenessPolicy).days();
    }

    /** 左闭右开范围查询，同时返回同一状态下实际发生的逐日降级诊断。 */
    public HolidayCalendarRangeResult rangeWithDiagnostics(
            LocalDate startInclusive, LocalDate endExclusive) {
        return rangeWithDiagnostics(startInclusive, endExclusive,
                HolidayCalendarStalenessPolicy.REQUIRE_FRESH);
    }

    /**
     * 左闭右开范围查询，同时返回同一状态下实际发生的逐日降级诊断。
     *
     * <p>逐日结果、逐日来源元数据和降级诊断只从一份 {@link State} 读取。只有实际
     * 由备选回答的日期会形成诊断段；主源日期和双源都没有的 UNKNOWN 日期不会出现
     * 在 affectedRanges 中。
     */
    public HolidayCalendarRangeResult rangeWithDiagnostics(
            LocalDate startInclusive,
            LocalDate endExclusive,
            HolidayCalendarStalenessPolicy stalenessPolicy) {
        Objects.requireNonNull(startInclusive, "startInclusive");
        Objects.requireNonNull(endExclusive, "endExclusive");
        Objects.requireNonNull(stalenessPolicy, "stalenessPolicy");
        if (startInclusive.isAfter(endExclusive)) {
            throw new IllegalArgumentException("范围必须满足 startInclusive <= endExclusive");
        }

        State current = state.get();
        Instant now = clock.instant();
        SourceView primary = view(current.primary(), now);
        SourceView fallback = view(current.fallback(), now);
        List<HolidayCalendarLookup> results = new ArrayList<>();
        SegmentBuilder segments = new SegmentBuilder();
        for (LocalDate date = startInclusive; date.isBefore(endExclusive); date = date.plusDays(1)) {
            DaySelection selection = selectDay(primary, fallback, date, stalenessPolicy);
            results.add(selection.lookup());
            if (selection.fromFallback()) {
                segments.accept(date, selection.primaryFailure());
            } else {
                segments.gap();
            }
        }

        List<HolidayCalendarDegradationRange> affected = segments.finish();
        Optional<HolidayCalendarDegradation> degradation = Optional.empty();
        if (!affected.isEmpty()) {
            degradation = Optional.of(buildDegradation(now, primary, fallback, affected));
            logFallbackUse(current.generation(), stalenessPolicy,
                    primary, fallback, degradation.orElseThrow(), lastRangeFallbackLog);
        }
        return new HolidayCalendarRangeResult(results, degradation);
    }

    private HolidayCalendarDegradation buildDegradation(
            Instant now,
            SourceView primary,
            SourceView fallback,
            List<HolidayCalendarDegradationRange> affected) {
        HolidayCalendarSnapshot fallbackSnapshot = Objects.requireNonNull(
                fallback.snapshot(), "备选快照必须存在");
        return new HolidayCalendarDegradation(
                now,
                primary.source().sourceId(),
                fallback.source().sourceId(),
                fallbackSnapshot.observedAt(),
                fallbackSnapshot.coverage(),
                affected);
    }

    /** 当前优先快照的元数据；主源新鲜时为主源，否则优先可用的备选源。 */
    public Optional<HolidayCalendarMetadata> metadata() {
        State current = state.get();
        Instant now = clock.instant();
        Optional<HolidayCalendarMetadata> primary = metadata(current.primary(), now);
        if (primary.isPresent() && !primary.orElseThrow().stale()) {
            return primary;
        }
        Optional<HolidayCalendarMetadata> fallback = metadata(current.fallback(), now);
        if (fallback.isPresent() && !fallback.orElseThrow().stale()) {
            return fallback;
        }
        return primary.isPresent() ? primary : fallback;
    }

    /** 最近一次已发布来源的错误；主源错误优先。 */
    public Optional<HolidayCalendarError> lastError() {
        State current = state.get();
        if (current.primary().error() != null) {
            return Optional.of(current.primary().error());
        }
        return Optional.ofNullable(current.fallback().error());
    }

    private DaySelection selectDay(SourceView primary,
                                   SourceView fallback,
                                   LocalDate date,
                                   HolidayCalendarStalenessPolicy stalenessPolicy) {
        HolidayCalendarConflict primaryConflict = primary.conflict(date);
        if (primaryConflict != null) {
            return new DaySelection(
                    conflictUnknown(primary, date, primaryConflict), false, null);
        }
        if (primary.usable(date, stalenessPolicy)) {
            return new DaySelection(new HolidayCalendarLookup.Known(
                    date, primary.snapshot().day(date), primary.metadata().orElseThrow()),
                    false, null);
        }
        HolidayCalendarConflict fallbackConflict = fallback.conflict(date);
        if (fallbackConflict != null) {
            return new DaySelection(
                    conflictUnknown(fallback, date, fallbackConflict), false, null);
        }
        if (fallback.usable(date, stalenessPolicy)) {
            HolidayCalendarDegradationReason reason =
                    primaryFailure(primary, date, stalenessPolicy);
            return new DaySelection(new HolidayCalendarLookup.Known(
                    date, fallback.snapshot().day(date), fallback.metadata().orElseThrow()),
                    true, reason);
        }
        return new DaySelection(new HolidayCalendarLookup.Unknown(
                date,
                unknownReason(primary, fallback, date, stalenessPolicy),
                unknownMetadata(primary, fallback, date)),
                false, null);
    }

    private static HolidayCalendarLookup.Unknown conflictUnknown(
            SourceView view, LocalDate date, HolidayCalendarConflict conflict) {
        return new HolidayCalendarLookup.Unknown(
                date,
                HolidayCalendarUnknownReason.INVALID_DATA,
                conflictMetadata(view, conflict));
    }

    private static Optional<HolidayCalendarMetadata> conflictMetadata(
            SourceView view, HolidayCalendarConflict conflict) {
        return view.metadata().map(metadata -> new HolidayCalendarMetadata(
                metadata.sourceId(),
                metadata.version(),
                metadata.validationStatus(),
                metadata.coverage(),
                metadata.observedAt(),
                metadata.loadedAt(),
                metadata.age(),
                metadata.stale(),
                new HolidayCalendarError(
                        metadata.sourceId(),
                        HolidayCalendarErrorReason.INVALID_DATA,
                        conflict.evidence(),
                        metadata.loadedAt())));
    }

    private HolidayCalendarDegradationReason primaryFailure(SourceView primary,
                                                            LocalDate date,
                                                            HolidayCalendarStalenessPolicy policy) {
        LoadedSource source = primary.source();
        if (source.snapshot() == null) {
            if (source.error() != null) {
                return source.error().reason() == HolidayCalendarErrorReason.SOURCE_UNAVAILABLE
                        ? HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE
                        : HolidayCalendarDegradationReason.INVALID_DATA;
            }
            return HolidayCalendarDegradationReason.NO_PRIMARY_SOURCE;
        }
        HolidayCalendarMetadata metadata = primary.metadata().orElseThrow();
        if (metadata.stale() && policy == HolidayCalendarStalenessPolicy.REQUIRE_FRESH) {
            return HolidayCalendarDegradationReason.STALE_SNAPSHOT;
        }
        return HolidayCalendarDegradationReason.NO_COVERAGE;
    }

    private HolidayCalendarUnknownReason unknownReason(SourceView primary,
                                                       SourceView fallback,
                                                       LocalDate date,
                                                       HolidayCalendarStalenessPolicy policy) {
        if (primary.snapshot() == null && fallback.snapshot() == null) {
            if (primary.source().error() != null) {
                return mapError(primary.source().error());
            }
            if (fallback.source().error() != null) {
                return mapError(fallback.source().error());
            }
            return HolidayCalendarUnknownReason.NO_SOURCE;
        }
        if (coversButStale(primary, date, policy)) {
            return HolidayCalendarUnknownReason.STALE_SNAPSHOT;
        }
        if (coversButStale(fallback, date, policy)) {
            return HolidayCalendarUnknownReason.STALE_SNAPSHOT;
        }

        LocalDate earliest = earliestStart(primary, fallback);
        LocalDate latest = latestEnd(primary, fallback);
        if (date.isBefore(earliest)) {
            return HolidayCalendarUnknownReason.BEFORE_COVERAGE;
        }
        if (!date.isBefore(latest)) {
            return HolidayCalendarUnknownReason.AFTER_COVERAGE;
        }
        return HolidayCalendarUnknownReason.NO_COVERAGE;
    }

    private static boolean coversButStale(SourceView view,
                                          LocalDate date,
                                          HolidayCalendarStalenessPolicy policy) {
        if (view.snapshot() == null || !view.snapshot().coverage().covers(date)) {
            return false;
        }
        return policy == HolidayCalendarStalenessPolicy.REQUIRE_FRESH
                && view.metadata().orElseThrow().stale();
    }

    private static LocalDate earliestStart(SourceView primary, SourceView fallback) {
        LocalDate start = null;
        if (primary.snapshot() != null) {
            start = primary.snapshot().coverage().startInclusive();
        }
        if (fallback.snapshot() != null) {
            LocalDate candidate = fallback.snapshot().coverage().startInclusive();
            start = start == null || candidate.isBefore(start) ? candidate : start;
        }
        return Objects.requireNonNull(start, "至少一个快照存在");
    }

    private static LocalDate latestEnd(SourceView primary, SourceView fallback) {
        LocalDate end = null;
        if (primary.snapshot() != null) {
            end = primary.snapshot().coverage().endExclusive();
        }
        if (fallback.snapshot() != null) {
            LocalDate candidate = fallback.snapshot().coverage().endExclusive();
            end = end == null || candidate.isAfter(end) ? candidate : end;
        }
        return Objects.requireNonNull(end, "至少一个快照存在");
    }

    private static Optional<HolidayCalendarMetadata> unknownMetadata(
            SourceView primary, SourceView fallback, LocalDate date) {
        if (primary.snapshot() != null && primary.snapshot().coverage().covers(date)) {
            return primary.metadata();
        }
        if (fallback.snapshot() != null && fallback.snapshot().coverage().covers(date)) {
            return fallback.metadata();
        }
        return primary.metadata().isPresent() ? primary.metadata() : fallback.metadata();
    }

    private static HolidayCalendarUnknownReason mapError(HolidayCalendarError error) {
        return error.reason() == HolidayCalendarErrorReason.SOURCE_UNAVAILABLE
                ? HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE
                : HolidayCalendarUnknownReason.INVALID_DATA;
    }

    private SourceView view(LoadedSource source, Instant now) {
        return new SourceView(source, metadata(source, now));
    }

    private Optional<HolidayCalendarMetadata> metadata(LoadedSource source, Instant now) {
        HolidayCalendarSnapshot snapshot = source.snapshot();
        if (snapshot == null) {
            return Optional.empty();
        }
        Duration age = Duration.between(snapshot.observedAt(), now);
        boolean stale;
        if (age.isNegative()) {
            // 时钟回拨到 observedAt 之前：无法安全判断新鲜度，按过期处理。
            age = Duration.ZERO;
            stale = true;
        } else {
            stale = age.compareTo(maxAge) > 0;
        }
        return Optional.of(new HolidayCalendarMetadata(
                snapshot.sourceId(),
                snapshot.version(),
                source.conflicts().isEmpty()
                        ? HolidayCalendarValidationStatus.VALIDATED
                        : HolidayCalendarValidationStatus.PARTIAL,
                snapshot.coverage(),
                snapshot.observedAt(),
                snapshot.loadedAt(),
                age,
                stale,
                source.error()));
    }

    private LoadedSource loadOrRetain(HolidayCalendarSource source,
                                      LoadedSource previous,
                                      Instant now) {
        LoadedSource attempt = loadSource(source, now);
        if (attempt.snapshot() != null) {
            if (!attempt.conflicts().isEmpty() && previous.snapshot() != null) {
                // 冲突不能覆盖旧完整快照；只把冲突日期作为查询覆盖层。
                return previous.withConflicts(attempt.conflicts(), attempt.error());
            }
            return attempt;
        }
        if (previous.snapshot() != null
                && !"none".equals(previous.sourceId())
                && previous.sourceId().equals(attempt.sourceId())) {
            // 刷新失败不能用“没有快照”覆盖上一份完整快照；错误仍会通过 lastError/
            // 元数据和日志暴露，查询继续按快照覆盖与新鲜度决定是否可用。
            return previous.withError(attempt.error());
        }
        return attempt;
    }

    private LoadedSource loadSource(HolidayCalendarSource source, Instant loadedAt) {
        String sourceId = safeSourceId(source);
        try {
            HolidayCalendarSourceLoad loaded = source.loadWithConflicts();
            if (loaded == null || loaded.data() == null) {
                throw new HolidayCalendarDataException("来源返回空数据");
            }
            HolidayCalendarSnapshot snapshot = HolidayCalendarSnapshot.from(
                    sourceId, loaded.data(), loadedAt);
            return LoadedSource.success(sourceId, snapshot, loaded.conflicts());
        } catch (HolidayCalendarSourceException ex) {
            return LoadedSource.failure(sourceId,
                    HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, ex.getMessage(), loadedAt);
        } catch (HolidayCalendarDataException ex) {
            return LoadedSource.failure(sourceId,
                    HolidayCalendarUnknownReason.INVALID_DATA, ex.getMessage(), loadedAt);
        } catch (IllegalArgumentException | NullPointerException ex) {
            return LoadedSource.failure(sourceId,
                    HolidayCalendarUnknownReason.INVALID_DATA, ex.getMessage(), loadedAt);
        } catch (RuntimeException ex) {
            return LoadedSource.failure(sourceId,
                    HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE, "来源加载失败", loadedAt);
        }
    }

    private boolean isFresh(HolidayCalendarSnapshot snapshot, Instant now) {
        if (snapshot == null) {
            return false;
        }
        Duration age = Duration.between(snapshot.observedAt(), now);
        return !age.isNegative() && age.compareTo(maxAge) <= 0;
    }

    private static void logConflicts(LoadedSource primary,
                                     LoadedSource fallback,
                                     Instant now) {
        if (!primary.conflicts().isEmpty() || !fallback.conflicts().isEmpty()) {
            log.warn("节假日日历冲突日期保留为 UNKNOWN: primary={} primaryConflicts={} "
                            + "fallback={} fallbackConflicts={} at={}",
                    primary.sourceId(), primary.conflicts().keySet(),
                    fallback.sourceId(), fallback.conflicts().keySet(), now);
        }
    }

    private void logRefresh(State previous, State next, Instant now) {
        LoadedSource primary = next.primary();
        LoadedSource fallback = next.fallback();
        logConflicts(primary, fallback, now);
        boolean previousPrimaryUsable = isFresh(previous.primary().snapshot(), now);
        boolean primaryUsable = isFresh(primary.snapshot(), now);
        boolean fallbackUsable = isFresh(fallback.snapshot(), now);
        boolean fallbackConfigured = !"none".equals(fallback.sourceId())
                || fallback.snapshot() != null || fallback.error() != null;

        if (primaryUsable && !previousPrimaryUsable
                && (previous.primary().snapshot() != null
                        || previous.primary().error() != null
                        || !"none".equals(previous.primary().sourceId()))) {
            log.info("节假日日历主源恢复可用: primary={} observedAt={} at={}",
                    primary.sourceId(), primary.snapshot().observedAt(), now);
        }

        if (!primaryUsable && !fallbackUsable) {
            if (fallbackConfigured) {
                log.error("节假日日历主备来源均无可用快照: primary={} primaryState={} "
                                + "fallback={} fallbackState={} at={}",
                        primary.sourceId(), sourceState(primary, now),
                        fallback.sourceId(), sourceState(fallback, now), now);
            } else {
                log.warn("节假日日历主源不可用且未配置备选源: primary={} primaryState={} at={}",
                        primary.sourceId(), sourceState(primary, now), now);
            }
            return;
        }

        if (!primaryUsable) {
            log.warn("节假日日历主源当前不可用，将按日期使用备选源: primary={} primaryState={} "
                            + "fallback={} fallbackState={} at={}",
                    primary.sourceId(), sourceState(primary, now),
                    fallback.sourceId(), sourceState(fallback, now), now);
            return;
        }

        if (fallbackConfigured && !fallbackUsable) {
            log.warn("节假日日历备选源当前不可用，主源覆盖外日期将保持 UNKNOWN: "
                            + "fallback={} fallbackState={} primary={} at={}",
                    fallback.sourceId(), sourceState(fallback, now), primary.sourceId(), now);
            return;
        }

        if (primary.error() != null || (fallbackConfigured && fallback.error() != null)) {
            log.warn("节假日日历来源刷新失败，继续使用可用完整快照: primary={} primaryState={} "
                            + "fallback={} fallbackState={} at={}",
                    primary.sourceId(), sourceState(primary, now),
                    fallback.sourceId(), sourceState(fallback, now), now);
        }
    }

    private String sourceState(LoadedSource source, Instant now) {
        if (!source.conflicts().isEmpty()) {
            return "CONFLICT:" + source.conflicts().keySet();
        }
        if (source.error() != null) {
            String retained = source.snapshot() == null
                    ? ""
                    : " (retainedSnapshot," + (isFresh(source.snapshot(), now)
                            ? "FRESH" : "STALE") + ")";
            return "REFRESH_FAILED:" + source.error().reason() + ": " + source.error().message()
                    + retained;
        }
        if (source.snapshot() == null) {
            return HolidayCalendarUnknownReason.NO_SOURCE.name();
        }
        if (!isFresh(source.snapshot(), now)) {
            return HolidayCalendarUnknownReason.STALE_SNAPSHOT
                    + ": observedAt=" + source.snapshot().observedAt();
        }
        return "FRESH";
    }

    private void logFallbackUse(long generation,
                                HolidayCalendarStalenessPolicy policy,
                                SourceView primary,
                                SourceView fallback,
                                HolidayCalendarDegradation degradation,
                                AtomicReference<String> dedupe) {
        List<HolidayCalendarDegradationRange> sourceFallbackRanges =
                sourceFallbackRanges(primary, fallback, policy);
        String signature = generation + "|" + policy + "|" + sourceFallbackRanges;
        String previous = dedupe.getAndSet(signature);
        if (signature.equals(previous)) {
            return;
        }
        log.warn("节假日日历范围使用备选源: primary={} fallback={} fallbackObservedAt={} "
                        + "affectedRanges={} sourceFallbackRanges={} at={}",
                degradation.primarySourceId(), degradation.fallbackSourceId(),
                degradation.fallbackObservedAt(), degradation.affectedRanges(),
                sourceFallbackRanges, degradation.at());
    }

    /**
     * 计算当前状态下备选源会接管的源级日期段，与本次请求范围无关。
     *
     * <p>用于范围日志去重：同一天源级影响段内的逐日/子范围请求只写一次日志；
     * API diagnostics 仍只包含当次请求实际命中的日期段。
     */
    private List<HolidayCalendarDegradationRange> sourceFallbackRanges(
            SourceView primary,
            SourceView fallback,
            HolidayCalendarStalenessPolicy policy) {
        if (!usableAnywhere(fallback, policy)) {
            return List.of();
        }
        HolidayCalendarCoverage fallbackCoverage = fallback.snapshot().coverage();
        if (!usableAnywhere(primary, policy)) {
            return List.of(new HolidayCalendarDegradationRange(
                    fallbackCoverage.startInclusive(),
                    fallbackCoverage.endExclusive(),
                    primaryFailureAnywhere(primary, policy)));
        }

        HolidayCalendarCoverage primaryCoverage = primary.snapshot().coverage();
        List<HolidayCalendarDegradationRange> ranges = new ArrayList<>();
        if (fallbackCoverage.startInclusive().isBefore(primaryCoverage.startInclusive())) {
            LocalDate end = fallbackCoverage.endExclusive()
                    .isBefore(primaryCoverage.startInclusive())
                    ? fallbackCoverage.endExclusive()
                    : primaryCoverage.startInclusive();
            ranges.add(new HolidayCalendarDegradationRange(
                    fallbackCoverage.startInclusive(), end,
                    HolidayCalendarDegradationReason.NO_COVERAGE));
        }
        if (fallbackCoverage.endExclusive().isAfter(primaryCoverage.endExclusive())) {
            LocalDate start = fallbackCoverage.startInclusive()
                    .isAfter(primaryCoverage.endExclusive())
                    ? fallbackCoverage.startInclusive()
                    : primaryCoverage.endExclusive();
            ranges.add(new HolidayCalendarDegradationRange(
                    start, fallbackCoverage.endExclusive(),
                    HolidayCalendarDegradationReason.NO_COVERAGE));
        }
        return List.copyOf(ranges);
    }

    private static boolean usableAnywhere(SourceView view,
                                          HolidayCalendarStalenessPolicy policy) {
        if (view.snapshot() == null) {
            return false;
        }
        return policy == HolidayCalendarStalenessPolicy.ALLOW_STALE
                || !view.metadata().orElseThrow().stale();
    }

    private HolidayCalendarDegradationReason primaryFailureAnywhere(
            SourceView primary, HolidayCalendarStalenessPolicy policy) {
        LoadedSource source = primary.source();
        if (source.snapshot() == null) {
            if (source.error() != null) {
                return source.error().reason() == HolidayCalendarErrorReason.SOURCE_UNAVAILABLE
                        ? HolidayCalendarDegradationReason.SOURCE_UNAVAILABLE
                        : HolidayCalendarDegradationReason.INVALID_DATA;
            }
            return HolidayCalendarDegradationReason.NO_PRIMARY_SOURCE;
        }
        if (primary.metadata().orElseThrow().stale()
                && policy == HolidayCalendarStalenessPolicy.REQUIRE_FRESH) {
            return HolidayCalendarDegradationReason.STALE_SNAPSHOT;
        }
        return HolidayCalendarDegradationReason.NO_COVERAGE;
    }

    private static String safeSourceId(HolidayCalendarSource source) {
        try {
            String sourceId = source.sourceId();
            if (sourceId == null || sourceId.isBlank()) {
                return "unknown";
            }
            return sourceId.strip();
        } catch (RuntimeException ex) {
            return "unknown";
        }
    }

    private static String safeMessage(HolidayCalendarUnknownReason reason, String message) {
        if (message != null && !message.isBlank()) {
            return message.strip();
        }
        return reason == HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE
                ? "来源不可用"
                : "来源数据非法";
    }

    private record LoadedSource(String sourceId,
                                HolidayCalendarSnapshot snapshot,
                                Map<LocalDate, HolidayCalendarConflict> conflicts,
                                HolidayCalendarError error,
                                HolidayCalendarUnknownReason failureReason) {

        static LoadedSource success(String sourceId, HolidayCalendarSnapshot snapshot) {
            return success(sourceId, snapshot, List.of());
        }

        static LoadedSource success(String sourceId,
                                    HolidayCalendarSnapshot snapshot,
                                    List<HolidayCalendarConflict> conflicts) {
            Map<LocalDate, HolidayCalendarConflict> byDate = new LinkedHashMap<>();
            for (HolidayCalendarConflict conflict : conflicts) {
                byDate.put(conflict.date(), conflict);
            }
            HolidayCalendarError error = null;
            if (!byDate.isEmpty()) {
                String evidence = byDate.values().stream()
                        .map(conflict -> conflict.date() + " " + conflict.evidence())
                        .reduce((left, right) -> left + "; " + right)
                        .orElse("存在冲突日期");
                error = new HolidayCalendarError(sourceId,
                        HolidayCalendarErrorReason.INVALID_DATA,
                        evidence, snapshot.loadedAt());
            }
            return new LoadedSource(sourceId, snapshot, Map.copyOf(byDate), error, null);
        }

        static LoadedSource failure(String sourceId,
                                    HolidayCalendarUnknownReason reason,
                                    String message,
                                    Instant at) {
            HolidayCalendarErrorReason errorReason =
                    reason == HolidayCalendarUnknownReason.SOURCE_UNAVAILABLE
                            ? HolidayCalendarErrorReason.SOURCE_UNAVAILABLE
                            : HolidayCalendarErrorReason.INVALID_DATA;
            return new LoadedSource(sourceId, null, Map.of(),
                    new HolidayCalendarError(sourceId, errorReason,
                            safeMessage(reason, message), at),
                    reason);
        }

        static LoadedSource absent(String sourceId) {
            return new LoadedSource(sourceId, null, Map.of(), null,
                    HolidayCalendarUnknownReason.NO_SOURCE);
        }

        LoadedSource withConflicts(Map<LocalDate, HolidayCalendarConflict> conflicts,
                                   HolidayCalendarError error) {
            return new LoadedSource(sourceId, snapshot, Map.copyOf(conflicts), error,
                    failureReason);
        }

        LoadedSource withError(HolidayCalendarError error) {
            return new LoadedSource(sourceId, snapshot, conflicts, error, failureReason);
        }
    }

    private record SourceView(LoadedSource source,
                              Optional<HolidayCalendarMetadata> metadata) {

        HolidayCalendarSnapshot snapshot() {
            return source.snapshot();
        }

        HolidayCalendarConflict conflict(LocalDate date) {
            return source.conflicts().get(date);
        }

        boolean usable(LocalDate date, HolidayCalendarStalenessPolicy policy) {
            HolidayCalendarSnapshot snapshot = source.snapshot();
            if (snapshot == null || !snapshot.coverage().covers(date)) {
                return false;
            }
            return policy == HolidayCalendarStalenessPolicy.ALLOW_STALE
                    || !metadata.orElseThrow().stale();
        }
    }

    private record DaySelection(HolidayCalendarLookup lookup,
                                boolean fromFallback,
                                HolidayCalendarDegradationReason primaryFailure) {

        DaySelection {
            Objects.requireNonNull(lookup, "lookup");
            if (fromFallback && primaryFailure == null) {
                throw new IllegalArgumentException("备选日期必须带主源失败原因");
            }
            if (!fromFallback && primaryFailure != null) {
                throw new IllegalArgumentException("非备选日期不能带降级原因");
            }
        }
    }

    private static final class SegmentBuilder {
        private final List<HolidayCalendarDegradationRange> ranges = new ArrayList<>();
        private LocalDate start;
        private LocalDate end;
        private HolidayCalendarDegradationReason reason;

        void accept(LocalDate date, HolidayCalendarDegradationReason dateReason) {
            if (start == null) {
                start = date;
                end = date.plusDays(1);
                reason = dateReason;
                return;
            }
            if (date.equals(end) && dateReason == reason) {
                end = date.plusDays(1);
                return;
            }
            flush();
            start = date;
            end = date.plusDays(1);
            reason = dateReason;
        }

        void gap() {
            flush();
        }

        List<HolidayCalendarDegradationRange> finish() {
            flush();
            return List.copyOf(ranges);
        }

        private void flush() {
            if (start != null) {
                ranges.add(new HolidayCalendarDegradationRange(start, end, reason));
                start = null;
                end = null;
                reason = null;
            }
        }
    }

    private record State(LoadedSource primary,
                         LoadedSource fallback,
                         long generation) {

        static State empty() {
            return new State(LoadedSource.absent("none"),
                    LoadedSource.absent("none"), 0);
        }
    }
}
