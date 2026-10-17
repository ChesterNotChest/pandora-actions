-- ═══════════════════════════════════════════════════════════════
-- V7 业务表结构：本分支负责的两个模块
--
-- 依据：openspec/specs/backend--user/spec.md
--       openspec/specs/backend--ai-report/spec.md
--
-- 【不含 role_permission】
--   权限矩阵属于 backend--role-permission，表结构与种子数据由该模块的
--   V2__role_permissions.sql 落地。本分支只按矩阵判定，不建、不种、不改
--   那张表；两者通过职位名对应，见 adapters/UserFactsAdapter。
--
-- 【版本号为什么是 V7】
--   dev 已占用 V2（role_permissions）、V4（goals）、V5（goal_home）、
--   V6（journals）。两份 V2 并存会让 Flyway 在启动时直接失败，故本脚本
--   排到 V7；app_user 不参与任何外键，排在其后不影响他人的表。
--
-- 【列名与取值照抄规格原文】
--   职位名与逻辑删除标记是中文规格里写的字面量（「部门老总」）与
--   规格规定的英文标记（DISABLED）混排的，本脚本不做翻译、不做转码：
--   每列存的就是规格里写的那个值。这样规格改一个字，改的是这里的一处。
--
-- 【本分支不建的表】
--   department、team、user_department、user_team、task、task_user、
--   journal、journal_task、goal 属于他人的模块，本次不建。
--   故用户资料不返回部门与团队归属，报告生成也没有日志输入 ——
--   两处均登记在仓库根 QUESTIONS.md 的 H 组。
--
-- 【逻辑删除】
--   status = DISABLED 表达删除 / 离职 / 停用，记录保留。已执行过的
--   迁移脚本永不修改，结构变更一律以新增脚本表达。
--
-- 【主键用 BIGINT 而非 INT UNSIGNED，时间列用 DATETIME】
--   时间列取设计文档 3.3.1 的设计约定 ③；主键类型与设计约定 ① 不同，
--   理由与代价见 design.md 决策 D10 与 QUESTIONS.md 的 Q-89：
--   Connector/J 把 INT UNSIGNED 报成 JDBC INTEGER，而实体主键是 Java
--   Long（JDBC BIGINT），两边对不上会让 Hibernate 的 validate 在启动
--   阶段直接失败；取 BIGINT 使「库类型 = JDBC 类型 = Java 类型」三者
--   一致。DATETIME 不带时区换算，时区由 -Duser.timezone 固定。
-- ═══════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────
-- 用户（app_user）
--
-- 表名加 app_ 前缀：user 是 MySQL 保留字。
-- 登录凭据落在本表 —— 登录名唯一，口令只存带盐散列，不存明文。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE app_user (
    user_id       BIGINT       NOT NULL AUTO_INCREMENT COMMENT '自增主键',
    username      VARCHAR(64)  NOT NULL COMMENT '登录名；账号由管理员建立，无自助注册',
    password_hash VARCHAR(100) NOT NULL COMMENT '带盐不可逆散列，任何地方都不存明文',
    real_name     VARCHAR(64)  NOT NULL COMMENT '姓名',
    age           INT          NULL COMMENT '年龄；AI 画像的上下文之一',
    position_name ENUM('管理员','创始人','部门老总','团队长','员工') NOT NULL
                  COMMENT '职位名；权限判定与上下级分层的唯一依据',
    phone         VARCHAR(32)  NULL COMMENT '电话号码；文本存储，保留区号与前导零',
    mbti          VARCHAR(4)   NULL COMMENT 'MBTI；仅作 AI 上下文与展示',
    -- 人员「离职」也用这一列表达为 DISABLED，记录保留 ——
    -- 见 backend--user 的「完整的人员生命周期」。
    status        ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED',
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    -- 登录以登录名为唯一入口，故此处必须有唯一约束。
    UNIQUE KEY uk_user_username (username),
    KEY idx_user_position (position_name),
    KEY idx_user_status (status)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- AI 分析报告（ai_report）
--
-- 以「持有者 + 日期」为唯一粒度：当天无则新建、有则编辑，不产生第二份。
-- report_content 存模型返回的完整 JSON（键取自固定集合，见 AiSchemas）。
--
-- source_digest 是设计文档 3.3.3 列集之外的一列，理由与代价见
-- design.md D5 与 QUESTIONS.md 的 Q-79：规格要求「提交报告前核验该输入
-- 仍是当前日志原文」，而过时结果不覆盖新原文对应的报告 —— 没有这一列
-- 就没有落点可查。它存的是被分析原文的 SHA-256，不是日志版本号：
-- 日志表没有版本列，而内容摘要同样能回答「这份报告对应哪一版原文」。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE ai_report (
    report_id      BIGINT       NOT NULL AUTO_INCREMENT,
    holder_id      BIGINT       NOT NULL COMMENT '被分析用户',
    report_date    DATE         NOT NULL COMMENT '报告日期；与持有者共同构成唯一键',
    report_content JSON         NOT NULL
                   COMMENT '固定键 JSON：portrait / recentAdvice / careerAdvice',
    source_digest  VARCHAR(64)  NULL
                   COMMENT '本份报告对应的日志原文 SHA-256，用于挡住过时结果',
    status         ENUM('ENABLED','DISABLED') NOT NULL DEFAULT 'ENABLED',
    created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (report_id),
    UNIQUE KEY uk_ai_report_holder_date (holder_id, report_date),
    KEY idx_ai_report_holder (holder_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
