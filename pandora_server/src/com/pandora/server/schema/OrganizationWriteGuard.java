package com.pandora.server.schema;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** 组织写串行化门闩；V49插入唯一行。不是业务组织或用户。 */
@Entity
@Table(name = "organization_write_guard")
public class OrganizationWriteGuard {
    @Id
    private Integer id;
    protected OrganizationWriteGuard() {}
}
