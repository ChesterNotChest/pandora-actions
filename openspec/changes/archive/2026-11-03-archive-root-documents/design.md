# Design

## Context

原资料包括验证记录、截图和设计归档包。文件系统创建时间可能随检出变化，因此以 Git 首次引入时间及材料主题定位已有归档。

## Decisions

- 文件迁入对应归档的 `evidence/`，保留素材目录结构和二进制文件；更新仍在使用的引用。历史 tar 包内部保持原样。
- 根目录存在 `docs` 即失败；嵌套路径检查覆盖 Git 已跟踪文件及未忽略的未跟踪文件。忽略的缓存和构建产物不参与检查。
- GitHub Actions 和 Jenkins 共用 `python scripts/ci/run_checks.py specs` 门禁；截图生成结果写入忽略的 `.ci-artifacts/`。

## Risks / Trade-offs

Git 无法追踪空目录，因此未忽略但未跟踪的嵌套空 `docs` 目录不在检查范围内；根目录空 `docs` 会被拦截。
