package com.pandora.server.services;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.PermissionEntity;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionPrefix;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.User;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 权限判定 —— 全系统唯一一处决定「放行还是拦截」的地方。
 *
 * <p>判定读的是「职位名 — 权限实体名」的对应关系（见 {@link RolePermissionRepository}
 * 与迁移脚本 {@code V3}），<b>不是代码里的分支</b>。加一个职位或改一条准则是改
 * 数据，不是改代码 —— 这是 {@code access-control} 最后一条要求，也是
 * {@code design.md} D2 的理由。
 *
 * <p>五种放行准则的实现口径：
 *
 * <table border="1">
 *   <caption>准则的判定</caption>
 *   <tr><th>准则</th><th>放行条件</th></tr>
 *   <tr><td>{@code mng}</td><td>一律放行</td></tr>
 *   <tr><td>{@code stp}</td><td>一律拒绝，不因用户与资源的关系而放行</td></tr>
 *   <tr><td>{@code slf}</td><td>自己是资源的归属人，或经关联关系关联到该资源</td></tr>
 *   <tr><td>{@code crt}</td><td>只有创建者本人；经关联关系产生的关联人<b>不</b>放行</td></tr>
 *   <tr><td>{@code hie}</td><td>创建者是本人或本人的下级，或关联人中有本人或本人的下级</td></tr>
 * </table>
 *
 * <p>{@code hie} 在无下级时退化为 {@code slf}，这是有意为之，不是待修正的缺陷。
 */
@Service
public class PermissionService {

    private final RolePermissionRepository rolePermissionRepository;
    private final OrgService orgService;

    /**
     * 判定表的进程内缓存：职位 → （资源 → （操作 → 准则））。
     *
     * <p>只在首次读到时构造一次。权限配置是低频变更的数据，而判定在列表接口里
     * 会被逐行调用 —— 不缓存的话，一页二十条任务就是六十次表查询。
     * 缓存的是<b>数据</b>而不是判断结果，故不会掩盖「矩阵改了」这件事：
     * 重启即重读，且判定逻辑本身始终在同一处。
     */
    private volatile Map<Position2, PermissionPrefix> table;

    public PermissionService(RolePermissionRepository rolePermissionRepository, OrgService orgService) {
        this.rolePermissionRepository = rolePermissionRepository;
        this.orgService = orgService;
    }

    /** 判定放行与否。 */
    @Transactional(readOnly = true)
    public boolean allows(User actor, PermissionResource resource, PermissionOp op, AccessTarget target) {
        PermissionPrefix prefix = prefixFor(actor, resource, op);
        return switch (prefix) {
            case MNG -> true;
            case STP -> false;
            case CRT -> target != null
                    && target.creatorId() != null
                    && target.creatorId().equals(actor.getId());
            case SLF -> target != null
                    && (actor.getId().equals(target.ownerId()) || target.relatedContains(actor.getId()));
            case HIE -> allowsHierarchical(actor, target);
        };
    }

    /**
     * {@code hie}：资源以「创建者」或「任务—用户关系」关联到本人或本人的下级。
     */
    private boolean allowsHierarchical(User actor, AccessTarget target) {
        if (target == null) {
            return false;
        }
        if (target.creatorId() != null && target.creatorId().equals(actor.getId())) {
            return true;
        }

        Set<Long> scope = orgService.subordinateIds(actor.getId());
        // ⚠️ 「自己或下级」里的**「自己」必须显式判**，不能指望 scope。
        //    subordinateIds 只返回下级，不含本人；于是当资源挂在本人名下、
        //    而 creatorId 又为空时（日志正是这种 —— AccessTarget.ownedBy
        //    不设 creatorId），原来那三行**全部落空**，判否。
        //
        //    后果不是「权限偏严」那么轻：员工看不了自己的日志，因而**永远
        //    写不了第一条** —— 整个日志功能对无下级的用户是死的。
        //
        //    规格明写「无下级时 hie 等价于 slf（自己）」，补上这一判即自然成立。
        final Long actorId = actor.getId();
        if (target.ownerId() != null
                && (target.ownerId().equals(actorId) || scope.contains(target.ownerId()))) {
            return true;
        }
        if (target.creatorId() != null
                && (target.creatorId().equals(actorId) || scope.contains(target.creatorId()))) {
            return true;
        }
        if (target.relatedUserIds() == null) {
            return false;
        }
        for (Long related : target.relatedUserIds()) {
            if (related.equals(actorId) || scope.contains(related)) {
                return true;
            }
        }
        return false;
    }

