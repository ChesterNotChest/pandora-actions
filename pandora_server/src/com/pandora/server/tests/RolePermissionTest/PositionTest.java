package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 职位集合与分层的直接单元合同。 */
public class PositionTest {

    @Test
    @DisplayName("层级：管理员与创始人同级，高于部门老总、团队长、员工")
    void levelsFollowTheDeclaredHierarchy() {
        assertEquals(3, Position.ADMIN.level());
        assertEquals(3, Position.FOUNDER.level());
        assertEquals(2, Position.DEPT_HEAD.level());
        assertEquals(1, Position.TEAM_LEAD.level());
        assertEquals(0, Position.STAFF.level());

        assertTrue(Position.DEPT_HEAD.isHigherThan(Position.TEAM_LEAD));
        assertTrue(Position.TEAM_LEAD.isHigherThan(Position.STAFF));
        assertTrue(Position.ADMIN.isHigherThan(Position.DEPT_HEAD));
        assertTrue(Position.FOUNDER.isHigherThan(Position.DEPT_HEAD));

        // 同级不是「更高」；员工没有更低层级，自我或下属判定应退化为自己。
        assertFalse(Position.ADMIN.isHigherThan(Position.FOUNDER));
        assertFalse(Position.FOUNDER.isHigherThan(Position.ADMIN));
        assertFalse(Position.STAFF.isHigherThan(Position.STAFF));
        assertFalse(Position.STAFF.isHigherThan(null));
    }

    @Test
    @DisplayName("取值：管理员与创始人是两个独立取值，职位名唯一解析")
    void adminAndFounderRemainDistinctValues() {
        assertNotEquals(Position.ADMIN, Position.FOUNDER);
        assertEquals(Role.ADMIN, Position.ADMIN.role());
        assertEquals(Role.FOUNDER, Position.FOUNDER.role());
        assertEquals("管理员", Position.ADMIN.label());
        assertEquals("创始人", Position.FOUNDER.label());

        assertEquals(Position.ADMIN, Position.ofLabel("管理员"));
        assertEquals(Position.FOUNDER, Position.ofLabel("创始人"));
        assertThrows(IllegalArgumentException.class, () -> Position.ofLabel("总经理"));
    }
}
