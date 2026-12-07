package com.example.pandora_actions

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.WorkManager
import androidx.work.WorkInfo
import androidx.work.testing.WorkManagerTestInitHelper
import dev.fluttercommunity.workmanager.TaskDebugInfo
import dev.fluttercommunity.workmanager.SharedPreferenceHelper
import dev.fluttercommunity.workmanager.WorkmanagerDebug
import dev.fluttercommunity.workmanager.WorkmanagerPlugin
import dev.fluttercommunity.workmanager.pigeon.Constraints as PigeonConstraints
import dev.fluttercommunity.workmanager.pigeon.ExistingPeriodicWorkPolicy as PigeonPeriodicPolicy
import dev.fluttercommunity.workmanager.pigeon.NetworkType as PigeonNetworkType
import dev.fluttercommunity.workmanager.pigeon.PeriodicTaskRequest
import dev.fluttercommunity.workmanager.pigeon.TaskStatus
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import org.junit.After
import org.junit.AfterClass
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.BeforeClass
import org.junit.Test
import org.junit.runner.RunWith
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * 真实 Android WorkManager/Flutter 插件路径。
 *
 * 不复制测试 Worker，也不直接 enqueue 相同参数：每个用例都附着真实
 * [FlutterEngine] 后调用 [WorkmanagerPlugin.registerPeriodicTask]，由插件
 * 自己的 BackgroundWorker/WorkRequest 写入 WorkManager；调试 handler 读取
 * 插件实际调度时携带的 inputData。
 *
 * 仍须在隔离模拟器上执行；未执行时不得把本测试当通过。Force-stop、Doze 和
 * 通知点击的真正系统行为需要宿主 adb/UI 验收，不能由本进程内测试伪造。
 */
@RunWith(AndroidJUnit4::class)
class WorkManagerNotificationPathTest {
    private val context: Context
        get() = InstrumentationRegistry.getInstrumentation().targetContext

    private val uniqueName = "pandora.notifications.periodic"
    private val taskName = "pandora.notifications.poll"
    private val scheduled = mutableListOf<TaskDebugInfo>()

    @Before
    fun setUp() {
        scheduled.clear()
        WorkmanagerDebug.setCurrent(
            object : WorkmanagerDebug() {
                override fun onTaskStatusUpdate(
                    context: Context,
                    taskInfo: TaskDebugInfo,
                    status: TaskStatus,
                    result: dev.fluttercommunity.workmanager.TaskResult?,
                ) {
                    if (status == TaskStatus.SCHEDULED) {
                        scheduled.add(taskInfo)
                    }
                }
            },
        )
        WorkManager.getInstance(context).cancelAllWork().result.get()
    }

    @After
    fun tearDown() {
        WorkManager.getInstance(context).cancelAllWork().result.get()
    }

    private fun pluginCall(block: ((Result<Unit>) -> Unit) -> Unit) {
        val latch = CountDownLatch(1)
        var result: Result<Unit>? = null
        block {
            result = it
            latch.countDown()
        }
        assertTrue("plugin callback 超时", latch.await(10, TimeUnit.SECONDS))
        val completed = result
        assertNotNull(completed)
        completed!!.getOrThrow()
    }

    private fun pluginBool(block: ((Result<Boolean>) -> Unit) -> Unit): Boolean {
        val latch = CountDownLatch(1)
        var result: Result<Boolean>? = null
        block {
            result = it
            latch.countDown()
        }
        assertTrue("plugin callback 超时", latch.await(10, TimeUnit.SECONDS))
        return result!!.getOrThrow()
    }

    private fun periodicRequest(
        apiBaseUrl: String = "https://api.test.local",
        owner: String = "7",
        generation: Int = 1,
    ) = PeriodicTaskRequest(
        uniqueName = uniqueName,
        taskName = taskName,
        frequencySeconds = 15L * 60L,
        flexIntervalSeconds = null,
        inputData = mapOf(
            "apiBaseUrl" to apiBaseUrl,
            "ownerUserId" to owner,
            "enableGeneration" to generation,
        ),
        initialDelaySeconds = null,
        constraints = PigeonConstraints(networkType = PigeonNetworkType.CONNECTED),
        backoffPolicy = null,
        tag = null,
        existingWorkPolicy = PigeonPeriodicPolicy.UPDATE,
        foregroundServiceConfig = null,
    )

    @Test
    @Throws(Exception::class)
    fun `未启用不注册WorkManager任务`() {
        val infos = WorkManager.getInstance(context)
            .getWorkInfosForUniqueWork(uniqueName)
            .get()
        // 测试数据库会保留之前用例的 CANCELLED 记录；“未启用”只要求没有
        // 活动（会执行）的唯一任务，不把已取消的历史记录当作注册。
        assertTrue(
            infos.none {
                it.state == WorkInfo.State.ENQUEUED ||
                    it.state == WorkInfo.State.RUNNING ||
                    it.state == WorkInfo.State.BLOCKED
            },
        )
        assertFalse(
            pluginBool { callback ->
                plugin!!.isScheduledByUniqueName(uniqueName, callback)
            },
        )
    }

