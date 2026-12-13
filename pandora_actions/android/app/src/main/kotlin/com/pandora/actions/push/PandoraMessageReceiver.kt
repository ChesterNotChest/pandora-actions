package com.pandora.actions.push

import android.content.Context
import android.content.Intent
import android.util.Log
import com.alibaba.sdk.android.push.MessageReceiver
import com.alibaba.sdk.android.push.notification.CPushMessage
import com.pandora.actions.MainActivity

/**
 * EMAS 通知与消息回调。
 *
 * 4.x 除 FCM 外的厂商通道只保证 `onNotificationOpened`；本实现**不**依赖
 * `onNotification`/`onMessage`/`onNotificationRemoved` 做业务，因此缺少到达或清除
 * 回调不会丢事件、也不会重复发布。
 *
 * 点击处理：先从 `extraMap["payload"]` 取 `<ownerUserId>:<notificationId>`，持久化到
 * 一次性槽，再以 NEW_TASK|CLEAR_TOP|SINGLE_TOP 复用 MainActivity。冷启动由 Dart 通过
 * `consumePendingTap` 取回；热启动由 `onNewIntent` 补一次事件。
 */
class PandoraMessageReceiver : MessageReceiver() {

    // 4.x 厂商通道只保证点击；这些到达/清除回调必须实现但不承载业务。
    override fun onMessage(context: Context?, message: CPushMessage?) = Unit

    override fun onNotification(
        context: Context?,
        title: String?,
        summary: String?,
        extraMap: Map<String, String>?,
    ) = Unit

    override fun onNotificationRemoved(context: Context?, messageId: String?) = Unit

    override fun onNotificationOpened(
        context: Context?,
        title: String?,
        summary: String?,
        extraMap: Map<String, String>?,
    ) {
        val payload = extraMap?.get(PAYLOAD_KEY)
        if (payload.isNullOrEmpty()) {
            Log.i(TAG, "notification opened without payload")
            return
        }
        if (context == null) return
        EmasPushBridge.of(context).deliverTap(payload)
        openMainActivity(context, payload)
    }

    private fun openMainActivity(context: Context, payload: String) {
        try {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(EmasPushBridge.EXTRA_PAYLOAD, payload)
            }
            context.startActivity(intent)
        } catch (error: Throwable) {
            // 打不开 Activity 时 payload 仍在槽中，下次冷启动可消费。
            Log.e(TAG, "open MainActivity from push tap failed", error)
        }
    }

    private companion object {
        const val PAYLOAD_KEY = "payload"
        const val TAG = "PandoraEmasPush"
    }
}
