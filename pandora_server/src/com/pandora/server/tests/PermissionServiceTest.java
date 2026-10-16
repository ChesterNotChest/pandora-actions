package com.pandora.server.tests;

import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.PermissionEntity.Criterion;
import com.pandora.server.schema.PermissionEntity.Operation;
import com.pandora.server.schema.PermissionEntity.Resource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 权限判定：五种准则的求值、无下级退化、无配置即拒绝、冲突检测。
 *
 * <p>用内存矩阵，不起 Spring 容器，也不需要数据库。
 */
class PermissionServiceTest {

    private static final AtomicLong IDS = new AtomicLong(100);

    private final InMemoryRolePermissionRepository repository = new InMemoryRolePermissionRepository();
    private PermissionService permissionService;

    @BeforeEach
    void setUp() {
        permissionService = new PermissionService(repository);
    }

    /** 建一张覆盖五种准则的小矩阵。 */
    private void loadReferenceMatrix() {
        repository.add(Position.ADMIN, "mng:view:user");
        repository.add(Position.ADMIN, "mng:edit:user");
        repository.add(Position.ADMIN, "mng:view:airp");
        repository.add(Position.ADMIN, "stp:edit:airp");

        repository.add(Position.FOUNDER, "mng:view:user");
        repository.add(Position.FOUNDER, "slf:edit:user");
        repository.add(Position.FOUNDER, "hie:view:airp");

        repository.add(Position.DEPT_HEAD, "mng:view:user");
        repository.add(Position.DEPT_HEAD, "slf:edit:user");
        repository.add(Position.DEPT_HEAD, "slf:view:airp");
        repository.add(Position.DEPT_HEAD, "hie:view:task");
        repository.add(Position.DEPT_HEAD, "hie:edit:task");

        repository.add(Position.TEAM_LEAD, "mng:view:user");
        repository.add(Position.TEAM_LEAD, "slf:edit:user");
        repository.add(Position.TEAM_LEAD, "hie:view:task");
        repository.add(Position.TEAM_LEAD, "crt:edit:task");

        repository.add(Position.STAFF, "mng:view:user");
        repository.add(Position.STAFF, "slf:edit:user");
        repository.add(Position.STAFF, "hie:view:task");
        repository.add(Position.STAFF, "crt:edit:task");
        repository.add(Position.STAFF, "slf:view:airp");

        permissionService.loadAndVerify();
    }

    private static User user(Position position) {
        User user = new User("u" + IDS.get(), "某人", position);
        EntityIds.assign(user, "id", IDS.incrementAndGet());
        return user;
    }

    @Test
    @DisplayName("mng：完全放行，不比较范围")
    void mngAllowsAnything() {
        loadReferenceMatrix();
        User admin = user(Position.ADMIN);
        User stranger = user(Position.FOUNDER);

        assertTrue(permissionService.allows(admin, Resource.USER, Operation.VIEW,
                AccessTarget.ownedBy(stranger.getId(), stranger.getPosition())));
        assertTrue(permissionService.allows(admin, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(stranger.getId(), stranger.getPosition())));
    }

    @Test
    @DisplayName("stp：一律拦截，管理员也不例外")
    void stpBlocksEveryone() {
        loadReferenceMatrix();
        User admin = user(Position.ADMIN);

        assertFalse(permissionService.allows(admin, Resource.AIRP, Operation.EDIT,
                AccessTarget.ownedBy(admin.getId(), admin.getPosition())));
    }

    @Test
    @DisplayName("slf：只放行自己相关")
    void slfAllowsOnlySelf() {
        loadReferenceMatrix();
        User staff = user(Position.STAFF);
        User other = user(Position.STAFF);

        assertTrue(permissionService.allows(staff, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(staff.getId(), staff.getPosition())));
        assertFalse(permissionService.allows(staff, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(other.getId(), other.getPosition())));
    }

