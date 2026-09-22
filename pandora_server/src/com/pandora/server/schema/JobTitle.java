package com.pandora.server.schema;

import jakarta.persistence.AttributeConverter;
import jakarta.persistence.Converter;

import java.util.List;

/**
 * 职称 —— 4 序列 × 7 层级 = 28 个名称的网格。
 *
 * <p><b>职称不参与权限判定。</b>它与 {@link Position}（职位名）是两个不同的概念：
 * 职位名决定权限，职称决定展示、组织架构排布、晋升通道排布，并作为 AI 建议的
 * 数据来源之一。见 {@code job-title} 的第一条与第六条要求。
 *
 * <p><b>本网格是一次读图转写。</b>它由需求方指定的「晋升通道」参考图转写而来，
 * 而图本身没有层级编号、也没有跨序列的对应关系 —— 序列的划分与每个名称落在
 * 第几层，都是按图的阶梯位置读出来的。若读图有偏差，以图为准改本表。
 * 见 {@code design.md} D10。
 *
 * <p>层级编号 1 至 7，数字越大级别越高。
 */
public enum JobTitle {

    // ── 管理序列 ──
    TEAM_LEADER_M1("班组长", Track.MANAGEMENT, 1),
    SEGMENT_CHIEF_M2("工段长", Track.MANAGEMENT, 2),
    DEPUTY_DIRECTOR_M3("副部长", Track.MANAGEMENT, 3),
    DIRECTOR_M4("部长", Track.MANAGEMENT, 4),
    CHIEF_DIRECTOR_M5("总监", Track.MANAGEMENT, 5),
    DEPUTY_GM_M6("副总经理", Track.MANAGEMENT, 6),
    GENERAL_MANAGER_M7("总经理", Track.MANAGEMENT, 7),

    // ── 技术序列 ──
    TECHNICIAN_T1("技术员", Track.TECHNICAL, 1),
    ASSISTANT_ENGINEER_T2("助理工程师", Track.TECHNICAL, 2),
    ENGINEER_T3("工程师", Track.TECHNICAL, 3),
    SUPERVISING_ENGINEER_T4("主管工程师", Track.TECHNICAL, 4),
    SENIOR_ENGINEER_T5("高级工程师", Track.TECHNICAL, 5),
    DEPUTY_CHIEF_ENGINEER_T6("副总工程师", Track.TECHNICAL, 6),
    CHIEF_TECHNICAL_EXPERT_T7("首席技术专家", Track.TECHNICAL, 7),

    // ── 业务序列 ──
    ASSISTANT_CLERK_B1("助理文员", Track.BUSINESS, 1),
    SALES_REP_B2("业务员", Track.BUSINESS, 2),
    BUSINESS_MANAGER_B3("业务经理", Track.BUSINESS, 3),
    SENIOR_BUSINESS_MANAGER_B4("高级业务经理", Track.BUSINESS, 4),
    BUSINESS_DIRECTOR_B5("业务总监", Track.BUSINESS, 5),
    BUSINESS_EXPERT_B6("业务专家", Track.BUSINESS, 6),
    CHIEF_BUSINESS_EXPERT_B7("首席业务专家", Track.BUSINESS, 7),

    // ── 技能序列 ──
    PRODUCTION_APPRENTICE_S1("生产学徒工", Track.SKILL, 1),
    JUNIOR_CRAFT_S2("初级技工", Track.SKILL, 2),
    INTERMEDIATE_CRAFT_S3("中级技工", Track.SKILL, 3),
    SENIOR_CRAFT_S4("高级技工", Track.SKILL, 4),
    CRAFTSMAN_S5("技师", Track.SKILL, 5),
    SENIOR_CRAFTSMAN_S6("高级技师", Track.SKILL, 6),
    CHIEF_CRAFTSMAN_S7("首席技师", Track.SKILL, 7);

    /** 序列（职业通道）。图的四条纵向通道。 */
    public enum Track {
        MANAGEMENT("管理"),
        TECHNICAL("技术"),
        BUSINESS("业务"),
        SKILL("技能");

        private final String label;

        Track(String label) {
            this.label = label;
        }

        public String label() {
            return label;
        }
    }

    private final String label;
    private final Track track;
    private final int level;

    JobTitle(String label, Track track, int level) {
        this.label = label;
        this.track = track;
        this.level = level;
    }

    /** 中文名称，也是数据库中的存储值。 */
    public String label() {
        return label;
    }

    public Track track() {
        return track;
    }

    /** 层级，1 至 7，越大越高。 */
    public int level() {
        return level;
    }

    /**
     * 两个职称是否<b>并列</b>：同一层级、不同序列。
     *
     * <p>同一个职称与自己不算并列 —— 并列描述的是两条通道之间的关系。
     */
    public boolean parallelWith(JobTitle other) {
        return this.level == other.level && this.track != other.track;
    }

    /**
     * 大小级关系。同一序列内层级高者大；跨序列比较时以层级为准，
     * 层级相同则并列（此时 {@link #greaterThan} 返回 false）。
     */
    public boolean greaterThan(JobTitle other) {
        return this.level > other.level;
    }

    public static JobTitle of(Track track, int level) {
        for (JobTitle t : values()) {
            if (t.track == track && t.level == level) {
                return t;
            }
        }
        throw new IllegalArgumentException("网格中不存在该序列与层级的组合: " + track + " " + level);
    }

    public static JobTitle of(String label) {
        for (JobTitle t : values()) {
            if (t.label.equals(label)) {
                return t;
            }
        }
        throw new IllegalArgumentException("职称网格中没有该名称: " + label);
    }

    /** 按序列与层级排列的全部职称，顺序即网格的行序（层级升序，层内按序列）。 */
    public static List<JobTitle> grid() {
        return List.of(values());
    }

    @Converter(autoApply = true)
    public static class Mapper implements AttributeConverter<JobTitle, String> {

        @Override
        public String convertToDatabaseColumn(JobTitle attribute) {
            return attribute == null ? null : attribute.label;
        }

        @Override
        public JobTitle convertToEntityAttribute(String dbData) {
            return dbData == null ? null : JobTitle.of(dbData);
        }
    }
}
