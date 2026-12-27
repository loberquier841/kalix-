package fr.tena.tena_budget

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.FileProvider
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// FlutterFragmentActivity (et non FlutterActivity) : requis par local_auth pour
// l'authentification biométrique (androidx.fragment.app.FragmentActivity).
class MainActivity : FlutterFragmentActivity() {
    companion object {
        const val NEW_EXPENSE = "fr.tena.tena_budget.NOUVELLE_DEPENSE"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Bloque les captures d'écran et masque l'aperçu dans les applications
        // récentes : soldes et transactions ne doivent pas y apparaître.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
        // Pas de reprise après rotation ou restauration : une seule fois.
        if (savedInstanceState == null) receive(intent)
    }

    // « Ouvrir avec KALIX » : même canal que sur macOS.
    private var channel: MethodChannel? = null
    private var pending: String? = null
    private var dartReady = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tena/macos")
        channel?.setMethodCallHandler { call, result ->
            if (call.method != "ready") return@setMethodCallHandler result.notImplemented()
            dartReady = true
            result.success(listOfNotNull(pending))
            pending = null
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kalix/systeme")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "share" -> result.success(
                        share(call.argument<String>("name"), call.argument<String>("content")))
                    "askNotifications" -> askNotifications(result)
                    "notify" -> {
                        show(call.argument<String>("title") ?: "")
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun share(name: String?, content: String?): Boolean {
        if (name == null || content == null) return false
        val dir = File(cacheDir, "partage")
        dir.deleteRecursively()
        dir.mkdirs()
        val file = File(dir, File(name).name)
        file.writeText(content)
        val uri = FileProvider.getUriForFile(this, "$packageName.partage", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/csv")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri("", uri)
        startActivity(Intent.createChooser(send, "Partager"))
        return true
    }

    private var permission: MethodChannel.Result? = null

    private fun askNotifications(result: MethodChannel.Result) {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED) {
            permission?.success(false)
            permission = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
        } else {
            result.success(manager.areNotificationsEnabled())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 41) return
        permission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        permission = null
    }

    private fun show(title: String) {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel("alertes", "Alertes", NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        manager.notify(title.hashCode(), Notification.Builder(this, "alertes")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("KALIX")
            .setContentText(title)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }

    override fun onStop() {
        super.onStop()
        // Le widget reprend le dernier total en quittant l'application.
        BalanceWidget.refresh(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
    }

    private fun receive(intent: Intent?) {
        if (intent?.action == NEW_EXPENSE) return deliver("action:depense")
        @Suppress("DEPRECATION")
        val uri = when (intent?.action) {
            Intent.ACTION_VIEW -> intent.data
            Intent.ACTION_SEND -> intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
            else -> null
        } ?: return
        // Seulement content:// : un chemin file:// pourrait viser nos données.
        if (uri.scheme != "content") return
        deliver(copyToCache(uri) ?: return)
    }

    private fun deliver(path: String) {
        if (dartReady) channel?.invokeMethod("open_file", mapOf("path" to path))
        else pending = path
    }

    private fun copyToCache(uri: Uri): String? = try {
        var name = "releve.csv"
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) name = it.getString(0) ?: name
        }
        // Nom seul : aucun dossier choisi par l'application émettrice.
        name = File(name).name.takeLast(80)
        val dir = File(cacheDir, "ouverture")
        dir.deleteRecursively()
        dir.mkdirs()
        val target = File(dir, name)
        var total = 0L
        contentResolver.openInputStream(uri)?.use { input ->
            target.outputStream().use { out ->
                val buffer = ByteArray(65536)
                while (true) {
                    val n = input.read(buffer)
                    if (n < 0) break
                    total += n
                    require(total <= 20L * 1024 * 1024)
                    out.write(buffer, 0, n)
                }
            }
        }
        if (total > 0) target.absolutePath else null
    } catch (e: Exception) {
        null
    }
}
