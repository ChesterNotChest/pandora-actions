package com.pandora.actions

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.util.Log
import com.alibaba.sdk.android.push.CloudPushService
import com.alibaba.sdk.android.push.HonorRegister
import com.alibaba.sdk.android.push.huawei.HuaWeiRegister
import com.alibaba.sdk.android.push.noonesdk.PushInitConfig
import com.alibaba.sdk.android.push.noonesdk.PushServiceFactory
import com.alibaba.sdk.android.push.register.MeizuRegister
import com.alibaba.sdk.android.push.register.MiPushRegister
import com.alibaba.sdk.android.push.register.OppoRegister
import com.alibaba.sdk.android.push.register.VivoRegister
import com.pandora.actions.push.EmasPushBridge

/**
 * 自定义 Application：完成 EMAS 主 SDK 初始化、日志等级、通知渠道与六个厂商通道注册。
 *
 * 顺序固定为 `PushServiceFactory.init` → 日志等级 → 通知渠道 → 厂商注册，
 * 且全部在主进程主线程执行（App 未自定义推送进程）。任何一步失败都只记录，
 * 不阻止冷启动：推送是 best-effort，应用内通知仍按请求式接口读取。
 *
 * AppKey/AppSecret 经 `BuildConfig` 由部署环境注入（`local.properties` 或环境变量），
 * 不使用 Manifest 元数据，也不把真实凭证写入版本库。
 */
class PandoraApplication : Application() {

    override fun onCreate() {
        super.onCreate()
        initEmasPush()
        EmasPushBridge.initialize(this)
    }

    private fun initEmasPush() {
        try {
            val config = PushInitConfig.Builder()
                .application(this)
                .appKey(BuildConfig.EMAS_APP_KEY)
                .appSecret(BuildConfig.EMAS_APP_SECRET)
                .build()
            PushServiceFactory.init(config)
        } catch (error: Throwable) {
            Log.e(TAG, "EMAS init failed", error)
            return
        }

        val pushService: CloudPushService? = try {
            PushServiceFactory.getCloudPushService()
        } catch (error: Throwable) {
            Log.e(TAG, "EMAS service unavailable", error)
            null
        }
        try {
            pushService?.setLogLevel(if (BuildConfig.DEBUG) CloudPushService.LOG_DEBUG else CloudPushService.LOG_ERROR)
            pushService?.setDebug(BuildConfig.DEBUG)
        } catch (error: Throwable) {
            Log.e(TAG, "EMAS log level failed", error)
        }

        createWorkUpdatesChannel()

        // 厂商通道必须在主 SDK 初始化之后注册；厂商参数空值时不注册。
        try {
            if (BuildConfig.XIAOMI_APP_ID.isNotEmpty() && BuildConfig.XIAOMI_APP_KEY.isNotEmpty()) {
                MiPushRegister.register(this, BuildConfig.XIAOMI_APP_ID, BuildConfig.XIAOMI_APP_KEY)
            }
        } catch (error: Throwable) {
            Log.e(TAG, "Xiaomi register failed", error)
        }
        try {
            if (BuildConfig.HUAWEI_APP_ID.isNotEmpty()) {
                HuaWeiRegister.register(this)
            }
        } catch (error: Throwable) {
            Log.e(TAG, "Huawei register failed", error)
        }
        try {
            if (BuildConfig.HONOR_APP_ID.isNotEmpty()) {
                HonorRegister.register(this)
            }
        } catch (error: Throwable) {
            Log.e(TAG, "Honor register failed", error)
        }
        try {
            if (BuildConfig.OPPO_APP_KEY.isNotEmpty() && BuildConfig.OPPO_APP_SECRET.isNotEmpty()) {
                OppoRegister.register(this, BuildConfig.OPPO_APP_KEY, BuildConfig.OPPO_APP_SECRET)
            }
        } catch (error: Throwable) {
            Log.e(TAG, "Oppo register failed", error)
        }
        try {
            VivoRegister.register(this)
        } catch (error: Throwable) {
            Log.e(TAG, "Vivo register failed", error)
        }
        try {
            if (BuildConfig.MEIZU_APP_ID.isNotEmpty() && BuildConfig.MEIZU_APP_KEY.isNotEmpty()) {
                MeizuRegister.register(this, BuildConfig.MEIZU_APP_ID, BuildConfig.MEIZU_APP_KEY)
            }
        } catch (error: Throwable) {
            Log.e(TAG, "Meizu register failed", error)
        }
    }

    /** 渠道 id 必须与服务端 PushV2 `Notification.Android.ChannelId` 一致。 */
    private fun createWorkUpdatesChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            val channel = NotificationChannel(
                EmasPushBridge.CHANNEL_ID,
                EmasPushBridge.CHANNEL_NAME,
                NotificationManager.IMPORTANCE_DEFAULT,
            )
            // 重复创建幂等，不修改既有渠道的用户设置。
            manager.createNotificationChannel(channel)
        } catch (error: Throwable) {
            Log.e(TAG, "notification channel failed", error)
        }
    }

    private companion object {
        const val TAG = "PandoraEmasPush"
    }
}
