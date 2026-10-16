package com.pandora.server.services;

import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.PermissionEntity;
import com.pandora.server.schema.PermissionEntity.Criterion;
import com.pandora.server.schema.PermissionEntity.Operation;
import com.pandora.server.schema.PermissionEntity.Resource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.User;
import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 权限判定中枢：把「职位 × 资源 × 操作」翻译成一次放行或拦截。
 *
 * <p>判定收四元组：操作者的职位、资源、操作、资源事实（{@link AccessTarget}）。
 * <b>它不认识任务、日志、报告各自的表</b> —— 资源事实由调用模块填好，判定
 * 层只做求值，因此新增一种资源不需要改这个类。
 *
 * <h2>取值来源</h2>
 *
 * <p>准则一律从 {@code role_permission} 表取，<b>矩阵不写死在代码里</b>：
 * 应用启动时整表读入并做冲突检测，之后判定查内存快照。改矩阵改的是数据，
 * 不是代码。
 *
 * <h2>冲突检测</h2>
 *
 * <p>启动时若同一「职位 × 资源 × 操作」出现两个不同准则，应用<b>在启动
 * 阶段失败</b>并指名冲突格 —— 不以降级状态静默运行。静默运行的后果不是
 * 「少一条规则」，而是「放行与否取决于读表的先后顺序」。
 *
 * <h2>无配置即拒绝</h2>
 *
 * <p>查不到准则时结果是拦截。矩阵里没有这一格，说明没人授权过这件事。
 */
@Service
public class PermissionService {

    private static final Logger log = LoggerFactory.getLogger(PermissionService.class);

    private final RolePermissionRepository rolePermissionRepository;

    /**
     * 启动时读入的矩阵快照：职位 → 操作 → 资源 → 准则。
     *
     * <p>{@code volatile} 是因为它在 {@code @PostConstruct} 里整块替换，
     * 之后只读；用整块替换而不是逐格写，避免读到半张矩阵。
     */
    private volatile Map<Position, Map<Operation, Map<Resource, Criterion>>> matrix = new EnumMap<>(Position.class);

    public PermissionService(RolePermissionRepository rolePermissionRepository) {
        this.rolePermissionRepository = rolePermissionRepository;
    }

    /**
     * 启动自检：读入全部启用配置、解析每一格、检查冲突。
     *
     * @throws IllegalStateException 存在冲突或非法配置
     */
    @PostConstruct
    @Transactional(readOnly = true)
    public void loadAndVerify() {
        List<RolePermission> all = rolePermissionRepository.findByStatus(AccountStatus.ENABLED);

        Map<Position, Map<Operation, Map<Resource, Criterion>>> loaded = new EnumMap<>(Position.class);
        Map<String, Set<Criterion>> seen = new LinkedHashMap<>();

        for (RolePermission rule : all) {
            PermissionEntity entity = rule.parsed();
            Position role = rule.getRoleName();
            if (role == null) {
                throw new IllegalStateException("权限配置缺少职位名：id=" + rule.getId());
            }
            String cell = role.label() + " × " + entity.operation().token() + " × " + entity.resource().token();
            seen.computeIfAbsent(cell, ignored -> new LinkedHashSet<>()).add(entity.criterion());

            loaded.computeIfAbsent(role, ignored -> new EnumMap<>(Operation.class))
                    .computeIfAbsent(entity.operation(), ignored -> new EnumMap<>(Resource.class))
                    .put(entity.resource(), entity.criterion());
        }

        for (Map.Entry<String, Set<Criterion>> entry : seen.entrySet()) {
            if (entry.getValue().size() > 1) {
                throw new IllegalStateException(
                        "权限配置冲突：同一格出现多个准则 —— " + entry.getKey() + " → " + entry.getValue());
            }
        }

        this.matrix = loaded;
        log.info("权限矩阵已加载：{} 格，无冲突", seen.size());
    }

