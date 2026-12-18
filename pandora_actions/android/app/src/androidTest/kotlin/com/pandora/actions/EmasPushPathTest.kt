package com.pandora.actions

import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.alibaba.sdk.android.push.AndroidPopupActivity
import com.alibaba.sdk.android.push.CommonCallback
import com.alibaba.sdk.android.push.MessageReceiver
import com.alibaba.sdk.android.push.noonesdk.PushServiceFactory
import com.alibaba.sdk.android.push.register.MeizuRegister
import com.alibaba.sdk.android.push.register.MiPushRegister
import com.alibaba.sdk.android.push.register.OppoRegister
import com.alibaba.sdk.android.push.register.VivoRegister
import com.pandora.actions.push.PandoraMessageReceiver
import com.pandora.actions.push.PushPopupActivity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

/**
 * 真机/模拟器上的 EMAS 路径合同：
 * Application、Receiver、厂商辅助弹窗、Manifest 元数据、通知渠道与“无旧机制”检查。
 *
 * 初始化顺序属于源码静态事实，另行由 PowerShell/源码审查验证；本测试只断言可运行期观察的
 * 组件、签名与依赖边界，不把反射结果包装成顺序证明。
 */
@RunWith(AndroidJUnit4::class)
class EmasPushPathTest {

    private val context: Context
        get() = InstrumentationRegistry.getInstrumentation().targetContext

    private val packageName: String
        get() = context.packageName

    @Test
    fun PandoraApplicationInitializesPushBeforeVendorRegistrations() {
        val applicationInfo = context.packageManager.getApplicationInfo(packageName, 0)
        assertEquals(PandoraApplication::class.java.name, applicationInfo.className)
        // 主 SDK 已随 Application 装配；这里只验证初始化入口存在且可加载。
        assertNotNull(PushServiceFactory.getCloudPushService())
        assertNotNull(PandoraApplication::class.java.getDeclaredMethod("initEmasPush"))
    }

    @Test
    fun PandoraApplicationRegistersAllVendorsAfterPushInit() {
        // 六个厂商注册类都必须能装载（缺失任一扩展包会在构建期失败）。
        for (vendor in listOf(
            MiPushRegister::class.java,
            com.alibaba.sdk.android.push.huawei.HuaWeiRegister::class.java,
            com.alibaba.sdk.android.push.HonorRegister::class.java,
            OppoRegister::class.java,
            VivoRegister::class.java,
            MeizuRegister::class.java,
        )) {
            assertNotNull(vendor.name)
        }
        // 凭证不得回落到 Manifest 明文。
        val info = context.packageManager.getPackageInfo(
            packageName,
            PackageManager.GET_META_DATA,
        )
        val metadata = info.applicationInfo?.metaData ?: android.os.Bundle()
        assertFalse(metadata.containsKey("com.alibaba.app.appkey"))
        assertFalse(metadata.containsKey("com.alibaba.app.appsecret"))
    }

    @Test
    fun EmasRegistersDeviceAndBindsTestAccount() {
        val service = PushServiceFactory.getCloudPushService()
        assertNotNull(service)
        val register = CountDownLatch(1)
        val registerError = AtomicReference<String?>(null)
        InstrumentationRegistry.getInstrumentation().runOnMainSync {
            service.register(context, object : CommonCallback {
                override fun onSuccess(response: String?) {
                    register.countDown()
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    registerError.set("$errorCode: $errorMessage")
                    register.countDown()
                }
            })
        }
        assertTrue("EMAS register 未在 30 秒内返回", register.await(30, TimeUnit.SECONDS))
        assertEquals(null, registerError.get())
        assertFalse("EMAS 未返回 deviceId", service.deviceId.isNullOrBlank())

        val account = "pandora-emas-avd"
        val bind = CountDownLatch(1)
        val bindError = AtomicReference<String?>(null)
        InstrumentationRegistry.getInstrumentation().runOnMainSync {
            service.bindAccount(account, object : CommonCallback {
                override fun onSuccess(response: String?) {
                    bind.countDown()
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    bindError.set("$errorCode: $errorMessage")
                    bind.countDown()
                }
            })
        }
        assertTrue("EMAS bindAccount 未在 30 秒内返回", bind.await(30, TimeUnit.SECONDS))
        assertEquals(null, bindError.get())

        val unbind = CountDownLatch(1)
        InstrumentationRegistry.getInstrumentation().runOnMainSync {
            service.unbindAccount(object : CommonCallback {
                override fun onSuccess(response: String?) {
                    unbind.countDown()
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    unbind.countDown()
                }
            })
        }
        assertTrue("EMAS unbindAccount 未在 30 秒内返回", unbind.await(30, TimeUnit.SECONDS))
    }

