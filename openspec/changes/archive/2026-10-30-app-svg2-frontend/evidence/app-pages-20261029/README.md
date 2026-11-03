# App 设计资料归档

原提交 `1381e5ae0fd5722ca526a472bc911dc1009ae96f` 新增的206个文件现完整保存在 [app-svg-1381e5a.tar](../archives/app-svg-1381e5a.tar)。包内使用仓库根目录相对路径，包含原截图、48张SVG及预览、图册、导出源码和当时OpenSpec记录；所有文件均与原Git blob逐项核验一致。

在仓库根目录按需解包到独立目录，避免覆盖当前实现与用户文件：

```sh
mkdir -p .cache/app-svg-1381e5a
tar -xf openspec/changes/archive/2026-10-30-app-svg2-frontend/evidence/archives/app-svg-1381e5a.tar -C .cache/app-svg-1381e5a
```

解包后的设计图册：`.cache/app-svg-1381e5a/docs/app-pages-20261029/svg-2/index.html`。

本轮App生产实现与已审核45张截图仍正常保留，见 [实现截图索引](../feat-app-fronted/README.md)。生产控件截图导出入口保留当前版本于 `pandora_actions/test/field/page_catalog/`，不会随归档退回旧代码。用户未跟踪的 `proposals` 目录未进入tar包，亦未改动。
