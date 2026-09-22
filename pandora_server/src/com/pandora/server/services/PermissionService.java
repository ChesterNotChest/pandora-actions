package com.pandora.server.services;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.PermissionEntity;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionPrefix;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.RolePermission;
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