    @Test
    @DisplayName("hie：放行自己与下级，不放行上级与同级")
    void hieAllowsSelfAndSubordinates() {
        loadReferenceMatrix();
        User head = user(Position.DEPT_HEAD);
        User subordinate = user(Position.TEAM_LEAD);
        User lower = user(Position.STAFF);
        User superior = user(Position.FOUNDER);

        assertTrue(permissionService.allows(head, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(head.getId(), head.getPosition())));
        assertTrue(permissionService.allows(head, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(subordinate.getId(), subordinate.getPosition())));
        assertTrue(permissionService.allows(head, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(lower.getId(), lower.getPosition())));
        assertFalse(permissionService.allows(head, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(superior.getId(), superior.getPosition())));
    }

    @Test
    @DisplayName("hie 无下级时退化为 slf：员工看不到任何人的任务，除了自己的")
    void hieDegradesToSelfForStaff() {
        loadReferenceMatrix();
        User staff = user(Position.STAFF);
        User peerLead = user(Position.TEAM_LEAD);

        assertTrue(permissionService.allows(staff, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(staff.getId(), staff.getPosition())));
        assertFalse(permissionService.allows(staff, Resource.TASK, Operation.VIEW,
                AccessTarget.createdBy(peerLead.getId(), peerLead.getPosition())));
    }

    @Test
    @DisplayName("管理员与创始人同级：互相看对方都不算下级")
    void adminAndFounderArePeers() {
        loadReferenceMatrix();
        User founder = user(Position.FOUNDER);
        User admin = user(Position.ADMIN);

        // 创始人看管理员的报告：同级不放行（hie 只认自己与下级）。
        assertFalse(permissionService.allows(founder, Resource.AIRP, Operation.VIEW,
                AccessTarget.ownedBy(admin.getId(), admin.getPosition())));
        // 自己的报告始终放行。
        assertTrue(permissionService.allows(founder, Resource.AIRP, Operation.VIEW,
                AccessTarget.ownedBy(founder.getId(), founder.getPosition())));
    }

    @Test
    @DisplayName("上级不因上下级关系自动可见：老总看下级的报告被拦")
    void superiorCannotSeeSubordinateReport() {
        loadReferenceMatrix();
        User head = user(Position.DEPT_HEAD);
        User lower = user(Position.STAFF);

        assertFalse(permissionService.allows(head, Resource.AIRP, Operation.VIEW,
                AccessTarget.ownedBy(lower.getId(), lower.getPosition())));
    }

    @Test
    @DisplayName("crt：任务只放行创建者")
    void crtAllowsCreatorOnly() {
        loadReferenceMatrix();
        User lead = user(Position.TEAM_LEAD);
        User otherLead = user(Position.TEAM_LEAD);

        assertTrue(permissionService.allows(lead, Resource.TASK, Operation.EDIT,
                AccessTarget.createdBy(lead.getId(), lead.getPosition())));
        assertFalse(permissionService.allows(lead, Resource.TASK, Operation.EDIT,
                AccessTarget.createdBy(otherLead.getId(), otherLead.getPosition())));
    }

    @Test
    @DisplayName("矩阵里没有的一格：拒绝，而不是放行")
    void missingCellDenies() {
        loadReferenceMatrix();
        User staff = user(Position.STAFF);

        // 参考矩阵里没有配置目标的任何一格。
        assertEquals(null, permissionService.criterionOf(Position.STAFF, Resource.GOAL, Operation.VIEW));
        assertFalse(permissionService.allows(staff, Resource.GOAL, Operation.VIEW,
                AccessTarget.ownedBy(staff.getId(), staff.getPosition())));
    }

    @Test
    @DisplayName("资源事实不足：保守拦截，不猜")
    void missingFactsDeny() {
        loadReferenceMatrix();
        User staff = user(Position.STAFF);

        assertFalse(permissionService.allows(staff, Resource.USER, Operation.EDIT, null));
        assertFalse(permissionService.allows(staff, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(null, null)));
    }

    @Test
    @DisplayName("停用的配置等于没有配置")
    void disabledCellDenies() {
        repository.addDisabled(Position.STAFF, "mng:view:user");
        permissionService.loadAndVerify();
        User staff = user(Position.STAFF);

        assertFalse(permissionService.allows(staff, Resource.USER, Operation.VIEW,
                AccessTarget.ownedBy(staff.getId(), staff.getPosition())));
    }

