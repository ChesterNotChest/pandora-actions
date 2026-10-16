package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.PermissionEntity.Operation;
import com.pandora.server.schema.PermissionEntity.Resource;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Locale;

/**
 * 人员生命周期：录入、变更、离职、在岗计数，以及资料的读取。
 *
 * <h2>增删只由管理员做</h2>
 *
 * <p>录用新人与让人离职这两件事以<b>职位是否等于管理员</b>为门槛；
 * 查看与修改他人资料则走权限矩阵的「用户」资源。两条线都过，操作才成立。
 *
 * <h2>离职不是删除</h2>
 *
 * <p>离职把 {@code status} 置为 {@link AccountStatus#DISABLED}，记录连同他
 * 的历史一起留下 —— 历史任务、日志与报告都挂在这个用户上，删了人就断了线。
 *
 * <h2>本人改不了自己的职位</h2>
 *
 * <p>资料修改接口对非管理员开放到「改自己」为止，但<b>职位不在可改字段
 * 内</b>：给自己升职不该由资料修改完成。这条在 {@link #update} 里显式拦。
 */
@Service
public class UserService {

    /** 列表页大小上限：防止一次把整张表拉出来。 */
    private static final int MAX_PAGE_SIZE = 100;

    private static final int MAX_AGE = 150;

    private final UserRepository userRepository;
    private final PermissionService permissionService;
    private final SessionRegistry sessionRegistry;

    public UserService(UserRepository userRepository,
                       PermissionService permissionService,
                       SessionRegistry sessionRegistry) {
        this.userRepository = userRepository;
        this.permissionService = permissionService;
        this.sessionRegistry = sessionRegistry;
    }

    /**
     * 人员列表。
     *
     * @param actor  操作者
     * @param page   页码，从 0 起
     * @param size   页大小
     * @param status 在职状态筛选；缺省只看在岗
     * @return 分页摘要
     */
    @Transactional(readOnly = true)
    public PageResult<UserDtos.Summary> list(User actor, int page, int size, String status) {
        AccountStatus wanted = parseStatus(status);
        requireCollectionReadable(actor);

        if (!permissionService.mayReadWholeCollection(actor, Resource.USER)) {
            // 矩阵若收紧为「只看自己」，取数范围就在这里收窄 —— 不是返回后再隐藏。
            User self = userRepository.findById(actor.getId())
                    .orElseThrow(() -> ApiException.notFound("目标用户不存在"));
            if (self.getStatus() != wanted) {
                return PageResult.of(List.of(), page, size, 0);
            }
            return PageResult.of(List.of(toSummary(self)), page, size, 1);
        }

        PageRequest request = PageRequest.of(
                Math.max(page, 0),
                Math.min(Math.max(size, 1), MAX_PAGE_SIZE),
                // 排序以主键兜底：同一职位的人很多，只按职位排会让跨页顺序漂移。
                Sort.by(Sort.Direction.ASC, "id"));
        Page<User> found = userRepository.findByStatus(wanted, request);
        return PageResult.of(found.getContent().stream().map(UserService::toSummary).toList(),
                request.getPageNumber(), request.getPageSize(), found.getTotalElements());
    }

    /**
     * 人员详情。
     *
     * @param actor  操作者
     * @param userId 目标用户
     * @return 详情
     */
    @Transactional(readOnly = true)
    public UserDtos.Detail detail(User actor, Long userId) {
        User target = requireExisting(userId);
        permissionService.require(actor, Resource.USER, Operation.VIEW,
                AccessTarget.ownedBy(target.getId(), target.getPosition()),
                "没有查看该人员资料的权限");
        return toDetail(target);
    }

