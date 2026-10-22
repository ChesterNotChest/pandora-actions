## MODIFIED Requirements

### Requirement: 用户记录职位联系信息与个人信息

用户记录 SHALL 保存姓名、身份证号、邮箱、生日、职位、电话号码与 MBTI。年龄 SHALL NOT 作为存储字段存在；需要年龄时由生日按报告日推算。

身份证号、邮箱、生日 SHALL 可空：存量用户没有这些信息时保持空值，SHALL NOT 以空串、`1900-01-01` 等哨兵值占位。

#### Scenario: 用户的字段
- **WHEN** 读取用户详情
- **THEN** 返回姓名、身份证号、邮箱、生日、职位、电话号码、MBTI 与在岗状态，不含年龄字段

#### Scenario: 归属通过关系表表达
- **WHEN** 读取用户详情中的部门与团队归属
- **THEN** 归属来自关系表而不是用户行的列

#### Scenario: 未登记身份信息
- **WHEN** 用户未登记身份证号、邮箱或生日
- **THEN** 详情中对应字段为空，而不是空串或占位值；画像上下文中的年龄显示「未填写」

### Requirement: 本人资料更新仅写四个字段

本人资料更新 SHALL 只写入邮箱、生日、电话号码与 MBTI 四个字段。自助修改的请求形状 SHALL NOT 包含姓名、身份证号与职位。

姓名与身份证号只出现在管理端形状中，因此「仅管理员可改」是契约层约束，SHALL NOT 依赖前端隐藏控件实现。

#### Scenario: 本人更新四个字段
- **WHEN** 本人提交邮箱、生日、电话号码或 MBTI
- **THEN** 只写这四个字段，其余字段保持原值

#### Scenario: 本人资料提交不改变身份或职位
- **WHEN** 本人请求体携带 `realName`、`idCard` 或 `position`
- **THEN** 请求按未知字段被拒绝，返回 `VALIDATION_FAILED`，不写任何字段

#### Scenario: 管理员本人资料入口同样受限
- **WHEN** 管理员走本人的自助入口提交姓名或身份证号
- **THEN** 同样被拒绝 —— 改身份字段只能走管理端更新接口

## REMOVED Requirements

### Requirement: 资料更新的留空语义

**Reason**: 年龄字段已从用户记录中删除，该要求的五条场景里有两条以年龄为对象（「年龄留空保留原年龄」「年龄仍按数值更新」），无法在新契约下保留。

**Migration**: 新字段的留空语义见本变更新增的「新字段的留空语义」，文本字段与日期字段分别定义。

## ADDED Requirements

### Requirement: 姓名与身份证号仅管理员可改

姓名与身份证号的修改资格 SHALL 独立于权限矩阵：即使矩阵对某职位的 `user.edit` 完全放行，非管理员 SHALL NOT 通过资料更新改变这两个字段。

判定 SHALL 以「字段被提供且与现值不同」为准：把原值原样回填不算改动，清空算改动。违反时返回 `FORBIDDEN`，且请求中的其他字段一律不写入。

管理端更新接口 SHALL 同时保留这两个字段并允许管理员修改，SHALL 在写入前按与录入相同的形状规则校验。

#### Scenario: 非管理员改自己的姓名被拒
- **WHEN** 非管理员在管理端更新接口改自己的姓名
- **THEN** 返回 `FORBIDDEN`，姓名保持原值

#### Scenario: 非管理员清空身份证号被拒
- **WHEN** 非管理员提交空串清空自己的身份证号
- **THEN** 返回 `FORBIDDEN`，身份证号保持原值

#### Scenario: 原值回填不算改动
- **WHEN** 非管理员提交与现值相同的姓名或身份证号，同时修改电话号码
- **THEN** 请求成功，电话号码写入，姓名与身份证号保持原值

#### Scenario: 管理员可改
- **WHEN** 管理员修改他人的姓名或身份证号
- **THEN** 请求成功并写入规范化后的值

### Requirement: 身份证号邮箱与生日的校验口径

身份证号 SHALL 为 18 位：前 17 位数字，末位为数字或 `X`，保存时统一大写。校验 SHALL 只判定形状，SHALL NOT 判定末位校验码的真伪。

身份证号 SHALL 一号一人：库表施加唯一约束，服务层在写入前按号码查重，重复时返回写入冲突（`STATE_CONFLICT`）。未登记（`NULL`）不受唯一约束影响，可有多名用户同时留空。

邮箱 SHALL 符合单个 `@` 的地址形状（本地段与域名段非空、顶级域至少两位字母），长度不超过 128 字符。

生日 SHALL NOT 晚于当天，SHALL NOT 早于 1900-01-01。

违反时返回 `VALIDATION_FAILED` 并指明字段名。

#### Scenario: 身份证末位小写 x
- **WHEN** 提交末位为小写 `x` 的 18 位号码
- **THEN** 按大写 `X` 保存

#### Scenario: 身份证长度或字符非法
- **WHEN** 提交 15 位号码或末位为 `Y`
- **THEN** 返回 `VALIDATION_FAILED(idCard)`，不创建或变更记录

#### Scenario: 邮箱形状非法
- **WHEN** 提交不含 `@` 或顶级域不足两位的邮箱
- **THEN** 返回 `VALIDATION_FAILED(email)`

#### Scenario: 生日越界
- **WHEN** 提交晚于今天的生日或早于 1900-01-01 的生日
- **THEN** 返回 `VALIDATION_FAILED(birthday)`

#### Scenario: 身份证号已被占用
- **WHEN** 录入或变更时提交一个已被其他用户使用的身份证号
- **THEN** 返回 `STATE_CONFLICT`，不写入任何字段

#### Scenario: 多人未登记身份证号
- **WHEN** 多名用户的身份证号均为空
- **THEN** 唯一约束不生效，不因空值互相冲突

### Requirement: 新字段的留空语义

文本字段（`phone`、`mbti`、`idCard`、`email`）的留空语义 SHALL 为：空串或纯空白清除，字段缺省或 `null` 保持原值。

日期字段（`birthday`）的留空语义 SHALL 为：缺省或 `null` 保持原值，SHALL NOT 以空串清除 —— 日期没有「空串」这一取值，也 SHALL NOT 新增第二套清空通道。

#### Scenario: 空串清除文本字段
- **WHEN** 管理端或本人提交 `{"email": ""}`
- **THEN** 邮箱被清空，其他字段不受影响

#### Scenario: 缺省保持原值
- **WHEN** 请求体不含 `birthday`
- **THEN** 生日保持原值，不因本次更新被清空

#### Scenario: 不因空串清空生日
- **WHEN** 请求体把 `birthday` 写成空串
- **THEN** 请求按类型不合法被拒绝，生日保持原值
