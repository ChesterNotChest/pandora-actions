package com.pandora.server.schema;

/**
 * 权限实体 —— 由<b>前缀、中缀、后缀</b>三段构成的一条权限，形如 {@code hie:edit:task}。
 *
 * <p>三段分别表示放行准则、操作类别、作用资源。这个命名法本就是为了让一条权限
 * 能被<b>一行记录</b>表示，从而让权限配置可以存成「职位名 — 权限实体名」的
 * 对应关系，而不是散落在代码里的分支。见 {@code access-control} 与 {@code design.md} D2。
 *
 * <p>这是一个值对象：相等性由三段共同决定，故用 record。
 */
public record PermissionEntity(
        PermissionPrefix prefix,
        PermissionOp op,
        PermissionResource resource
) {

    /** 放行准则 —— 前缀。 */
    public enum PermissionPrefix {

        /** 完全放行。 */
        MNG("mng"),

        /** 自己或下级相关。资源本身以「创建者」关联，或经「任务—用户关系」关联。 */
        HIE("hie"),

        /** 自己相关。含多对多关联与资源本身关联人。 */
        SLF("slf"),

        /** 仅创建者。经关联关系产生的关联人不被放行。 */
        CRT("crt"),

        /** 拦截。不因该用户与资源的关系而放行。 */
        STP("stp");

        private final String code;

        PermissionPrefix(String code) {
            this.code = code;
        }

        public String code() {
            return code;
        }

        public static PermissionPrefix of(String code) {
            for (PermissionPrefix p : values()) {
                if (p.code.equals(code)) {
                    return p;
                }
            }
            throw new IllegalArgumentException("未知放行准则: " + code);
        }
    }

    /** 操作类别 —— 中缀。只有查看与增改两种。 */
    public enum PermissionOp {

        /** 查看。 */
        VIEW("view"),

        /** 增改。覆盖新增与修改，且删除是逻辑删除。 */
        EDIT("edit");

        private final String code;

        PermissionOp(String code) {
            this.code = code;
        }

        public String code() {
            return code;
        }

        public static PermissionOp of(String code) {
            for (PermissionOp o : values()) {
                if (o.code.equals(code)) {
                    return o;
                }
            }
            throw new IllegalArgumentException("未知操作类别: " + code);
        }
    }

    /** 作用资源 —— 后缀。覆盖七类资源。 */
    public enum PermissionResource {

        USER("user", "用户"),
        TASK("task", "任务"),
        DEPT("dept", "部门"),
        TEAM("team", "团队"),
        JRNL("jrnl", "日志"),
        JRPC("jrpc", "日志条"),
        AIRP("airp", "AI 报告");

        private final String code;
        private final String label;

        PermissionResource(String code, String label) {
            this.code = code;
            this.label = label;
        }

        public String code() {
            return code;
        }

        public String label() {
            return label;
        }

        public static PermissionResource of(String code) {
            for (PermissionResource r : values()) {
                if (r.code.equals(code)) {
                    return r;
                }
            }
            throw new IllegalArgumentException("未知资源后缀: " + code);
        }
    }

    /**
     * 解析一条权限实体。
     *
     * @throws IllegalArgumentException 段数不为三，或任一段不在取值集合内
     */
    public static PermissionEntity parse(String text) {
        String[] parts = text.split(":");
        if (parts.length != 3) {
            throw new IllegalArgumentException(
                    "权限实体应由三段构成（准则:操作:资源），实际是: " + text);
        }
        return new PermissionEntity(
                PermissionPrefix.of(parts[0]),
                PermissionOp.of(parts[1]),
                PermissionResource.of(parts[2]));
    }

    /** 还原为存储形式，如 {@code hie:edit:task}。 */
    public String code() {
        return prefix.code() + ":" + op.code() + ":" + resource.code();
    }

    @Override
    public String toString() {
        return code();
    }
}
