# App 页面截图（手动入口）

在 Flutter 工程目录分别运行：

```sh
flutter test test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages light"
flutter test test/field/page_catalog/all_app_pages_capture.dart --plain-name "all production app pages dark"
```

使用真实页面及测试夹具生成 ../.ci-artifacts/page-catalog/images；会覆写同名原始截图。该导出入口不加入常规 CI 测试发现。SVG 第二版是独立设计快照，不会随上述截图命令重建。
