package com.pandora.server.schema;
import com.pandora.server.repositories.UserRepository.UserRepository;


import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;
import java.time.LocalDate;

/**
 * 用户。系统里所有业务数据的归属点：组织、任务、日志、目标与报告都挂在他身上。
 *
 * <p>对应 {@code app_user} 表。表名带 {@code app_} 前缀是因为 {@code user}
 * 是 MySQL 保留字。
 *
 * <p><b>登录凭据只在本表</b>：{@code username} 唯一，{@code passwordHash}
 * 只存带盐的不可逆散列。散列值的产生与持久化收在
 * {@code UserRepository} 的同一个入口，本类只负责携带。
 *
 * <p>基础信息是闭集：姓名、身份证号、邮箱、生日、职位名、电话号码、MBTI。
 * 其中姓名与身份证号在权限矩阵之外额外收紧为「仅管理员可改」；生日取代了
 * 原先的年龄字段，年龄需要时按生日推算，不再单独存储。
 *
 * <p>「离职」以 {@link AccountStatus#DISABLED} 表达，记录保留。
 */
@Entity
@Table(name = "app_user")
public class User {

    /** 自增主键。 */
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "user_id")
    private Long id;

    /** 登录名。账号由具备管理权限的人员建立，没有自助注册。 */
    @Column(name = "username", nullable = false, length = 64, unique = true)
    private String username;

    /** 口令散列。只由仓储入口写入，任何地方都不保留明文。 */
    @Column(name = "password_hash", nullable = false, length = 100)
    private String passwordHash;

    /** 姓名。 */
    @Column(name = "real_name", nullable = false, length = 64)
    private String realName;

    /** 身份证号。18 位，末位可为 {@code X}（按大写保存）。仅管理员可改，可空。 */
    @Column(name = "id_card", length = 18)
    private String idCard;

    /** 邮箱。可空，按文本保存，不自动成为登录名。 */
    @Column(name = "email", length = 128)
    private String email;

    /** 生日。可空；年龄按它推算，不再单独存储。 */
    @Column(name = "birthday")
    private LocalDate birthday;

    /** 职位名。权限判定与上下级分层的唯一依据。 */
    @Column(name = "position_name", nullable = false)
    private Position position;

    /** 当前唯一归属；离职保留但不参与有效事实，复职清空。 */
    @Column(name = "department_id")
    private Integer departmentId;

    @Column(name = "team_id")
    private Integer teamId;

    public Integer getDepartmentId() { return departmentId; }
    public void setDepartmentId(Integer departmentId) { this.departmentId = departmentId; }
    public Integer getTeamId() { return teamId; }
    public void setTeamId(Integer teamId) { this.teamId = teamId; }

    /** 电话号码。按文本存储，保留区号与前导零，不自动成为登录名。 */
    @Column(name = "phone", length = 32)
    private String phone;

    /** MBTI 类型。仅作 AI 上下文与展示，不参与判定。 */
    @Column(name = "mbti", length = 4)
    private String mbti;

    /**
     * 头像 OSS 对象 Key；未设置时为 null。
     *
     * <p>只由服务端头像服务写入，形如
     * {@code [环境前缀/]avatars/{userId}/{uuid}.png}。不保存绝对路径、外部 URL、
     * 磁盘 root 或客户端提交的文件名。
     */
    @Column(name = "avatar_object_key", length = 255, nullable = true)
    private String avatarObjectKey;

    /** 离职 / 停用标记。逻辑删除由它表达，不物理删除。 */
    @Column(name = "status", nullable = false)
    private AccountStatus status = AccountStatus.ENABLED;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false, columnDefinition = "DATETIME(3)")
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at", nullable = false, columnDefinition = "DATETIME(3)")
    private Instant updatedAt;

    protected User() {
        // JPA 需要无参构造；业务代码一律走带参构造，避免出现「字段没填的用户」。
    }

    /**
     * 建立一个在用状态的用户。
     *
     * <p>不含口令：口令一律由 {@code UserRepository} 的密码写入入口
     * 设置，本构造器拿不到、也不接受散列值。
     *
     * @param username 登录名
     * @param realName 姓名
     * @param position 职位名
     */
    public User(String username, String realName, Position position) {
        this.username = username;
        this.realName = realName;
        this.position = position;
        this.status = AccountStatus.ENABLED;
    }

    public Long getId() {
        return id;
    }

    public String getUsername() {
        return username;
    }

    public void setUsername(String username) {
        this.username = username;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    /**
     * 写入散列值。
     *
     * <p><b>只应由仓储的密码写入入口调用</b>；服务层若直接调它，
     * 就等于绕开了「不自行先行散列」的约定。
     */
    public void setPasswordHash(String passwordHash) {
        this.passwordHash = passwordHash;
    }

    public String getRealName() {
        return realName;
    }

    public void setRealName(String realName) {
        this.realName = realName;
    }

    public String getIdCard() {
        return idCard;
    }

    public void setIdCard(String idCard) {
        this.idCard = idCard;
    }

    public String getEmail() {
        return email;
    }

    public void setEmail(String email) {
        this.email = email;
    }

    public LocalDate getBirthday() {
        return birthday;
    }

    public void setBirthday(LocalDate birthday) {
        this.birthday = birthday;
    }

    public Position getPosition() {
        return position;
    }

    public void setPosition(Position position) {
        this.position = position;
    }

    public String getPhone() {
        return phone;
    }

    public void setPhone(String phone) {
        this.phone = phone;
    }

    public String getMbti() {
        return mbti;
    }

    public void setMbti(String mbti) {
        this.mbti = mbti;
    }

    public String getAvatarObjectKey() {
        return avatarObjectKey;
    }

    /**
     * 写入服务端生成的 OSS 对象 Key。
     *
     * <p>只由头像服务在完成真实图片校验并生成 Key 后调用；本类不校验 Key，
     * 读取侧仍会做归属与格式复核。
     */
    public void setAvatarObjectKey(String avatarObjectKey) {
        this.avatarObjectKey = avatarObjectKey;
    }

    public AccountStatus getStatus() {
        return status;
    }

    public void setStatus(AccountStatus status) {
        this.status = status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    /** 是否在位。停用（离职）后为 {@code false}。 */
    public boolean isActive() {
        return status != null && status.isEnabled();
    }
}
