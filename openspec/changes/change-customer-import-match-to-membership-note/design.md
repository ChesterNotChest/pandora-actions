# Design

## Context

现导入在 `pandora_actions/lib/field/features/customer/customer_import.dart` 用 `customerImportHeaders` 固定六列，其中首列（名称源）实际为「用户名称」，即 `CustomerImportRow.name => source[0]`。发起人描述该列为「会员名称」，但代码与测试 fixture 的真实表头是「用户名称」——「会员名称」在真实 20 列 fixture 中并不存在，这是旧实际与用户称谓的差异，本设计据此澄清：旧唯一源列是「用户名称」，不是「会员名称」。

本 change 只改前端映射语义：把名称源列从「用户名称」换成「会员备注」。后端 `backend--customer-import` 只接收已映射、已去重的客户行（含 `name`），从不接触源列名，因此协议不变。「APP 已映射」等前端来源措辞由后续 `move-customer-excel-import-to-web` 在搬迁时改写。实施顺序为「本 change 先改源列语义 → 随后搬迁到 Web」，搬迁只机械迁移语义、不重复定义源列。

## Goals / Non-Goals

**Goals:**
- 名称源列改为「会员备注」，映射为客户 `name`，trim 后必填、1..128 码点。
- 明确「会员名称」「用户名称」两列一律忽略、不参与匹配、不回退（缺/空会员备注即行字段错误）。
- 会员备注不落客户 `notes`；草稿「备注」列仍是客户 `notes`，沿用原默认/回填逻辑。
- 去重、判新键 `(membershipExpiresOn, sourceOrderAt)`、冲突/X 排除不回退、预览过期、原子提交语义全部不变。

**Non-Goals:**
- 不改变客户表 `id` 生成、主键或名称唯一约束；会员备注不作数据库主键、不加唯一约束。
- 不把会员备注写入客户 `notes` 字段。
- 不改后端 `/api/customers/import` 协议、授权或事务语义。
- 不实现 Web 搬迁（由 `move-customer-excel-import-to-web` 负责）。

## Decisions

1. **源列名：会员备注，而非用户名称/会员名称。** 真实旧源列是「用户名称」；「会员名称」是发起人口头误称。新映射只认「会员备注」，其它两列即使存在也完全忽略，MUST NOT 回退到旧源列（用户名称）或误称列（会员名称）。这是对「不能沿用旧源列 fallback」的落实。

2. **会员备注映射客户 `name`，非 `notes`。** `CustomerImportRow.name` 继续返回 `source[0]`，只是 `source[0]` 现在来自「会员备注」列。客户 `notes`（草稿「备注」列）仍按原逻辑：新客户默认 null、既有客户用 preview 回填，主动编辑才写入。二者是不同字段，互不混用。

3. **校验沿用 1..128 码点、trim 后二进制精确匹配。** 名称 trim 后空/纯空白或超 128 码点记为行字段错误；去重与后端名称匹配仍用 trim 后显式二进制/大小写重音敏感规则，与文件内去重一致，不做归一化。

4. **去重/判新键不动。** 分组键仍为 trim 后精确客户名称，选择键仍为 `(membershipExpiresOn, sourceOrderAt)`；只是分组名称的来源从用户名称变为会员备注。会员名称/用户名称不进入分组键，故「会员备注相同/会员名称不同」合组、「会员名称相同/会员备注不同」分属不同组。

5. **数据库不改。** 客户表 `id` 正常生成、主键不变，名称无唯一约束；会员备注仅作为导入期的名称来源，不新增字段、不写 `notes`、不作主键。

6. **后端协议不变。** 服务端按 trim 后精确客户名称匹配，源列名纯前端概念；本 change 不触碰 `backend--customer-import`，「APP 已映射」措辞交搬迁 change 处理。

## Risks / Trade-offs

- **旧文件不兼容（BREAKING）。** 仅含「用户名称」不含「会员备注」的旧 Excel 会被判缺必需列。缓解：明确错误文案指向「会员备注」，迁移说明先行。
- **语义误解风险。** 「会员备注」字样易被误读为客户 `notes`。缓解：映射与草稿 requirement 明确「会员备注→name」「草稿备注=notes」两处区分，测试覆盖「会员备注不落入备注列」。
- **回退诱惑。** 实施者可能为兼容旧文件回退取用户名称/会员名称。缓解：spec 用 MUST NOT 禁止回退，测试覆盖缺失/空白不回退。
