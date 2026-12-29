package bd.org.mousumi.mousumi_hrm

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Own class, so it cannot clash with the provider of another plugin. */
class UpdateFileProvider : FileProvider()

/** Opens Android's installer for an APK the app has downloaded and checked. */
fun registerAppUpdate(activity: Activity, messenger: BinaryMessenger) {
    MethodChannel(messenger, "mousumi/update").setMethodCallHandler { call, result ->
        try {
            when (call.method) {
                "allowed" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.O || activity.packageManager.canRequestPackageInstalls())
                "settings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}")))
                    }
                    result.success(null)
                }
                "install" -> {
                    val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", File(call.argument<String>("path")!!))
                    activity.startActivity(
                        Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: Exception) {
            result.error("update_failed", error.message, null)
        }
    }
}