    @Test
    @DisplayName("冲突配置：启动阶段失败并指名冲突格")
    void conflictingCellsFailFast() {
        repository.add(Position.STAFF, "slf:view:user");
        repository.add(Position.STAFF, "mng:view:user");

        IllegalStateException ex = assertThrows(IllegalStateException.class,
                () -> permissionService.loadAndVerify());
        assertTrue(ex.getMessage().contains("冲突"));
        assertTrue(ex.getMessage().contains("员工"));
    }

    @Test
    @DisplayName("非法的权限实体串：启动阶段失败")
    void invalidEntityFailsFast() {
        InMemoryRolePermissionRepository broken = new InMemoryRolePermissionRepository() {
            @Override
            public java.util.List<com.pandora.server.schema.RolePermission> findByStatus(
                    AccountStatus status) {
                com.pandora.server.schema.RolePermission rule =
                        new com.pandora.server.schema.RolePermission(Position.STAFF, "mng:view:user");
                EntityIds.assign(rule, "permissionEntity", null);
                return java.util.List.of(rule);
            }
        };
        PermissionService service = new PermissionService(broken);
        assertThrows(IllegalArgumentException.class, service::loadAndVerify);
    }

    @Test
    @DisplayName("管理端准入名单：员工拒绝，其余四种职位放行")
    void adminConsoleAdmission() {
        loadReferenceMatrix();

        assertFalse(permissionService.mayEnterAdminConsole(user(Position.STAFF)));
        assertTrue(permissionService.mayEnterAdminConsole(user(Position.TEAM_LEAD)));
        assertTrue(permissionService.mayEnterAdminConsole(user(Position.DEPT_HEAD)));
        assertTrue(permissionService.mayEnterAdminConsole(user(Position.FOUNDER)));
        assertTrue(permissionService.mayEnterAdminConsole(user(Position.ADMIN)));
    }

    @Test
    @DisplayName("已停用的操作者一律不放行")
    void disabledActorIsDenied() {
        loadReferenceMatrix();
        User admin = user(Position.ADMIN);
        admin.setStatus(AccountStatus.DISABLED);

        assertFalse(permissionService.allows(admin, Resource.USER, Operation.VIEW,
                AccessTarget.ownedBy(admin.getId(), admin.getPosition())));
        assertFalse(permissionService.mayEnterAdminConsole(admin));
    }

    @Test
    @DisplayName("集合读取：只有完全放行才允许整集返回")
    void wholeCollectionOnlyForFullyAllowed() {
        loadReferenceMatrix();

        assertTrue(permissionService.mayReadWholeCollection(user(Position.STAFF), Resource.USER));
        assertFalse(permissionService.mayReadWholeCollection(user(Position.STAFF), Resource.AIRP));
    }

    @Test
    @DisplayName("拦截以 FORBIDDEN 报错，文案不枚举无权对象")
    void requireThrowsForbidden() {
        loadReferenceMatrix();
        User staff = user(Position.STAFF);
        User other = user(Position.STAFF);

        ApiException ex = assertThrows(ApiException.class, () -> permissionService.require(
                staff, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(other.getId(), other.getPosition()),
                "没有修改该人员资料的权限"));
        assertEquals(ApiException.FORBIDDEN, ex.getCode());
        assertEquals(403, ex.getStatus().value());
    }

    @Test
    @DisplayName("准则可按格取值")
    void criterionLookup() {
        loadReferenceMatrix();

        assertEquals(Criterion.HIE, permissionService.criterionOf(Position.FOUNDER, Resource.AIRP, Operation.VIEW));
        assertEquals(Criterion.SLF, permissionService.criterionOf(Position.STAFF, Resource.AIRP, Operation.VIEW));
        assertEquals(Criterion.STP, permissionService.criterionOf(Position.ADMIN, Resource.AIRP, Operation.EDIT));
    }
}