    @Test
    @Throws(Exception::class)
    fun `registerPeriodicTask15分钟CONNECTED唯一名`() {
        pluginCall { callback ->
            plugin!!.registerPeriodicTask(periodicRequest(), callback)
        }

        val infos = WorkManager.getInstance(context)
            .getWorkInfosForUniqueWork(uniqueName)
            .get()
        assertEquals(1, infos.size)
        val info = infos.single()
        assertEquals(WorkInfo.State.ENQUEUED, info.state)
        assertEquals(NetworkType.CONNECTED, info.constraints.requiredNetworkType)
        assertNotNull(info.periodicityInfo)
        assertEquals(15L * 60L * 1000L, info.periodicityInfo!!.repeatIntervalMillis)
        assertEquals(taskName, scheduled.single().taskName)
        assertEquals(uniqueName, scheduled.single().uniqueName)
    }

    @Test
    @Throws(Exception::class)
    fun `inputData包含apiBaseUrl且不依赖RuntimeHandle`() {
        pluginCall { callback ->
            plugin!!.registerPeriodicTask(periodicRequest(), callback)
        }

        val info = scheduled.single()
        assertEquals(
            "https://api.test.local",
            info.inputData?.get("apiBaseUrl"),
        )
        assertEquals("7", info.inputData?.get("ownerUserId"))
        assertEquals(1, (info.inputData?.get("enableGeneration") as Number).toInt())
    }

    @Test
    @Throws(Exception::class)
    fun `Manifest与配置无FGS常驻精确闹钟batteryFCM`() {
        val packageInfo = context.packageManager.getPackageInfo(
            context.packageName,
            PackageManager.GET_PERMISSIONS,
        )
        val permissions = packageInfo.requestedPermissions?.toSet().orEmpty()
        assertTrue(permissions.contains(Manifest.permission.POST_NOTIFICATIONS))

        val forbidden = listOf(
            Manifest.permission.FOREGROUND_SERVICE,
            "android.permission.FOREGROUND_SERVICE_SHORT_SERVICE",
            "android.permission.FOREGROUND_SERVICE_DATA_SYNC",
            Manifest.permission.SCHEDULE_EXACT_ALARM,
            Manifest.permission.USE_EXACT_ALARM,
            Manifest.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
            "com.google.android.c2dm.permission.RECEIVE",
        )
        forbidden.forEach { permission ->
            assertFalse("Manifest must not request $permission", permissions.contains(permission))
        }
        assertThrows(PackageManager.NameNotFoundException::class.java) {
            context.packageManager.getServiceInfo(
                ComponentName(
                    context.packageName,
                    "androidx.work.impl.foreground.SystemForegroundService",
                ),
                0,
            )
        }
        val iconId = context.resources.getIdentifier(
            "ic_stat_notification",
            "drawable",
            context.packageName,
        )
        assertTrue(iconId != 0)
    }

    companion object {
        private lateinit var engine: FlutterEngine
        private var plugin: WorkmanagerPlugin? = null

        @JvmStatic
        @BeforeClass
        fun setUpPlugin() {
            val instrumentation = InstrumentationRegistry.getInstrumentation()
            val context = instrumentation.targetContext
            WorkManagerTestInitHelper.initializeTestWorkManager(context)
            // 不伪造 InitializeRequest(0L)：让真实 FlutterEngine 运行已编译的
            // main_field 入口，由 Dart Workmanager.initialize(callbackDispatcher)
            // 通过真实插件写入 callback handle。FlutterEngine 会自动注册插件，
            // 手动 add 同类型会被 registry 忽略，因此优先取已附着实例。
            context.getSharedPreferences(
                "flutter_workmanager_plugin",
                Context.MODE_PRIVATE,
            ).edit().clear().commit()
            instrumentation.runOnMainSync {
                engine = FlutterEngine(context)
                val attached =
                    engine.plugins.get(WorkmanagerPlugin::class.java) as WorkmanagerPlugin?
                val instance = attached ?: WorkmanagerPlugin().also {
                    engine.plugins.add(it)
                }
                plugin = instance
                engine.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint.createDefault(),
                )
            }
            val deadline = System.currentTimeMillis() + 20_000
            while (SharedPreferenceHelper.getCallbackHandle(context) == -1L &&
                System.currentTimeMillis() < deadline
            ) {
                Thread.sleep(100)
            }
            check(SharedPreferenceHelper.getCallbackHandle(context) != -1L) {
                "main_field 未通过真实插件注册 callback dispatcher"
            }
            checkNotNull(plugin) { "WorkmanagerPlugin 未附着到真实 FlutterEngine" }
        }

        @JvmStatic
        @AfterClass
        fun tearDownPlugin() {
            plugin = null
            if (::engine.isInitialized) {
                val instrumentation = InstrumentationRegistry.getInstrumentation()
                instrumentation.runOnMainSync {
                    engine.destroy()
                }
            }
            WorkmanagerDebug.setCurrent(object : WorkmanagerDebug() {})
        }
    }
}
