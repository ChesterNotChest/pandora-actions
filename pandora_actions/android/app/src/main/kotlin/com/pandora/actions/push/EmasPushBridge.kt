package com.pandora.actions.push

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.app.NotificationManagerCompat
import com.alibaba.sdk.android.push.CloudPushService
import com.alibaba.sdk.android.push.CommonCallback
import com.alibaba.sdk.android.push.noonesdk.PushServiceFactory
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Flutter 与 EMAS 之间唯一的桥：MethodChannel `pandora/emas_push` 承载注册/绑定/解绑/
 * 权限/一次性点击读取，EventChannel `pandora/emas_push/taps` 只承载点击 payload 字符串。
 *
 * 点击 payload 的唯一权威是原生一次性槽（SharedPreferences `pandora_emas_push.pending_tap`）：
 * 投递事件**不清槽**，只有 Dart 通过 `consumePendingTap` 确认读取时才原子读取并清空，
 * 因此 engine 已附着但 Dart listener 尚未安装、或 engine 未附着时都不会丢 payload。
 *
 * 所有原生调用都有界等待（[TIMEOUT_MS]）：超时按错误码返回，Dart 不因等待绑定阻塞
 * 登录、退出或页面渲染。
 */
class EmasPushBridge private constructor(private val context: Context) {

