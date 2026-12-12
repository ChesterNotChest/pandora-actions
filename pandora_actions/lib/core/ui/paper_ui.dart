/// 员工端跨页面共用的呈现与交互控件 —— `frontend--design-language` 的唯一实现入口。
///
/// 页面只 import 本文件（外加 `core/theme/app_theme.dart` 取色板与字级）：
/// 禁止复制配色、字体、图标，或另建一套溢出/拖动/刷新/分页实现。
///
/// 公开能力：
/// - 纸面卡片 [PaperCard]、胶囊按钮 [PaperButton]、手绘图标 [PaperIcon] / [PaperIconButton]；
/// - 任务四状态 [TaskStatus] 与统一着色 [TaskColor]、状态标签 [TaskStatusChip]；
/// - 异步区域 [AsyncRegion]（加载/空/失败/权限）与分页底部 [PaperListFooter]；
/// - 单行溢出文本 [OverflowText]、多行文本块 [ReadOnlyText]、堆叠条目 [OverflowStack]；
/// - 溢出提示 [OverflowHint] / [OverflowEdgeFade]，不靠颜色单独表意；
/// - 页眉 [PageHeader] 与页面框架 [FieldPageFrame]；
/// - 下拉刷新 [PullToRefresh] / [RefreshController] / [RefreshState]；
/// - 加载协调 [LoadCoordinator]（合并并发、超时、作废、草稿保留）；
/// - 分页 [PagedListController] / [PagedListView]（按视口可见需求加载）；
/// - 表单字段 [PaperTextField] / [PaperDateField] / [PaperDateTimeField] /
///   [PaperOptionalDateField] /
///   [PaperDropdownField] / [PaperCheckboxField] / [PaperForm]；
/// - 手势仲裁 [resolveDragIntent] / [DragHandleGate] / [ReorderHandle]；
/// - 页面内独立滚动边界 [IndependentScrollRegion]（下拉刷新据此整次让位）。
library;

export 'field_page_frame.dart'
    show
        DataRetryScope,
        FieldPageFrame,
        FieldPageFrameState,
        KeepAlive,
        LoadScope,
        describeLoadError;
export 'gesture_arbitration.dart'
    show
        DragHandleClaim,
        DragHandleGate,
        DragIntent,
        IndependentScrollRegion,
        ReorderHandle,
        ReorderHandleState,
        hasIndependentScrollWithExtentInPath,
        hasLiveScrollableInPath,
        hasScrollableThatCanMoveTowardOrigin,
        kSwipeSlop,
        resolveDragIntent;
export 'load_coordinator.dart'
    show
        LoadCancelled,
        LoadCoordinator,
        LoadNoChange,
        LoadPhase,
        LoadReadIntent,
        LoadRequest,
        LoadResult,
        LoadTimeout;
export 'paged_list.dart' show PageLoader, PageResult, PagedListController;
export 'paged_list_view.dart' show PagedListView;
export 'page_header.dart' show HeaderAction, PageHeader;
export 'paper_button.dart'
    show
        PaperButton,
        PaperButtonController,
        PaperButtonState,
        PaperButtonVariant;
export 'paper_card.dart' show PaperCard;
export 'paper_feedback.dart'
    show AsyncPhase, AsyncRegion, PaperListFooter, TaskStatusChip;
export 'paper_date_field.dart'
    show
        PaperDateField,
        PaperOptionalDateField,
        applySelectedDate,
        paperDatePickerLocale,
        showPaperDatePicker;
export 'paper_date_time_field.dart'
    show
        PaperDateTimeField,
        applySelectedDateTime,
        kPaperDateTimeWheelHeight,
        paperDateTimeText,
        showPaperDateTimePicker;
export 'paper_fields.dart'
    show
        PaperCheckboxField,
        PaperDropdownField,
        PaperDropdownItem,
        PaperForm,
        PaperFormState,
        PaperTextField,
        PaperTextFieldState;
export 'paper_hint.dart'
    show
        OverflowEdgeFade,
        OverflowHint,
        ScrollOverflow,
        kMaxBothSidesFadeFraction,
        scrollOverflowOf;
export 'paper_icon.dart' show PaperGlyph, PaperIcon, PaperIconPainter;
export 'paper_icon_button.dart' show PaperIconButton;
export 'paper_layout.dart'
    show PaperEmptyState, PaperSectionTitle, showPaperConfirmDialog;
export 'paper_overflow_stack.dart' show OverflowStack;
export 'paper_overflow_text.dart'
    show AutoScrollPhase, OverflowText, OverflowTextState;
export 'paper_read_only_text.dart' show ReadOnlyText;
export 'pull_to_refresh.dart'
    show
        DefaultRefreshIndicator,
        PullToRefresh,
        RefreshScope,
        kPullToRefreshThreshold,
        refreshSemanticsAction;
export 'refresh_control.dart' show RefreshController, RefreshHost, RefreshState;
export 'task_status.dart' show TaskColor, TaskColors, TaskStatus;

export 'cheerful_art.dart'
    show CheerfulMotif, CheerfulPanel, CheerfulPanelStyle;
export 'cheerful_stationery.dart'
    show
        CheerfulIllustratedRow,
        CheerfulMarker,
        CheerfulCardTrim,
        CheerfulRuledPaper,
        CheerfulDoodleDivider;

export 'cheerful_paper.dart' show CheerfulWorkFrame;
export 'cheerful_material_icon.dart' show CheerfulMaterialIcon;
