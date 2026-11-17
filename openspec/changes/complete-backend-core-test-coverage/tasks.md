# Tasks

## 1. 范围与证据机制

- [x] 1.1 复核原227签名及排除依据，创建complete_core_audit.py和证据登记，运行各批verify证明pending不冒充通过，保留源/测试指纹与实测限制。

## 2. 分批测试

- [x] 2.1 实现test-plan列出的SessionBoundaryContractTest与PermissionBoundaryContractTest共25个定位，运行定向JUnit并逐项核对断言。
- [ ] 2.2 B1逐方法核验/补齐，执行python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B1 --verify，缺陷写独立MD，不因失败排除。
- [ ] 2.3 B2逐方法核验/补齐，执行python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B2 --verify，保持任务/历史/通知原子性证据。
- [ ] 2.4 B3逐方法核验/补齐，执行python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B3 --verify，核对组织/日志窗口及副作用。
- [ ] 2.5 B4逐方法核验/补齐，执行python outputs/backend-test-statistics/full-test-plan/complete_core_audit.py --batch B4 --verify；真实外部联调按授权排除，不伪造通过。

## 3. 回归与报告

- [x] 3.1 运行当前源码完整Maven clean verify及独立MySQL集成测试，保存本轮Surefire/JaCoCo与指纹，旧结果留档。
- [x] 3.2 输出中期报告、真实截图、逐方法证据/排除及缺陷MD和提示词，核对代码变更仅tests/报告/OpenSpec；方法核验未完成时不得宣称全量达标。

## Workflow follow-up

- 不提交、推送或归档。official openspec-verify-change缺失，未声称运行；后续正式归档前补齐。