    /** 由 MainActivity 注入：触发系统通知权限请求并回报结果。 */
    @Volatile
    var permissionLauncher: ((callback: (Boolean) -> Unit) -> Unit)? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private val consumeLock = Any()
    private val bindingGuard = PushBindingGuard()
    private val preferences = context.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)

    private var eventSink: EventChannel.EventSink? = null

    /** engine 附着后建立通道；重复附着只替换事件 sink，不重复注册。 */
    fun attach(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result -> handleMethodCall(call, Reply(result)) }
        EventChannel(engine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })
    }

    /**
     * 点击投递：持久化一次性槽（覆盖旧值）后通知 Dart。
     *
     * 只发事件，不清槽；Dart 收到事件后调用 `consumePendingTap` 原子读取并清空。
     */
    fun deliverTap(payload: String?) {
        if (payload.isNullOrEmpty()) return
        writeSlot(payload)
        emit(payload)
    }

    /**
     * 热启动补投：payload 已由 receiver 持久化，这里只补一次事件。
     *
     * 槽不再是该 payload（例如 Dart 已确认消费）时直接忽略，确保同一 payload 不被复活。
     */
    fun deliverTapFrom(intent: Intent?) {
        val payload = intent?.getStringExtra(EXTRA_PAYLOAD)
        if (payload.isNullOrEmpty()) return
        if (currentSlot() != payload) return
        emit(payload)
    }

    private fun emit(payload: String) {
        val sink = eventSink
        if (sink == null) {
            // Dart 尚未就绪：保留在槽中，启动后由 consumePendingTap 取回。
            Log.i(TAG, "push tap kept in slot; dart listener not ready")
            return
        }
        try {
            sink.success(payload)
        } catch (error: Throwable) {
            Log.e(TAG, "push tap delivery failed", error)
        }
    }

    private fun currentSlot(): String? = synchronized(consumeLock) {
        preferences.getString(PENDING_TAP, null)
    }

    /** 原子读取并清空一次性槽；并发读取最多一个取得 payload。 */
    fun consumePendingTap(): String? = synchronized(consumeLock) {
        val value = preferences.getString(PENDING_TAP, null)
        if (value != null) {
            preferences.edit().remove(PENDING_TAP).apply()
        }
        value
    }

    /**
     * 退出/换号/权限撤销：先无条件清理本应用通知与一次性 payload，再尝试远端解绑。
     *
     * 解绑失败只返回错误（Dart 侧记录 pending unbind 供下次联网重试），本地清理不回滚。
     */
    fun unbindAndClear(reply: Reply) {
        // 先作废旧 register/bind 意图，再清本地；即使随后 unbind 失败，迟到
        // 回调也只能按“未绑定”重放，不能把旧账号重新写回。
        val token = bindingGuard.beginUnbind()
        reply.onTimeout = { bindingGuard.invalidate(token) }
        cancelAllNotifications()
        clearSlot()
        unbindAccount(pushService(), reply, token)
    }

    fun notificationsEnabled(): Boolean = try {
        NotificationManagerCompat.from(context).areNotificationsEnabled()
    } catch (error: Throwable) {
        Log.e(TAG, "notification state unavailable", error)
        false
    }

    private fun requestPermission(callback: (Boolean) -> Unit) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            callback(notificationsEnabled())
            return
        }
        if (context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            callback(notificationsEnabled())
            return
        }
        val launcher = permissionLauncher
        if (launcher == null) {
            // 没有前台 Activity（例如后台 resume）：按未授权处理，不弹框、不忙等待。
            callback(false)
            return
        }
        launcher { granted -> callback(granted && notificationsEnabled()) }
    }

    /**
     * 注册并在成功后绑定账号；只有标准 OS 通知权限可用时才注册。
     *
     * deviceId 跨进程保存，连接注册状态使用本进程的成功回调确认。
     * 超时、退出或换号后的旧绑定由 [PushBindingGuard] 的 generation 作废。
     */
    private fun registerAndBind(account: String, reply: Reply) {
        if (account.isEmpty()) {
            reply.error("invalid_account", "account is required")
            return
        }
        val intent = bindingGuard.beginRegister(account)
        reply.onTimeout = { bindingGuard.invalidate(intent) }
        if (!notificationsEnabled()) {
            bindingGuard.invalidate(intent)
            reply.error("permission_denied", "notifications are not enabled")
            return
        }
        val pushService = pushService()
        if (pushService == null) {
            bindingGuard.invalidate(intent)
            reply.error("not_initialized", "EMAS push service unavailable")
            return
        }
        if (bindingGuard.isRegisteredInProcess()) {
            // 本进程已成功注册：重复 start/resume 只做绑定，避免 SDK 报 Already startReg。
            val bindToken = bindingGuard.beginBind(account)
            reply.onTimeout = { bindingGuard.invalidate(bindToken) }
            bindAccount(pushService, account, reply, bindToken)
            return
        }
        try {
            pushService.register(context, object : CommonCallback {
                override fun onSuccess(response: String?) {
                    // SDK 注册事实独立于本次绑定意图的有效期。
                    bindingGuard.markRegisteredInProcess()
                    mainHandler.post {
                        // register 成功与 timeout 都在主线程串行；先确认 register
                        // 仍有效，再切换到同一 generation 的 bind token。
                        val bindToken = bindingGuard.bindAfterRegister(intent)
                        if (bindToken == null) {
                            Log.i(TAG, "stale register success ignored account=$account")
                            reply.error("superseded", "register superseded")
                            return@post
                        }
                        // bind 沿用 register 的 generation，timeout 仍用原 token 即可；
                        // 这里不替换 timeout action，避免替换前后出现用旧 token 失效的窗口。
                        bindAccount(pushService, account, reply, bindToken)
                    }
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    mainHandler.post {
                        if (!bindingGuard.isCurrentRegister(intent)) {
                            Log.i(TAG, "stale register failure ignored account=$account")
                            reply.error("superseded", "register superseded")
                            return@post
                        }
                        bindingGuard.invalidate(intent)
                        Log.w(TAG, "EMAS register failed code=$errorCode")
                        reply.error("register_failed", errorMessage ?: "register failed")
                    }
                }
            })
        } catch (error: Throwable) {
            if (!bindingGuard.isCurrentRegister(intent)) {
                Log.i(TAG, "stale register exception ignored account=$account")
                reply.error("superseded", "register superseded")
                return
            }
            bindingGuard.invalidate(intent)
            Log.e(TAG, "EMAS register threw", error)
            reply.error("unavailable", error.message ?: "register failed")
        }
    }

    private fun bindAccount(
        pushService: CloudPushService,
        account: String,
        reply: Reply?,
        token: PushBindingGuard.Token,
    ) {
        if (!bindingGuard.isCurrent(token)) {
            Log.i(TAG, "skip stale bind account=$account")
            reply?.error("superseded", "bind superseded")
            return
        }
        try {
            pushService.bindAccount(account, object : CommonCallback {
                override fun onSuccess(response: String?) {
                    mainHandler.post {
                        // 先确认本次 bind 仍是最新意图，再回复；否则旧 A 的成功
                        // 不能假报给 Dart，且必须按当前 desired 重放。
                        if (!bindingGuard.isCurrent(token)) {
                            Log.i(TAG, "stale bind success reconciled account=$account")
                            reply?.error("superseded", "bind superseded")
                            reconcileStaleSuccess(token, account)
                            return@post
                        }
                        reply?.success(
                            mapOf(
                                "deviceId" to (pushService.deviceId ?: ""),
                                "bound" to true,
                            ),
                        )
                    }
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    mainHandler.post {
                        if (!bindingGuard.isCurrent(token)) {
                            Log.i(TAG, "stale bind failure ignored account=$account")
                            reply?.error("superseded", "bind superseded")
                            return@post
                        }
                        Log.w(TAG, "EMAS bindAccount failed code=$errorCode")
                        reply?.error("bind_failed", errorMessage ?: "bind failed")
                    }
                }
            })
        } catch (error: Throwable) {
            if (!bindingGuard.isCurrent(token)) {
                Log.i(TAG, "stale bind exception ignored account=$account")
                reply?.error("superseded", "bind superseded")
                return
            }
            bindingGuard.invalidate(token)
            Log.e(TAG, "EMAS bindAccount threw", error)
            reply?.error("unavailable", error.message ?: "bind failed")
        }
    }

    private fun unbindAccount(
        pushService: CloudPushService?,
        reply: Reply?,
        token: PushBindingGuard.Token,
    ) {
        val service = pushService
        if (service == null) {
            if (reply != null && bindingGuard.isCurrent(token)) {
                reply.error("not_initialized", "EMAS push service unavailable")
            }
            return
        }
        if (!bindingGuard.isCurrent(token)) {
            Log.i(TAG, "skip stale unbind")
            reply?.error("superseded", "unbind superseded")
            return
        }
        try {
            service.unbindAccount(object : CommonCallback {
                override fun onSuccess(response: String?) {
                    mainHandler.post {
                        if (!bindingGuard.isCurrent(token)) {
                            Log.i(TAG, "stale unbind success reconciled")
                            reply?.error("superseded", "unbind superseded")
                            reconcileStaleSuccess(token, null)
                            return@post
                        }
                        reply?.success(true)
                    }
                }

                override fun onFailed(errorCode: String?, errorMessage: String?) {
                    mainHandler.post {
                        if (!bindingGuard.isCurrent(token)) {
                            Log.i(TAG, "stale unbind failure ignored")
                            reply?.error("superseded", "unbind superseded")
                            return@post
                        }
                        Log.w(TAG, "EMAS unbindAccount failed code=$errorCode")
                        reply?.error("unbind_failed", errorMessage ?: "unbind failed")
                    }
                }
            })
        } catch (error: Throwable) {
            if (!bindingGuard.isCurrent(token)) {
                Log.i(TAG, "stale unbind exception ignored")
                reply?.error("superseded", "unbind superseded")
                return
            }
            bindingGuard.invalidate(token)
            Log.e(TAG, "EMAS unbindAccount threw", error)
            reply?.error("unavailable", error.message ?: "unbind failed")
        }
    }

    /**
     * 迟到的 bind/unbind 成功后，按当前 desired 再执行一次最终状态。
     *
     * 修正操作沿用当前 generation（不调用 beginXxx），因此不会反过来把当前
     * 操作作废；只有更新的会话意图才会让它再次失效。
     */
    private fun reconcileStaleSuccess(
        token: PushBindingGuard.Token,
        staleAccount: String?,
    ) {
        when (bindingGuard.reconcileAfterStaleSuccess(token)) {
            PushBindingGuard.Reconcile.BIND -> {
                val next = bindingGuard.reassertDesired() ?: return
                val account = next.account ?: return
                val service = pushService()
                if (service == null) {
                    Log.w(TAG, "stale binding needs rebind but service unavailable")
                    return
                }
                Log.i(TAG, "reassert bind after stale completion account=$account")
                bindAccount(service, account, null, next)
            }
            PushBindingGuard.Reconcile.UNBIND -> {
                val next = bindingGuard.reassertUnbind() ?: return
                Log.i(TAG, "reassert unbind after stale completion stale=$staleAccount")
                unbindAccount(pushService(), null, next)
            }
            null -> Unit
        }
    }

    private fun pushService(): CloudPushService? = try {
        PushServiceFactory.getCloudPushService()
    } catch (error: Throwable) {
        Log.e(TAG, "EMAS service unavailable", error)
        null
    }

    private fun cancelAllNotifications() {
        try {
            NotificationManagerCompat.from(context).cancelAll()
        } catch (error: Throwable) {
            Log.e(TAG, "cancelAll failed", error)
        }
    }

    private fun clearSlot() {
        synchronized(consumeLock) {
            preferences.edit().remove(PENDING_TAP).apply()
        }
    }

    private fun writeSlot(payload: String) {
        synchronized(consumeLock) {
            preferences.edit().putString(PENDING_TAP, payload).apply()
        }
    }

    private fun handleMethodCall(call: MethodCall, reply: Reply) {
        when (call.method) {
            "requestPermission" -> requestPermission { granted -> reply.success(granted) }
            "notificationsEnabled" -> reply.success(notificationsEnabled())
            "registerAndBind" -> {
                val account = call.argument<String>("account")
                if (account == null) {
                    reply.error("invalid_account", "account is required")
                } else {
                    registerAndBind(account, reply)
                }
            }
            "unbindAndClear" -> unbindAndClear(reply)
            "consumePendingTap" -> reply.success(consumePendingTap())
            else -> reply.notImplemented()
        }
    }

    /** 单次 MethodChannel 调用的一次性回复：超时与重复回复都被吸收。 */
    inner class Reply(private val result: MethodChannel.Result) {
        private val replied = AtomicBoolean(false)

        /**
         * 原生侧超时后作废对应 generation；Dart 已收到 timeout，迟到回调不得
         * 再完成旧账号绑定。注册进入 bind 阶段时会替换为 bind token。
         */
        @Volatile
        var onTimeout: (() -> Unit)? = null

        private val timeout = Runnable {
            if (replied.compareAndSet(false, true)) {
                onTimeout?.invoke()
                result.error("timeout", "EMAS call timed out", null)
            }
        }
        init {
            mainHandler.postDelayed(timeout, TIMEOUT_MS)
        }

        fun success(value: Any?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.removeCallbacks(timeout)
                result.success(value)
            }
        }

        fun error(code: String, message: String?) {
            if (replied.compareAndSet(false, true)) {
                mainHandler.removeCallbacks(timeout)
                result.error(code, message, null)
            }
        }

        fun notImplemented() {
            if (replied.compareAndSet(false, true)) {
                mainHandler.removeCallbacks(timeout)
                result.notImplemented()
            }
        }
    }

    companion object {
        const val METHOD_CHANNEL = "pandora/emas_push"
        const val EVENT_CHANNEL = "pandora/emas_push/taps"
        const val CHANNEL_ID = "work_updates"
        const val CHANNEL_NAME = "工作通知"
        const val PREFERENCES_NAME = "pandora_emas_push"
        const val PENDING_TAP = "pending_tap"
        const val EXTRA_PAYLOAD = "pandora_emas_push_payload"
        private const val TIMEOUT_MS = 10_000L
        private const val TAG = "PandoraEmasPush"

        @Volatile
        private var instance: EmasPushBridge? = null

        fun initialize(context: Context): EmasPushBridge =
            instance ?: synchronized(this) {
                instance ?: EmasPushBridge(context.applicationContext).also { instance = it }
            }

        fun of(context: Context): EmasPushBridge = initialize(context)
    }
}