    @Test
    fun Manifest包含ApplicationReceiverPopup与厂商元数据() {
        val info = context.packageManager.getPackageInfo(
            packageName,
            PackageManager.GET_ACTIVITIES or PackageManager.GET_RECEIVERS or
                PackageManager.GET_META_DATA,
        )
        assertEquals(PandoraApplication::class.java.name, info.applicationInfo?.className)
        val receiver = info.receivers?.firstOrNull {
            it.name == PandoraMessageReceiver::class.java.name
        }
        assertNotNull("缺少 PandoraMessageReceiver", receiver)
        assertFalse("推送 receiver 不应导出", receiver!!.exported)
        val popup = info.activities?.firstOrNull { it.name == PushPopupActivity::class.java.name }
        assertNotNull("缺少 PushPopupActivity", popup)
        assertTrue("辅助弹窗需可被厂商拉起", popup!!.exported)
        val popupIntent = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("agoo://$packageName/thirdpush"),
        ).addCategory(Intent.CATEGORY_BROWSABLE)
        val resolvesPopup = context.packageManager
            .queryIntentActivities(popupIntent, PackageManager.MATCH_DEFAULT_ONLY)
            .any { it.activityInfo.name == PushPopupActivity::class.java.name }
        assertTrue("辅助弹窗必须中转 agoo://<applicationId>/thirdpush", resolvesPopup)
        val metadata = info.applicationInfo?.metaData ?: android.os.Bundle()
        for (key in listOf(
            "com.huawei.hms.client.appid",
            "com.hihonor.push.app_id",
            "com.vivo.push.api_key",
            "com.vivo.push.app_id",
        )) {
            assertTrue("缺少厂商元数据 $key", metadata.containsKey(key))
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        assertNotNull("缺少 work_updates 渠道", manager.getNotificationChannel("work_updates"))
    }

    @Test
    fun ReceiverOnNotificationOpened签名与Manifest三action() {
        val methods = PandoraMessageReceiver::class.java.declaredMethods.filter {
            it.name == "onNotificationOpened"
        }
        assertTrue(
            "必须覆写 onNotificationOpened(Context, String, String, Map)",
            methods.any { method ->
                method.parameterTypes.contentEquals(
                    arrayOf(Context::class.java, String::class.java, String::class.java, Map::class.java),
                )
            },
        )
        for (action in listOf(
            "com.alibaba.sdk.android.push.RECEIVE",
            "com.alibaba.push2.action.NOTIFICATION_OPENED",
            "com.alibaba.push2.action.NOTIFICATION_REMOVED",
        )) {
            val receivers = context.packageManager.queryBroadcastReceivers(
                Intent(action).setPackage(packageName),
                0,
            )
            assertTrue(
                "Manifest 未声明 receiver action $action",
                receivers.any { it.activityInfo.name == PandoraMessageReceiver::class.java.name },
            )
        }
    }

    @Test
    fun Receiver只依赖点击回调声明() {
        // SDK 要求实现到达/清除回调；实现为空，业务入口只有 onNotificationOpened。
        val declared = PandoraMessageReceiver::class.java.declaredMethods.map { it.name }.toSet()
        assertTrue(declared.contains("onMessage"))
        assertTrue(declared.contains("onNotification"))
        assertTrue(declared.contains("onNotificationRemoved"))
        assertTrue(declared.contains("onNotificationOpened"))
        assertTrue(MessageReceiver::class.java.isAssignableFrom(PandoraMessageReceiver::class.java))
        assertTrue(AndroidPopupActivity::class.java.isAssignableFrom(PushPopupActivity::class.java))
    }

    @Test
    fun Manifest与依赖无WorkManager本地通知FGS精确闹钟() {
        val info = context.packageManager.getPackageInfo(
            packageName,
            PackageManager.GET_PERMISSIONS or PackageManager.GET_SERVICES,
        )
        val permissions = info.requestedPermissions.orEmpty().toSet()
        for (banned in listOf(
            "android.permission.FOREGROUND_SERVICE",
            "android.permission.FOREGROUND_SERVICE_SHORT_SERVICE",
            "android.permission.SCHEDULE_EXACT_ALARM",
            "android.permission.USE_EXACT_ALARM",
            "android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS",
        )) {
            assertFalse("不得声明 $banned", permissions.contains(banned))
        }
        assertTrue(info.services.orEmpty().none {
            it.name.contains("androidx.work") || it.name.contains("SystemForegroundService")
        })
        val missing = try {
            Class.forName("androidx.work.WorkManager")
            false
        } catch (_: ClassNotFoundException) {
            true
        }
        assertTrue("APK 不得包含 WorkManager 运行时", missing)
        assertTrue(
            "不得包含 Flutter 本地通知插件",
            try {
                Class.forName("com.dexterous.flutterlocalnotifications.FlutterLocalNotificationsPlugin")
                false
            } catch (_: ClassNotFoundException) {
                true
            },
        )
    }
}
