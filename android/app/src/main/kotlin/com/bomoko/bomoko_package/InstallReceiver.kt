package com.bomoko.bomoko_package

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap

/** Reçoit les résultats d'une session PackageInstaller et les renvoie à Flutter. */
class InstallReceiver : BroadcastReceiver() {

    companion object {
        /** sessionId -> résultat Flutter en attente */
        val pending = ConcurrentHashMap<Int, MethodChannel.Result>()
    }

    override fun onReceive(context: Context, intent: Intent) {
        val sessionId = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""

        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
            if (confirm != null) {
                confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(confirm)
            }
            return
        }

        val result = pending.remove(sessionId) ?: return
        result.success(mapOf("code" to status, "message" to message))
    }
}