    /**
     * 录入人员，并一次性交付系统生成的初始密码。
     *
     * <p>请求里若带了任何密码值，一律不采纳 —— 录入接口根本不接收密码字段。
     *
     * @param actor   操作者
     * @param request 录入请求
     * @return 一次性交付的初始密码
     */
    @Transactional
    public UserDtos.InitialPasswordDelivered create(User actor, UserDtos.CreateRequest request) {
        AuthService.requireAdministrator(actor, "只有管理员可以录入人员");
        permissionService.require(actor, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(actor.getId(), actor.getPosition()),
                "没有录入人员的权限");

        String username = requireText(request.username(), "username", "登录名不能为空");
        if (userRepository.existsByUsername(username)) {
            // 登录名是已明确的唯一键，重复就是写入冲突，不是校验失败。
            throw ApiException.stateConflict("登录名已被占用");
        }

        Position position = parsePosition(request.position());
        String realName = requireText(request.realName(), "realName", "姓名不能为空");
        Integer age = validateAge(request.age());
        String mbti = normalizeMbti(request.mbti());
        String phone = validatePhone(request.phone());

        User user = new User(username, realName, position);
        user.setAge(age);
        user.setPhone(phone);
        user.setMbti(mbti);

        String initialPassword = PasswordPolicy.generateInitial();
        // 明文只交到这里为止：仓储入口负责散列，之后再也读不出来。
        User saved = userRepository.saveWithPassword(user, initialPassword);
        return new UserDtos.InitialPasswordDelivered(saved.getId(), saved.getUsername(), initialPassword);
    }

    /**
     * 变更人员资料（管理端使用）。
     *
     * <p>非管理员只能改自己（矩阵的「自己」准则）；<b>并且任何人都不能借这
     * 个接口给自己或他人改职位</b> —— 只有管理员可以改职位。
     *
     * @param actor   操作者
     * @param userId  目标用户
     * @param request 变更请求
     * @return 变更后的详情
     */
    @Transactional
    public UserDtos.Detail update(User actor, Long userId, UserDtos.UpdateRequest request) {
        User target = requireExisting(userId);
        permissionService.require(actor, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(target.getId(), target.getPosition()),
                "没有修改该人员资料的权限");

        if (request.position() != null) {
            Position wanted = parsePosition(request.position());
            if (actor.getPosition() != Position.ADMIN && wanted != target.getPosition()) {
                throw ApiException.forbidden("只有管理员可以变更职位");
            }
            target.setPosition(wanted);
        }
        if (request.realName() != null) {
            target.setRealName(requireText(request.realName(), "realName", "姓名不能为空"));
        }
        if (request.age() != null) {
            target.setAge(validateAge(request.age()));
        }
        if (request.phone() != null) {
            target.setPhone(validatePhone(request.phone()));
        }
        if (request.mbti() != null) {
            target.setMbti(normalizeMbti(request.mbti()));
        }
        return toDetail(userRepository.save(target));
    }

    /**
     * 本人变更自己的资料。
     *
     * <p>可改字段比管理端少一个「职位」。归属关系不在这里 ——
     * 归属由关系模块负责，改资料不会碰它。
     *
     * @param actor   操作者本人
     * @param request 变更请求
     * @return 变更后的详情
     */
    @Transactional
    public UserDtos.Detail updateSelf(User actor, UserDtos.SelfUpdateRequest request) {
        User target = requireExisting(actor.getId());
        permissionService.require(actor, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(target.getId(), target.getPosition()),
                "没有修改本人资料的权限");

        if (request.realName() != null) {
            target.setRealName(requireText(request.realName(), "realName", "姓名不能为空"));
        }
        if (request.age() != null) {
            target.setAge(validateAge(request.age()));
        }
        if (request.phone() != null) {
            target.setPhone(validatePhone(request.phone()));
        }
        if (request.mbti() != null) {
            target.setMbti(normalizeMbti(request.mbti()));
        }
        return toDetail(userRepository.save(target));
    }

    /**
     * 办理离职：置 {@code DISABLED}，记录保留。
     *
     * <p>同时撤销该账号仍有效的会话：人已经不在岗，手上的凭据不该还能用。
     *
     * @param actor  操作者
     * @param userId 目标用户
     */
    @Transactional
    public void disable(User actor, Long userId) {
        AuthService.requireAdministrator(actor, "只有管理员可以办理离职");
        User target = requireExisting(userId);
        permissionService.require(actor, Resource.USER, Operation.EDIT,
                AccessTarget.ownedBy(target.getId(), target.getPosition()),
                "没有办理该人员离职的权限");

        if (target.getStatus() != AccountStatus.DISABLED) {
            target.setStatus(AccountStatus.DISABLED);
            userRepository.save(target);
        }
        sessionRegistry.revokeAllOf(target.getId());
    }