    /**
     * 不放行即抛 403。
     *
     * @param action 用于错误信息的动作描述，例如「查看该任务」
     */
    @Transactional(readOnly = true)
    public void require(User actor, PermissionResource resource, PermissionOp op,
                        AccessTarget target, String action) {
        if (!allows(actor, resource, op, target)) {
            throw ApiException.forbidden("无权" + action);
        }
    }

    // ── 组织架构的逐级建立 ────────────────────────────────────────
    //
    // personnel-management：「组织架构 SHALL 由上级对下级逐级建立：创始人 SHALL 能
    // 创立部门并任命部门负责人；部门负责人 SHALL 能在本部门内创建团队并任命团队
    // 负责人；团队负责人 SHALL 能将人员加入本团队。」以及「组织架构的建立与任命
    // SHALL 只在本级范围内进行，SHALL NOT 允许跨出本级。」
    //
    // 「本级」不是一套独立于矩阵的判据：能增改哪个部门，矩阵的 dept:edit 一格已经
    // 写明 —— 管理/创始 mng、老总 crt（创建者取该部门的负责人，理由见 QUESTIONS.md
    // 的 Q-46）、队长/员工 stp。故下面只做一件事：把「本级」翻译成那次判定要交出去
    // 的资源事实（对哪个部门、目标是谁），准则本身照旧从判定表读。
    //
    // ⚠️ 矩阵没有「团队」一列 —— 这是 access-control 自陈的已知缺口，处置见 Q-41。
    //    这里不新造矩阵取值，而是把团队折到「它所属部门」的那一格上：团队的归属
    //    恰由负责人的部门推出（data-model：团队不持部门字段），两者本就是同一件事。

    /**
     * 对某个部门的「本级」判定：查矩阵的 {@code dept:edit}，把该部门作为目标
     * 资源交出去（创建者 = 该部门的负责人，见 Q-46）。
     *
     * <p>于是「部门负责人管本部门」这句话在实现里是一次矩阵判定，而不是一段
     * 代码分支：老总那一行是 {@code crt}，只有该部门的负责人才命中。
     */
    @Transactional(readOnly = true)
    public boolean allowsDepartment(User actor, Department department) {
        return allows(actor, PermissionResource.DEPT, PermissionOp.EDIT,
                AccessTarget.createdBy(department.getLeaderId()));
    }

    /** 不放行即抛 403。{@code action} 例如「修改该部门」。 */
    @Transactional(readOnly = true)
    public void requireDepartment(User actor, Department department, String action) {
        if (!allowsDepartment(actor, department)) {
            throw ApiException.forbidden("无权" + action + "：组织架构只在本级范围内建立");
        }
    }

    /**
     * 创立部门 —— 新部门还没有负责人，故这次判定没有可交出去的目标资源。
     * 矩阵里只有<b>完全放行</b>的职位成立，即管理员与创始人。
     */
    @Transactional(readOnly = true)
    public void requireNewDepartment(User actor, String action) {
        require(actor, PermissionResource.DEPT, PermissionOp.EDIT, null, action);
    }

