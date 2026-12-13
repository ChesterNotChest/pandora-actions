package com.pandora.actions

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.ActivityCompat
import com.pandora.actions.push.EmasPushBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * 员工端唯一 Activity：附加 EMAS 推送桥（MethodChannel/EventChannel）与标准
 * `POST_NOTIFICATIONS` 运行时权限请求。保持 `singleTop`，推送点击复用同一实例，
 * `onNewIntent` 只补一次点击事件而不会重建页面。
 */
class MainActivity : FlutterActivity() {

    /** 等待系统权限结果的 Dart 回调；同一时刻最多一个。 */
    @Volatile
    private var pendingPermission: ((Boolean) -> Unit)? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        EmasPushBridge.of(applicationContext).permissionLauncher = { callback ->
            pendingPermission = callback
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQUEST_POST_NOTIFICATIONS,
                )
            } else {
                val current = pendingPermission
                pendingPermission = null
                current?.invoke(EmasPushBridge.of(applicationContext).notificationsEnabled())
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_POST_NOTIFICATIONS) return
        // 拒绝不弹第二次、不阻塞业务：结果只回传给等待中的一次调用。
        val callback = pendingPermission
        pendingPermission = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED &&
            EmasPushBridge.of(applicationContext).notificationsEnabled()
        callback?.invoke(granted)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EmasPushBridge.of(applicationContext).attach(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // 热启动：槽已由 receiver 持久化，这里只补一次事件，不重写/复活已消费的 payload。
        EmasPushBridge.of(applicationContext).deliverTapFrom(intent)
    }

    override fun onDestroy() {
        EmasPushBridge.of(applicationContext).permissionLauncher = null
        pendingPermission = null
        super.onDestroy()
    }

    private companion object {
        const val REQUEST_POST_NOTIFICATIONS = 4101
    }
}
