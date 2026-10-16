package com.pandora.server.schema;

/**
 * 权限实体的中缀：操作类别。
 *
 * <p>只有查看与增改两种。增改覆盖新增与修改，删除是逻辑删除，仍属增改。
 */
public enum PermissionOperation {

    /** 查看。 */
    VIEW("view"),

    /** 增改：覆盖新增、修改与逻辑删除。 */
    EDIT("edit");

    private final String infix;

    PermissionOperation(String infix) {
        this.infix = infix;
    }

    /** 权限实体串中的中缀。 */
    public String infix() {
        return infix;
    }
}