    /**
     * 在岗人数。
     *
     * <p>排除 {@code DISABLED}：离职的人不该还算在岗。查询失败时抛错而不是
     * 返回 0 —— 把「查不到」显示成「零人」会让人以为公司没人了。
     *
     * @param actor 操作者
     * @return 在岗人数
     */
    @Transactional(readOnly = true)
    public UserDtos.ActiveCount activeCount(User actor) {
        requireCollectionReadable(actor);
        if (!permissionService.mayReadWholeCollection(actor, Resource.USER)) {
            User self = userRepository.findById(actor.getId())
                    .orElseThrow(() -> ApiException.notFound("目标用户不存在"));
            return new UserDtos.ActiveCount(self.isActive() ? 1L : 0L);
        }
        return new UserDtos.ActiveCount(userRepository.countByStatus(AccountStatus.ENABLED));
    }

    private void requireCollectionReadable(User actor) {
        permissionService.require(actor, Resource.USER, Operation.VIEW,
                AccessTarget.ownedBy(actor.getId(), actor.getPosition()),
                "没有查看人员信息的权限");
    }

    private User requireExisting(Long userId) {
        if (userId == null) {
            throw ApiException.validation("userId", "用户标识不能为空");
        }
        return userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("目标用户不存在"));
    }

    private static AccountStatus parseStatus(String status) {
        if (status == null || status.isBlank()) {
            return AccountStatus.ENABLED;
        }
        try {
            return AccountStatus.valueOf(status.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException ex) {
            throw ApiException.validation("status", "在岗状态取值非法");
        }
    }

    private static Position parsePosition(String position) {
        if (position == null || position.isBlank()) {
            throw ApiException.validation("position", "职位不能为空");
        }
        try {
            return Position.ofLabel(position.trim());
        } catch (IllegalArgumentException ex) {
            throw ApiException.validation("position", "职位取值非法");
        }
    }

    private static String requireText(String value, String field, String reason) {
        if (value == null || value.isBlank()) {
            throw ApiException.validation(field, reason);
        }
        return value.trim();
    }

    private static Integer validateAge(Integer age) {
        if (age == null) {
            return null;
        }
        if (age < 0 || age > MAX_AGE) {
            throw ApiException.validation("age", "年龄取值非法");
        }
        return age;
    }

    /**
     * 归一化 MBTI。
     *
     * <p>空串按「未填写」处理；非空时要求是四个字母，并统一成大写。
     * 不校验它是否是十六型之一 —— 规格没有定这一条，实现不替它定。
     */
    private static String normalizeMbti(String mbti) {
        if (mbti == null || mbti.isBlank()) {
            return null;
        }
        String normalized = mbti.trim().toUpperCase(Locale.ROOT);
        if (!normalized.matches("[A-Z]{4}")) {
            throw ApiException.validation("mbti", "MBTI 需为四个字母");
        }
        return normalized;
    }

    /**
     * 校验电话号码。
     *
     * <p><b>不做整数转换</b>：前导零与国际区号必须原样留下。只挡控制字符与
     * 超长，不规定号码的书写格式 —— 号码的格式千奇百怪，收紧了就会把人挡在
     * 门外。
     */
    private static String validatePhone(String phone) {
        if (phone == null || phone.isBlank()) {
            return null;
        }
        String trimmed = phone.trim();
        if (trimmed.length() > 32) {
            throw ApiException.validation("phone", "电话号码过长");
        }
        for (int i = 0; i < trimmed.length(); i++) {
            if (Character.isISOControl(trimmed.charAt(i))) {
                throw ApiException.validation("phone", "电话号码含有非法字符");
            }
        }
        return trimmed;
    }

    private static UserDtos.Summary toSummary(User user) {
        return new UserDtos.Summary(
                user.getId(),
                user.getUsername(),
                user.getRealName(),
                user.getAge(),
                user.getPosition() == null ? null : user.getPosition().label(),
                user.getPhone(),
                user.getMbti(),
                user.getStatus().name());
    }

    private static UserDtos.Detail toDetail(User user) {
        return new UserDtos.Detail(
                user.getId(),
                user.getUsername(),
                user.getRealName(),
                user.getAge(),
                user.getPosition() == null ? null : user.getPosition().label(),
                user.getPhone(),
                user.getMbti(),
                user.getStatus().name(),
                user.getCreatedAt(),
                user.getUpdatedAt());
    }
}