    /**
     * 判定一次访问。
     *
     * @param actor     操作者。为空、职位为空或已停用时一律拦截
     * @param resource  被访问的资源
     * @param operation 查看或增改
     * @param target    资源事实；缺失字段按「事实不足」处理，不放行
     * @return 放行返回 {@code true}
     */
    public boolean allows(User actor, Resource resource, Operation operation, AccessTarget target) {
        if (actor == null || !actor.isActive() || actor.getPosition() == null) {
            return false;
        }
        Criterion criterion = criterionOf(actor.getPosition(), resource, operation);
        if (criterion == null) {
            // 没有配置就是没人授权过，拦截。
            return false;
        }
        Long actorId = actor.getId();
        return switch (criterion) {
            case MNG -> true;
            case STP -> false;
            case SLF -> isSelf(actorId, target == null ? null : target.ownerId());
            case CRT -> target != null
                    && (isSelf(actorId, target.creatorId()) || isSelf(actorId, target.ownerId()));
            case HIE -> isSelfOrSubordinate(actor, target);
        };
    }

    /**
     * 判定一次访问，不放行则抛出。
     *
     * @param actor     操作者
     * @param resource  被访问的资源
     * @param operation 查看或增改
     * @param target    资源事实
     * @param message   拦截时的对外文案。文案里<b>不得</b>枚举无权对象
     * @throws ApiException 不放行时抛出 {@code FORBIDDEN}
     */
    public void require(User actor, Resource resource, Operation operation, AccessTarget target, String message) {
        if (!allows(actor, resource, operation, target)) {
            throw ApiException.forbidden(message);
        }
    }

    /**
     * 集合读取能否整集返回。
     *
     * <p>只有「完全放行」才允许把整集交给调用方。其余准则（自己、自己或
     * 下级、关联人）都意味着集合里只有一部分对象可见，必须<b>在服务端收窄
     * 取数范围</b>，而不是把整集发出去再由客户端隐藏 —— 后者等于把无权对象
     * 的字段也送到了客户端。
     *
     * @param actor    操作者
     * @param resource 资源
     * @return 整集可见返回 {@code true}
     */
    public boolean mayReadWholeCollection(User actor, Resource resource) {
        if (actor == null || !actor.isActive() || actor.getPosition() == null) {
            return false;
        }
        return criterionOf(actor.getPosition(), resource, Operation.VIEW) == Criterion.MNG;
    }

    /**
     * 管理端准入判定：管理员、创始人、部门老总、团队长放行，员工拒绝。
     *
     * <p>名单本身是「职位」这一项事实，故不查矩阵；调用方<b>每次请求</b>
     * 都要用当前职位重取，不能拿登录时写进会话的旧职位顶替。
     *
     * @param actor 操作者
     * @return 是否可以进入管理端
     */
    public boolean mayEnterAdminConsole(User actor) {
        return actor != null && actor.isActive() && actor.getPosition() != null
                && actor.getPosition().mayEnterAdminConsole();
    }

    /**
     * 取某一格的准则。查不到返回 {@code null}。
     *
     * @param position  职位
     * @param resource  资源
     * @param operation 操作
     */
    public Criterion criterionOf(Position position, Resource resource, Operation operation) {
        Map<Operation, Map<Resource, Criterion>> byOperation = matrix.get(position);
        if (byOperation == null) {
            return null;
        }
        Map<Resource, Criterion> byResource = byOperation.get(operation);
        return byResource == null ? null : byResource.get(resource);
    }

    /** 自己：标识非空且相等。 */
    private static boolean isSelf(Long actorId, Long targetId) {
        return actorId != null && targetId != null && actorId.equals(targetId);
    }

    /**
     * 自己或下级。
     *
     * <p>下级依<b>职位层级</b>判定：操作者的职位严格高于资源归属人的职位。
     * 同层级不算下级 —— 这使「管理员 ＝ 创始人」这一层级设计自然生效，
     * 也使员工没有下级：「自己或下级」对员工退化为「只有自己」。
     *
     * <p>归属人职位缺失时只能靠标识判自己；这时除了自己一律不放行。
     */
    private static boolean isSelfOrSubordinate(User actor, AccessTarget target) {
        if (target == null) {
            return false;
        }
        if (isSelf(actor.getId(), target.ownerId())) {
            return true;
        }
        Position ownerPosition = target.ownerPosition();
        return actor.getId() != null && target.ownerId() != null
                && ownerPosition != null && actor.getPosition().isHigherThan(ownerPosition);
    }
}
