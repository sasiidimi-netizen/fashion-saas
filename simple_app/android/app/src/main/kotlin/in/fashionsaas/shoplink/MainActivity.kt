package `in`.fashionsaas.shoplink

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Order pushes: the worker tags messages with channel "orders". Android 8+ files a push
        // for an unknown channel into a silent fallback channel, so create ours up front with
        // sound and heads-up. Created once; Android keeps it afterwards.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel("orders") == null) {
                nm.createNotificationChannel(
                    NotificationChannel("orders", "Orders", NotificationManager.IMPORTANCE_HIGH).apply {
                        description = "New orders and order updates"
                        enableVibration(true)
                    }
                )
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shopmate/update").setMethodCallHandler { call, result ->
            when (call.method) {
                // Android 8+: the user must allow this app to install packages once.
                "canInstall" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls())
                "openAllowSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        result.success(true)
                    } catch (e: Exception) { result.success(false) }
                }
                "install" -> {
                    try {
                        val f = File(call.argument<String>("path") ?: "")
                        val uri = FileProvider.getUriForFile(this, "$packageName.updates", f)
                        val i = Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(true)
                    } catch (e: Exception) { result.success(false) }
                }
                else -> result.notImplemented()
            }
        }
    }
}
