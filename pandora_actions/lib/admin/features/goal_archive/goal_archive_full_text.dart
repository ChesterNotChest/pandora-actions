// 归档页单行只读文本（目标原文 / 创建者）的完整阅读入口。
//
// 直接复用 `frontend--admin-shell` 公布的公共管理端长文本阅读件：
// `AdminOverflowText` 保持列布局的单行省略，并在文本真的放不下时，于鼠标悬停或
// 键盘焦点到达时给出同一份完整原文的浮层（限制在工作区矩形内、长内容纵向滚动、
// `Escape` 关闭、不覆盖当前焦点矩形）。本 feature **不保留第二套浮层实现**，
// 见 .cache/frontend-implementation/contracts/frontend--admin-goal-archive.md 的呈现约定。
//
// 管理端 SHALL NOT 套用员工端的自动滚动与触摸拖动（standard--frontend-visual-style）。
export 'package:pandora_actions/admin/shell/admin_long_text.dart'
    show AdminFullTextOverlay, AdminOverflowText, AdminScrollableText;