    /**
     * 对某个团队的「本级」判定。两条来源，都不是自有分支：
     *
     * <ol>
     *   <li><b>我是这个团队的负责人</b> —— 落在 personnel-management 的「团队负责人
     *       SHALL 能将人员加入本团队」上。矩阵没有团队一格，这一条由该要求直接
     *       管辖，取值与理由见 Q-41。</li>
     *   <li><b>该团队所属部门的那一格放行</b> —— 团队归属由负责人推出，故「本部门
     *       内的团队」就是「所属部门的 dept:edit 对我放行」的那些。管理员与创始人
     *       在这一格是 mng，故仍然完全放行。</li>
     * </ol>
     *
     * <p>团队无所属部门时（负责人的部门归属为空），第 2 条退化为
     * {@code require(..., null)}：只有完全放行的职位能碰 —— 没有可落的本级，
     * 就没有可判的本级。
     */
    @Transactional(readOnly = true)
    public boolean allowsTeam(User actor, Team team) {
        if (team.getLeaderId() != null && team.getLeaderId().equals(actor.getId())) {
            return true;
        }
        Long owningDepartmentLeader = orgService.departmentOfTeam(team.getId())
                .flatMap(orgService::activeDepartment)
                .map(Department::getLeaderId)
                .orElse(null);
        return allows(actor, PermissionResource.DEPT, PermissionOp.EDIT,
                AccessTarget.createdBy(owningDepartmentLeader));
    }

    /** 不放行即抛 403。{@code action} 例如「修改该团队」。 */
    @Transactional(readOnly = true)
    public void requireTeam(User actor, Team team, String action) {
        if (!allowsTeam(actor, team)) {
            throw ApiException.forbidden("无权" + action + "：组织架构只在本级范围内建立");
        }
    }

    /**
     * 任命团队负责人 —— 被任命者必须已经落在我的本级范围内。
     *
     * <p>团队没有部门字段，一个团队归属哪个部门由它的负责人推出，所以「在本部门内
     * 任命团队负责人」这件事只能落在<b>被任命者的部门归属</b>上：他得先是某个
     * 我在矩阵下可增改的部门的成员 —— 新团队会随他落到那个部门下。这与
     * {@code createTeam} 时代的那条判据是同一条，而不是新加的一条。
     *
     * <p>被任命者没有任何部门归属时没有可落的本级，故交给
     * {@code require(..., null)}：只有矩阵里完全放行的职位（管理员、创始人）能任命。
     */
    @Transactional(readOnly = true)
    public void requireTeamLeaderAppointment(User actor, Long leaderId, String action) {
        Set<Long> candidates = orgService.departmentIdsOf(leaderId);
        if (candidates.isEmpty()) {
            require(actor, PermissionResource.DEPT, PermissionOp.EDIT, null, action);
            return;
        }
        for (Long departmentId : candidates) {
            Department department = orgService.activeDepartment(departmentId).orElse(null);
            if (department != null && allowsDepartment(actor, department)) {
                return;
            }
        }
        throw ApiException.forbidden("无权" + action + "：被任命者不在你负责的部门内");
    }

    /** 查一条准则。查不到即 403 —— 没有规则就是不放行，不是默认放行。 */
    @Transactional(readOnly = true)
    public PermissionPrefix prefixFor(User actor, PermissionResource resource, PermissionOp op) {
        PermissionPrefix prefix = table().get(new Position2(actor.getPosition(), resource, op));
        if (prefix == null) {
            throw ApiException.forbidden("该职位对" + resource.label() + "没有可用的权限规则");
        }
        return prefix;
    }

    /** 刷新判定表。权限配置变更后调用。 */
    public void invalidate() {
        this.table = null;
    }

    private Map<Position2, PermissionPrefix> table() {
        Map<Position2, PermissionPrefix> local = this.table;
        if (local == null) {
            synchronized (this) {
                local = this.table;
                if (local == null) {
                    local = load();
                    this.table = local;
                }
            }
        }
        return local;
    }

    private Map<Position2, PermissionPrefix> load() {
        List<RolePermission> rows = rolePermissionRepository.findAllByRecordStatus(RecordStatus.ACTIVE);
        Map<Position2, PermissionPrefix> map = new java.util.HashMap<>();
        for (RolePermission row : rows) {
            PermissionEntity entity = row.parsed();
            map.put(new Position2(row.getPosition(), entity.resource(), entity.op()), entity.prefix());
        }
        return map;
    }

    /** 判定表的键：职位 × 资源 × 操作。 */
    private record Position2(com.pandora.server.schema.Position position,
                             PermissionResource resource,
                             PermissionOp op) {
    }
}
