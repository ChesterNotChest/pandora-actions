package com.pandora.actions.push

import com.alibaba.sdk.android.push.AndroidPopupActivity

/**
 * 厂商通道辅助弹窗 Activity（服务端 PushV2 `Notification.Android.VendorChannelActivity`）。
 *
 * 只作点击中转：SDK 在该 Activity 内完成点击解析并统一回调
 * `MessageReceiver.onNotificationOpened`，业务页面不做第二套入口。因 `noHistory` +
 * Translucent 主题，用户不会停留在空白中转页。
 */
class PushPopupActivity : AndroidPopupActivity()
