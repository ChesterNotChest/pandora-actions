# 归档核验

日期：2026-12-26
核对基线：归档前 dev 的 e9b40a49

## 结论

合同新增和既有员工合同识别均由代码提供，按当前源码及测试定位将现行行为并入 backend--employee-contract、frontend--admin-personnel 主规格和对应 test-plan。历史 tasks.md 原样保留为 0/6，不据其勾选状态判定实现进度。

## 已核实范围

- EmployeeContractRecognition 使用 PDFBox 将合同逐页按原顺序渲染为约 150 DPI JPEG，必要时按约 2000px 长边缩放，再将全部页图放入同一次兼容 /chat/completions 多模态模型请求。
- 两种识别入口均在 OSS 读取前设定同一绝对 deadline，最长 180 秒。六个候选字段为 idCard、name、phone、startsOn、endsOn、salary；单项缺失或无效为 null，识别不写入人员或合同。
- 已删除 WeChat OCR 客户端、JNA、相关运行包准备脚本及对应部署检查；薪资入库已有 V69 迁移和前后端正金额校验。

## 核对边界

test-plan 记录测试源码中的页序、图片、超时及字段断言定位。此次未运行产品测试或真实模型请求。中文页图的真实模型识别结果未在本次验证，仓库之外 Jenkins 作业 pandora-actions-dev 的内联定义未核查。原 tasks.md、proposal、design、review 与其他历史材料均保留。