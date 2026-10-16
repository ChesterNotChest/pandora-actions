package com.pandora.server.schema;

import jakarta.persistence.*;

/** 身份事实只从持久化用户取得；实体不作为接口响应。 */
@Entity
@Table(name = "app_user")
public class User {
    @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(nullable = false) private String name;
    private Integer age;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 32)
    private Role role;
    private String phone;
    @Column(length = 16) private String mbti;
    @Enumerated(EnumType.STRING) @Column(nullable = false, length = 16)
    private UserStatus status;
    @Column(name = "password_hash", nullable = false, length = 512)
    private String passwordHash;

    protected User() { }
    public User(String name, Integer age, Role role, String phone, String mbti) {
        this.name = name; this.age = age; this.role = role; this.phone = phone; this.mbti = mbti;
        this.status = UserStatus.ACTIVE;
    }
    public Long getId() { return id; }
    public String getName() { return name; }
    public Integer getAge() { return age; }
    public Role getRole() { return role; }
    public String getPhone() { return phone; }
    public String getMbti() { return mbti; }
    public UserStatus getStatus() { return status; }
    public String getPasswordHash() { return passwordHash; }
    public void replacePasswordHash(String hash) { this.passwordHash = hash; }
}
