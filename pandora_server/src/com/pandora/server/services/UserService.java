package com.pandora.server.services;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AccountStatus;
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
 * 人员生命周期：录入、变更、离职、在岗计数，以及资料的读取与口令维护。
 *
 * <h2>越权判定不在本模块</h2>
 *
 * <p>「谁能看谁、谁能改谁」属于权限模块，本模块只在调用点向
 * {@link AccessPolicy} 问一句。本分支接的是空壳（一律放行），权限模块就位后
 * 换实现即可，本类一行不用改。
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
    private final AccessPolicy accessPolicy;

    public UserService(UserRepository userRepository, AccessPolicy accessPolicy) {
        this.userRepository = userRepository;
        this.accessPolicy = accessPolicy;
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
        accessPolicy.requireView(actor, target.getId(), target.getPosition(),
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
        accessPolicy.requireAdministrator(actor, "只有管理员可以录入人员");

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
        accessPolicy.requireEdit(actor, target.getId(), target.getPosition(),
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
        accessPolicy.requireEdit(actor, target.getId(), target.getPosition(),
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
     * <p>本人的凭据随之作废不在本模块 —— 会话属于认证模块，本分支不含它。
     *
     * @param actor  操作者
     * @param userId 目标用户
     */
    @Transactional
    public void disable(User actor, Long userId) {
        accessPolicy.requireAdministrator(actor, "只有管理员可以办理离职");
        User target = requireExisting(userId);

        if (target.getStatus() != AccountStatus.DISABLED) {
            target.setStatus(AccountStatus.DISABLED);
            userRepository.save(target);
        }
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
        return new UserDtos.ActiveCount(userRepository.countByStatus(AccountStatus.ENABLED));
    }

    /**
     * 本人改密：先核验当前口令，再按口令策略收新口令。
     *
     * <p>核验失败与「没有这个人」给同一个答案（401）—— 两句话不一样，就等于
     * 告诉对方这个登录名在不在。
     *
     * <p>改完不撤销任何凭据：会话属于认证模块，本分支不含它。
     *
     * @param actor           操作者本人
     * @param currentPassword 当前口令
     * @param newPassword     新口令
     */
    @Transactional
    public void changeOwnPassword(User actor, String currentPassword, String newPassword) {
        User target = requireExisting(actor.getId());
        if (!userRepository.passwordMatches(target, currentPassword)) {
            throw ApiException.unauthenticated();
        }
        PasswordPolicy.requireAcceptable(newPassword);
        // 不经手散列：明文只交给仓储的入口。
        userRepository.saveWithPassword(target, newPassword);
    }

    /**
     * 管理员重置他人口令：新口令在本次响应里交付一次，之后读不出来。
     *
     * @param actor        操作者
     * @param targetUserId 目标用户
     * @return 一次性交付的新口令
     */
    @Transactional
    public UserDtos.InitialPasswordDelivered resetPassword(User actor, Long targetUserId) {
        accessPolicy.requireAdministrator(actor, "只有管理员可以重置他人密码");
        User target = requireExisting(targetUserId);

        String newPassword = PasswordPolicy.generateInitial();
        userRepository.saveWithPassword(target, newPassword);
        return new UserDtos.InitialPasswordDelivered(target.getId(), target.getUsername(), newPassword);
    }

    private void requireCollectionReadable(User actor) {
        accessPolicy.requireView(actor, null, null, "没有查看人员信息的权限");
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
