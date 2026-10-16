## MODIFIED Requirements

### Requirement: 原型的校验以入库脚本为入口

原型阶段对产物与链路的校验 SHALL 以**入库的脚本**为入口，SHALL NOT 以一次性手工命令或人工比对作为唯一机制。同一入口 SHALL 在本地与流水线中同样可用且判据一致；原型分支 SHALL 复用 master 的脚本，SHALL NOT 另写一套。

覆盖范围至少包括：产物自足约束、契约链路（实现派生契约与已提交契约一致、已提交契约与生成客户端一致）、部署目标证书与客户端固定值一致。各自的判据分别由 `standard--self-contained-build`、`standard--backend-api-contract`、`standard--client-certificate-trust` 承载，阶段编排与阻断行为由 `procedure--ci-pipeline` 承载 —— 本规格只规定「入口入库且两侧共用」这一点，不重复判据与编排。

#### Scenario: 本地与流水线同一入口
- **WHEN** 在本地或在流水线校验原型产物
- **THEN** 调用同一个入库脚本，得到一致的判据

#### Scenario: 不以人工比对为唯一手段
- **WHEN** 需要确认契约是否漂移、生成客户端是否滞后，或证书固定值是否仍一致
- **THEN** 由入库脚本给出可复核的结果，不要求以逐次手工命令作为唯一机制

#### Scenario: 原型分支不另立判据
- **WHEN** 原型需要一项新的校验
- **THEN** 复用 master 中已有的脚本或其扩展，不在原型分支上另写一套判据
