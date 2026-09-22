-- ═══════════════════════════════════════════════════════════════
-- V2 业务表结构
--
-- 依据：openspec/specs/data-model/、access-control/、job-title/
--
-- 【取值一律照抄规格原文】
--   规格的取值集合是中英混排的：职位名、职称、优先级、任务状态是中文
--   （「高」「已关闭」「部门老总」），而权限实体的三段与逻辑删除标记是
--   英文（mng:view:task、DISABLED）。本迁移不做翻译、不做转码，
--   每列存的就是规格里写的那个字面量。这样规格改一个字，改的是这里的一处。
--
-- 【不设来源列】
--   「来源」由「创建者是谁」与「当前用户是谁」算出，不是任务的固有属性 ——
--   同一条上级派发的任务，对下级是「公司」，对上级本人是「个人」，
--   一列数据无法同时是两个值。见 data-model 的「来源不是任务的存储列」
--   与 design.md D7。表里刻意没有这一列。
--
-- 【不设进度列】
--   进度由挂在该任务下的日志条解析得出，见 data-model 的「进度不由任务承载」。
--
-- 【时间列一律 DATETIME】
--   一律用 DATETIME 而非 DATE/TIMESTAMP：DATE 丢掉时刻、TIMESTAMP 带时区
--   换算且有 2038 上限。时区由 JVM 参数 -Duser.timezone=Asia/Shanghai 固定。
--
-- ⚠️ 已执行过的迁移脚本永不修改。后续结构变更一律新增 V3、V4……
-- ═══════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────
-- 用户
--
-- position 是【职位名】，权限判定的唯一依据；job_title 是【职称】，
-- 不参与权限判定，只用于展示、组织架构排布、晋升通道与 AI 上下文。
-- 两者同名易混，故此处显式分开两列，见 job-title 的前两条要求。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE app_user (
    id            BIGINT       NOT NULL AUTO_INCREMENT,
    username      VARCHAR(64)  NOT NULL COMMENT '登录名，由管理员建立，无自助注册',
    password_hash VARCHAR(100) NOT NULL COMMENT 'BCrypt 口令散列，不存明文',
    name          VARCHAR(64)  NOT NULL,
    age           INT          NULL,
    position      VARCHAR(16)  NOT NULL COMMENT '职位名：管理员/创始人/部门老总/团队长/员工',
    job_title     VARCHAR(32)  NULL COMMENT '职称：4 序列 × 7 层级网格中的 28 个名称之一',
    mbti          VARCHAR(8)   NULL COMMENT 'AI 画像的上下文之一',
    avatar_url    VARCHAR(512) NULL,
    -- 逻辑删除标记。人员「离职」也用这一列表达为 DISABLED，记录保留 ——
    -- 见 personnel-management 的「完整的人员生命周期」。
    record_status VARCHAR(16)  NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME     NOT NULL,
    updated_at    DATETIME     NOT NULL,
    PRIMARY KEY (id),
    -- 登录以用户名为唯一入口，故此处必须有唯一约束。
    -- 多公司启用时它变为 (公司, 用户名) —— 那时新增一列并换约束即可，
    -- 故此处不构成 design.md D8 所说「妨碍将来加隔离的全局唯一约束」。
    UNIQUE KEY uk_app_user_username (username),
    KEY idx_app_user_position (position),
    KEY idx_app_user_status (record_status)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- 部门与团队
--
-- team 刻意【没有】指向 department 的列：一个团队归属哪个部门，由该团队
-- 负责人的所属部门推导。这不是建模偏好 —— 它决定了组织架构树怎么长，
-- 也决定了权限的「自己或下级」如何判定。
-- 见 data-model 的「团队与部门之间没有硬关联」与 design.md D5。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE department (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    name          VARCHAR(64) NOT NULL,
    leader_id     BIGINT      NULL COMMENT '部门负责人；逐级任命产生',
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (id),
    KEY idx_department_leader (leader_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE team (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    name          VARCHAR(64) NOT NULL,
    leader_id     BIGINT      NULL COMMENT '团队负责人；其所属部门即本团队的部门归属',
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (id),
    KEY idx_team_leader (leader_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- 用户与部门、用户与团队【均为多对多】——
-- 需求材料把「所在部门」写成单值字段，答复明确改为多对多。
--
-- 关联表也带逻辑删除标记。不这样做的话，「解除归属」只能物理删行，而
-- 全系统只做逻辑删除是一条无例外的约束 —— 与其为关联表开一个例外，
-- 不如让它保持一致：解除即置 DISABLED，重新归属即置回 ACTIVE。
CREATE TABLE user_department (
    user_id       BIGINT      NOT NULL,
    department_id BIGINT      NOT NULL,
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (user_id, department_id),
    KEY idx_user_department_dept (department_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE user_team (
    user_id       BIGINT      NOT NULL,
    team_id       BIGINT      NOT NULL,
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (user_id, team_id),
    KEY idx_user_team_team (team_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- 任务
--
-- 三组受限取值：priority 高/低、status 进行中/已关闭、来源（不落列，算出）。
-- 「完成」是动作不是状态：标记完成即把 status 置为已关闭，同时记 finished_at，
-- 不存在独立于「已关闭」的完成态。见 task-management 与 data-model。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE task (
    id            BIGINT       NOT NULL AUTO_INCREMENT,
    name          VARCHAR(200) NOT NULL,
    detail        TEXT         NULL,
    priority      VARCHAR(8)   NOT NULL COMMENT '高 / 低',
    creator_id    BIGINT       NOT NULL COMMENT '创建者；「来源」与「标记完成」都看它',
    start_time    DATETIME     NULL,
    end_time      DATETIME     NULL COMMENT '截止时间',
    finished_at   DATETIME     NULL COMMENT '转为已关闭的时刻',
    status        VARCHAR(16)  NOT NULL COMMENT '进行中 / 已关闭',
    record_status VARCHAR(16)  NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME     NOT NULL,
    updated_at    DATETIME     NOT NULL,
    PRIMARY KEY (id),
    KEY idx_task_creator (creator_id),
    KEY idx_task_status (status),
    KEY idx_task_end_time (end_time)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- 任务与用户【多对多】：一项任务可关联多名用户，一名用户可关联多项任务。
-- 关联表同样带逻辑删除标记，理由见上面 user_department 处的说明。
CREATE TABLE task_user (
    task_id       BIGINT      NOT NULL,
    user_id       BIGINT      NOT NULL,
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (task_id, user_id),
    KEY idx_task_user_user (user_id)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- 日志与日志条
--
-- 两级粒度：journal 承载用户写下的原文，一人一天一条；journal_entry 是它
-- 被大模型拆解出的原子构成。日志条不是用户逐条手写的，故字段尽量薄。
-- 见 design.md D1。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE journal (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    user_id       BIGINT      NOT NULL,
    log_date      DATE        NOT NULL COMMENT '「人 + 日期」的唯一维度',
    content_today TEXT        NULL COMMENT '当天的工作',
    content_plan  TEXT        NULL COMMENT '未来的计划',
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_journal_user_date (user_id, log_date)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

CREATE TABLE journal_entry (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    journal_id    BIGINT      NOT NULL,
    -- 任务关联【不可为空】：不存在不关联任何任务的日志条。
    -- 理由是让 AI 分析不偏离主线，且日志条的展示高度依赖挂在任务下。
    task_id       BIGINT      NOT NULL,
    content       TEXT        NULL COMMENT '该条做了什么，由模型从日志原文拆出',
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (id),
    KEY idx_journal_entry_journal (journal_id),
    KEY idx_journal_entry_task (task_id),
    KEY idx_journal_entry_date (created_at)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- AI 分析报告
--
-- 以「用户 + 日期」为粒度：当天无则新建、有则编辑，不产生第二份。
-- content 存模型返回的完整 JSON（键取自固定集合，见 AiSchemas）。
-- 用 JSON 列：内容是模型的产出，其形状由提示词与校验保证，
-- 不为它建列 —— 建了就等于把「固定键集合」这一条焊死在表结构上，
-- 而集合是可调的（见台账 Q-43）。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE ai_report (
    id            BIGINT      NOT NULL AUTO_INCREMENT,
    user_id       BIGINT      NOT NULL,
    report_date   DATE        NOT NULL,
    content       JSON        NULL,
    record_status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at    DATETIME    NOT NULL,
    updated_at    DATETIME    NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_ai_report_user_date (user_id, report_date)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;

-- ───────────────────────────────────────────────────────────────
-- 权限配置：「职位名 — 权限实体名」的对应关系
--
-- 权限判定查这张表，不在每个资源上挂权限位，也不散成代码里的分支。
-- 加一个职位或改一条准则是改数据，不是改代码。见 design.md D2。
--
-- 表里【没有 team 的行】—— 权威矩阵没有「团队」一列，本迁移不代为发明
-- 取值。团队由 personnel-management 的本级约束直接管辖，见台账 Q-41。
-- ───────────────────────────────────────────────────────────────
CREATE TABLE role_permission (
    id                BIGINT      NOT NULL AUTO_INCREMENT,
    position          VARCHAR(16) NOT NULL COMMENT '职位名',
    permission_entity VARCHAR(64) NOT NULL COMMENT '前缀:中缀:后缀，如 hie:edit:task',
    record_status     VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',
    created_at        DATETIME    NOT NULL,
    updated_at        DATETIME    NOT NULL,
    PRIMARY KEY (id),
    UNIQUE KEY uk_role_permission (position, permission_entity)
) ENGINE = InnoDB DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci;
