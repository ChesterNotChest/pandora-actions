package com.pandora.server.schema;

import java.util.Locale;

/**
 * 三段式权限实体名：<b>前缀准则 : 中缀操作 : 后缀资源</b>。
 *
 * <p>例：{@code hie:view:task} 读作「放行自己或下级 / 查看 / 任务」。
 * 解析只在本类发生一次，判定层拿到的永远是已校验的三段，不需要再
 * 拆字符串。
 *
 * <p>解析失败一律抛 {@link IllegalArgumentException}，不返回 {@code null}、
 * 不猜默认值：配置里写错的串必须在启动自检时就把应用拦下来，而不是
 * 在运行时悄悄放行或悄悄拦截。
 */
public record PermissionEntity(Criterion criterion, Operation operation, Resource resource) {

    /** 前缀准则：怎么算放行。 */
    public enum Criterion {

        /** 完全放行，不比较范围。 */
        MNG,

        /** 放行自己或下级；无下级时退化为「只有自己」。 */
        HIE,

        /** 只放行自己相关的资源。 */
        SLF,

        /** 只放行资源本身的关联人（任务比创建者，部门与团队比负责人）。 */
        CRT,

        /** 一律拦截。 */
        STP;

        /** 按前缀字面量解析。 */
        public static Criterion ofToken(String token) {
            return switch (token.toLowerCase(Locale.ROOT)) {
                case "mng" -> MNG;
                case "hie" -> HIE;
                case "slf" -> SLF;
                case "crt" -> CRT;
                case "stp" -> STP;
                default -> throw new IllegalArgumentException("未知放行准则：" + token);
            };
        }

        /** 前缀字面量。 */
        public String token() {
            return name().toLowerCase(Locale.ROOT);
        }
    }

    /** 中缀操作：对资源做什么。 */
    public enum Operation {

        /** 查看。 */
        VIEW,

        /** 增改。 */
        EDIT;

        /** 按中缀字面量解析。 */
        public static Operation ofToken(String token) {
            return switch (token.toLowerCase(Locale.ROOT)) {
                case "view" -> VIEW;
                case "edit" -> EDIT;
                default -> throw new IllegalArgumentException("未知操作：" + token);
            };
        }

        /** 中缀字面量。 */
        public String token() {
            return name().toLowerCase(Locale.ROOT);
        }
    }

    /** 后缀资源：被操作的领域对象。 */
    public enum Resource {

        /** 用户。 */
        USER,

        /** 任务。 */
        TASK,

        /** 部门。 */
        DEPT,

        /** 团队。 */
        TEAM,

        /** 日志。 */
        JRNL,

        /** AI 分析报告。 */
        AIRP,

        /** 目标。 */
        GOAL;

        /** 按后缀字面量解析。 */
        public static Resource ofToken(String token) {
            try {
                return valueOf(token.toUpperCase(Locale.ROOT));
            } catch (IllegalArgumentException ex) {
                throw new IllegalArgumentException("未知资源：" + token);
            }
        }

        /** 后缀字面量。 */
        public String token() {
            return name().toLowerCase(Locale.ROOT);
        }
    }

    /**
     * 解析一段权限实体串。
     *
     * @param raw 形如 {@code hie:view:task} 的串
     * @throws IllegalArgumentException 段数不对或任一段不在取值集合内
     */
    public static PermissionEntity parse(String raw) {
        if (raw == null || raw.isBlank()) {
            throw new IllegalArgumentException("权限实体串为空");
        }
        String[] segments = raw.trim().split(":");
        if (segments.length != 3) {
            throw new IllegalArgumentException("权限实体串必须由三段组成：" + raw);
        }
        return new PermissionEntity(
                Criterion.ofToken(segments[0]),
                Operation.ofToken(segments[1]),
                Resource.ofToken(segments[2]));
    }

    /** 还原成数据库里存的字面量。 */
    public String value() {
        return criterion.token() + ":" + operation.token() + ":" + resource.token();
    }
}
