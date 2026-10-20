package com.pandora.server.repositories;

import com.pandora.server.requests.UserListRow;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

/**
 * 用户表的数据访问。登录名的唯一检索、分页取数与在岗计数都在这里。
 *
 * <h2>口令的唯一入口</h2>
 *
 * <p>规格把口令散列的入口定在仓储层，因此本接口承担一项普通仓储没有的
 * 职责：<b>明文 → 带盐散列</b>，并且是全系统唯一一处。
 * {@link #saveWithPassword} 与 {@link #passwordMatches} 是密码写入与比对的
 * 全部入口，服务层传进来的一律是明文：
 *
 * <ul>
 *   <li>服务层<b>不</b>自行散列，因此不可能出现「先散列一次、仓储再散列
 *       一次」的双重散列；</li>
 *   <li>人员建立、引导创建、本人改密、管理员重置四条写入路径都走同一个
 *       方法，改散列算法或工作因子只改这一个文件。</li>
 * </ul>
 */
public interface UserRepository extends LogicalRepository<User, Long> {

    /**
     * 口令散列器：带盐、工作因子可调的自适应算法。
     *
     * <p>用 BCrypt、工作因子 12。工作因子与盐都随散列值一起存储，
     * 因此提高工作因子后，凭用户下一次成功登录提供的密码即可重新散列 ——
     * 见 {@link #passwordNeedsUpgrade}。
     *
     * <p>本字段是接口常量（接口字段隐式 public static final），
     * 属于实现细节：<b>调用方请用下面的方法，不要直接用它</b>。
     */
    BCryptPasswordEncoder PASSWORD_ENCODER = new BCryptPasswordEncoder(12);

    /**
     * 按登录名检索。登录名有唯一约束，故最多一条。
     *
     * @param username 登录名
     */
    Optional<User> findByUsername(String username);

    /**
     * 按登录名判断存在性。
     *
     * <p>只供服务端内部路径使用。<b>不得</b>把它接到任何对外接口上 ——
     * 对外能问出「这个账号存不存在」就等于泄露账号存在性。
     */
    boolean existsByUsername(String username);

    /**
     * 按在职状态分页取人。
     *
     * <p>排序由调用方给定，且必须以唯一键（主键）兜底，见
     * {@code standard--api-read-pattern} 的「过滤与排序稳定可复现」。
     *
     * @param status   在职状态
     * @param pageable 分页与排序
     */
    Page<User> findByStatus(AccountStatus status, Pageable pageable);

    @Query("select new com.pandora.server.requests.UserListRow("
            + "u.id, u.username, u.realName, u.age, u.position, u.phone, u.mbti, u.status) "
            + "from User u where u.status = :status and ("
            + "locate(lower(:keyword), lower(u.username)) > 0 or "
            + "locate(lower(:keyword), lower(u.realName)) > 0 or "
            + "locate(lower(:keyword), lower(coalesce(u.phone, ''))) > 0) ")
    Page<UserListRow> searchByStatus(@Param("status") AccountStatus status,
                              @Param("keyword") String keyword,
                              Pageable pageable);

    /**
     * 按标识批量读取在职用户。用户姓名等跨模块只读事实由此取得，
     * 离职用户不返回 —— 姓名接口只服务有效用户。
     *
     * @param ids    用户标识集合
     * @param status 在职状态
     */
    List<User> findByIdInAndStatus(Collection<Long> ids, AccountStatus status);

    /**
     * 按职位取人。权限判定的「下级」依职位层级判定，故需要这一条。
     *
     * @param position 职位名
     */
    List<User> findByPosition(Position position);

    /**
     * 按在职状态计数。在岗人数用它。
     *
     * @param status 在职状态
     */
    long countByStatus(AccountStatus status);

    /**
     * <b>口令写入的唯一入口。</b>把明文散列后写库。
     *
     * <p>调用方传入的必须是**明文**。方法内部完成散列 ——
     * 服务层任何一处自行散列都属于绕开本入口。
     *
     * @param user        目标用户
     * @param rawPassword 明文口令
     * @return 持久化后的用户
     * @throws IllegalArgumentException 明文为空
     */
    default User saveWithPassword(User user, String rawPassword) {
        if (rawPassword == null || rawPassword.isEmpty()) {
            throw new IllegalArgumentException("口令不能为空");
        }
        user.setPasswordHash(PASSWORD_ENCODER.encode(rawPassword));
        return save(user);
    }

    /**
     * 以存储的散列做不可逆比对。
     *
     * <p>明文不进日志、不进异常信息、不回参，比对完即从栈上消失。
     *
     * @param user        目标用户
     * @param rawPassword 待比对的明文口令
     * @return 是否匹配
     */
    default boolean passwordMatches(User user, String rawPassword) {
        String stored = user == null ? null : user.getPasswordHash();
        if (stored == null || rawPassword == null) {
            return false;
        }
        return PASSWORD_ENCODER.matches(rawPassword, stored);
    }

    /**
     * 存储的散列是否低于当前参数，需要重新散列。
     *
     * <p>登录成功且本方法为真时，用**本次登录提供的明文**按当前参数重算 ——
     * 这是除这次登录以外唯一能重新散列的时机，因为系统不保存明文。
     *
     * @param user 目标用户
     */
    default boolean passwordNeedsUpgrade(User user) {
        String stored = user == null ? null : user.getPasswordHash();
        return stored == null || PASSWORD_ENCODER.upgradeEncoding(stored);
    }

    /**
     * 对<b>不存在的账号</b>做一次等价的散列比对。
     *
     * <p>用途只有一个：抹平「账号不存在」与「口令错误」的可观测耗时差。
     * 若账号不存在就直接返回失败，那条路径会快上两三个数量级（没有
     * BCrypt 可比），任何人都能用响应时间把账号枚举一遍 —— 统一文案挡得住
     * 报文，挡不住时钟。
     *
     * <p>比对对象是一个进程启动后随机生成、随即散列的固定值，
     * 没有任何账号的口令能匹配它。
     *
     * @param rawPassword 待比对的明文口令
     * @return 恒为 {@code false}
     */
    default boolean passwordMatchesUnknown(String rawPassword) {
        PASSWORD_ENCODER.matches(rawPassword == null ? "" : rawPassword, DummyHash.HASH);
        return false;
    }

    /** 延迟初始化的哑散列值：只在第一次需要时算，不拖慢启动。 */
    final class DummyHash {

        private static final String HASH =
                PASSWORD_ENCODER.encode(java.util.UUID.randomUUID().toString());

        private DummyHash() {
        }
    }
}
