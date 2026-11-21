## ADDED Requirements

### Requirement: 内容版本字体分片复用缓存

字体分片 SHALL 使用由实际分片内容决定的版本路径，成功响应 SHALL 使用 public, max-age=31536000, immutable；缺失分片 SHALL 返回无长期缓存的 404。入口和稳定字体 URL SHALL 继续重校验；字体变化 SHALL 生成新版本路径，普通刷新 SHALL 复用未变字体正文，发布及回滚 SHALL 不需要手动清缓存。

#### Scenario: 刷新复用已加载分片
- **WHEN** 同一浏览器已经加载字体分片后普通刷新并显示相同文字
- **THEN** 已缓存分片不重复传输正文，稳定字体可通过 ETag 返回 304

#### Scenario: 字体更新与缺失分片
- **WHEN** 字体分片内容更新、回滚或请求不存在的版本路径
- **THEN** 更新后的入口引用匹配的新版本，回滚引用旧版本；不存在的分片返回 404 且不设置 immutable
