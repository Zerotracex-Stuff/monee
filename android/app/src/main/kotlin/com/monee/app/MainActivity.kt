package com.monee.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ResolveInfo
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.Settings
import android.view.WindowManager
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private var quickChannel: MethodChannel? = null
    private var pendingNotificationPermission: MethodChannel.Result? = null

    companion object {
        const val ACTION_QUICK_ADD = "com.monee.app.QUICK_ADD"
        const val ACTION_SCAN_PAY = "com.monee.app.SCAN_PAY"
        private const val REQUEST_NOTIFICATIONS = 9001
        private const val QUICK_PREFS = "monee_quick"
        private const val SECURITY_PREFS = "monee_security"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (getSharedPreferences(SECURITY_PREFS, MODE_PRIVATE).getBoolean("secure", false)) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        if (savedInstanceState == null) handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
        quickChannel?.invokeMethod("pendingChanged", null)
    }

    override fun onResume() {
        super.onResume()
        quickChannel?.invokeMethod("pendingChanged", null)
    }

    /** Saves a share-sheet text or launcher-shortcut request for Flutter to consume. */
    private fun handleIncomingIntent(intent: Intent?) {
        if (intent == null) return
        when {
            intent.action == Intent.ACTION_SEND && intent.type?.startsWith("text/") == true -> {
                val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
                if (text.isNotEmpty()) {
                    savePendingAction(mapOf("type" to "shared", "text" to text, "ts" to System.currentTimeMillis()))
                }
            }
            intent.action == ACTION_QUICK_ADD -> {
                savePendingAction(mapOf("type" to "add", "ts" to System.currentTimeMillis()))
            }
            intent.action == ACTION_SCAN_PAY -> {
                savePendingAction(mapOf("type" to "scan_pay", "ts" to System.currentTimeMillis()))
            }
        }
    }

    private fun savePendingAction(action: Map<String, Any?>) {
        val json = JSONObject()
        for ((key, value) in action) json.put(key, value)
        getSharedPreferences(QUICK_PREFS, MODE_PRIVATE).edit().putString("pending", json.toString()).apply()
    }

    private fun takePendingAction(): Map<String, Any?>? {
        val prefs = getSharedPreferences(QUICK_PREFS, MODE_PRIVATE)
        val raw = prefs.getString("pending", null) ?: return null
        prefs.edit().remove("pending").apply()
        return try {
            val json = JSONObject(raw)
            val map = HashMap<String, Any?>()
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                map[key] = json.get(key)
            }
            map
        } catch (e: Exception) {
            null
        }
    }

    private fun applySecureScreen(enabled: Boolean) {
        getSharedPreferences(SECURITY_PREFS, MODE_PRIVATE).edit().putBoolean("secure", enabled).apply()
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    private fun canBiometric(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return try {
            val manager = getSystemService(BiometricManager::class.java)
            manager?.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK) ==
                BiometricManager.BIOMETRIC_SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    private fun authenticateBiometric(title: String, subtitle: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || !canBiometric()) {
            result.success(false)
            return
        }
        val replied = AtomicBoolean(false)
        val reply: (Boolean) -> Unit = { value ->
            if (replied.compareAndSet(false, true)) result.success(value)
        }
        runOnUiThread {
            try {
                val executor = ContextCompat.getMainExecutor(this)
                val prompt = BiometricPrompt.Builder(this)
                    .setTitle(title)
                    .setSubtitle(subtitle)
                    // Biometric with the system PIN/pattern as fallback. No
                    // negative button is used, so no deprecated builder call.
                    .setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_WEAK or
                            BiometricManager.Authenticators.DEVICE_CREDENTIAL
                    )
                    .build()
                prompt.authenticate(
                    CancellationSignal(),
                    executor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(
                            authenticationResult: BiometricPrompt.AuthenticationResult?
                        ) {
                            reply(true)
                        }

                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) {
                            reply(false)
                        }

                        override fun onAuthenticationFailed() {
                            // A single scan did not match; the system prompt stays
                            // open so the person can try again or choose Use PIN.
                        }
                    }
                )
            } catch (e: Exception) {
                reply(false)
            }
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(NotificationManagerCompat.from(this).areNotificationsEnabled())
            return
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        pendingNotificationPermission?.success(false)
        pendingNotificationPermission = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationPermission?.success(granted)
            pendingNotificationPermission = null
        }
    }

    /** Apps that can open `upi://pay` links, one [ResolveInfo] per package. */
    @Suppress("DEPRECATION")
    private fun queryUpiActivities(): List<ResolveInfo> {
        val probes = listOf(
            Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay?pa=probe@upi")),
            Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay?pa=probe@upi")).apply {
                addCategory(Intent.CATEGORY_BROWSABLE)
            }
        )
        val byPackage = LinkedHashMap<String, ResolveInfo>()
        for (probe in probes) {
            val matches = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryIntentActivities(
                    probe,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
                )
            } else {
                packageManager.queryIntentActivities(probe, PackageManager.MATCH_DEFAULT_ONLY)
            }
            for (info in matches) {
                val pkg = info.activityInfo?.packageName ?: continue
                if (!byPackage.containsKey(pkg)) byPackage[pkg] = info
            }
        }
        return byPackage.values.toList()
    }

    /** Installed UPI apps with display names, for Monee's default-app picker. */
    private fun listUpiApps(): List<Map<String, String>> {
        val apps = ArrayList<Map<String, String>>()
        for (info in queryUpiActivities()) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (pkg == packageName) continue
            val label = try {
                info.loadLabel(packageManager)?.toString()?.trim().orEmpty()
            } catch (e: Exception) {
                ""
            }
            apps.add(mapOf("package" to pkg, "label" to label.ifEmpty { pkg }))
        }
        apps.sortBy { it["label"]?.lowercase().orEmpty() }
        return apps
    }

    /** Opens a preferred UPI app, or Android's UPI app chooser for a validated `upi://pay` link. */
    @Suppress("DEPRECATION")
    private fun openUpiPay(rawUri: String?, preferredPackage: String?, result: MethodChannel.Result) {
        if (rawUri.isNullOrBlank()) {
            result.success("invalid")
            return
        }
        val uri = try {
            Uri.parse(rawUri)
        } catch (e: Exception) {
            result.success("invalid")
            return
        }
        if (!"upi".equals(uri.scheme, ignoreCase = true) ||
            !"pay".equals(uri.host, ignoreCase = true) ||
            uri.getQueryParameter("pa").isNullOrBlank()
        ) {
            result.success("invalid")
            return
        }
        if (!preferredPackage.isNullOrBlank()) {
            try {
                startActivity(Intent(Intent.ACTION_VIEW, uri).setPackage(preferredPackage))
                result.success("started")
                return
            } catch (e: ActivityNotFoundException) {
                // The remembered app is gone or no longer handles UPI: fall back to the chooser.
            } catch (e: SecurityException) {
                // Same fallback when the preferred app cannot be launched from here.
            } catch (e: Exception) {
                // Same fallback for any other launch failure.
            }
        }
        val intent = Intent(Intent.ACTION_VIEW, uri)
        try {
            val probe = Intent(Intent.ACTION_VIEW, uri)
            val handlers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.queryIntentActivities(
                    probe,
                    PackageManager.ResolveInfoFlags.of(PackageManager.MATCH_DEFAULT_ONLY.toLong())
                )
            } else {
                packageManager.queryIntentActivities(probe, PackageManager.MATCH_DEFAULT_ONLY)
            }
            if (handlers.isNotEmpty()) {
                startActivity(Intent.createChooser(intent, "Pay with UPI app"))
                result.success("started")
                return
            }
            // Package visibility can hide installed UPI apps from this process on
            // Android 11+, so an empty query is not proof that nothing handles UPI.
            // Starting the implicit intent directly is resolved by the system: it
            // opens the only matching app or the system resolver, and throws
            // ActivityNotFoundException only when no app can handle it at all.
            startActivity(Intent(Intent.ACTION_VIEW, uri))
            result.success("started")
        } catch (e: ActivityNotFoundException) {
            result.success("no_app")
        } catch (e: Exception) {
            result.success("failed:${e.message ?: "unknown"}")
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // In-app APK updater
        MethodChannel(messenger, "monee/updater")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success("failed:missing_path")
                            return@setMethodCallHandler
                        }
                        val file = File(path)
                        if (!file.exists()) {
                            result.success("failed:missing_file")
                            return@setMethodCallHandler
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                val settings = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(settings)
                                result.success("permission_required")
                                return@setMethodCallHandler
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val install = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(install)
                            result.success("started")
                        } catch (e: Exception) {
                            result.success("failed:${e.message ?: "unknown"}")
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Biometric unlock and recents/screenshot privacy
        MethodChannel(messenger, "monee/security")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canAuthenticate" -> result.success(canBiometric())
                    "authenticate" -> {
                        val title = call.argument<String>("title") ?: "Unlock Monee"
                        val subtitle = call.argument<String>("subtitle") ?: "Confirm your fingerprint or face"
                        authenticateBiometric(title, subtitle, result)
                    }
                    "setSecureScreen" -> {
                        applySecureScreen(call.argument<Boolean>("enabled") ?: false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Local bill reminders
        MethodChannel(messenger, "monee/reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestNotificationPermission(result)
                    "sync" -> {
                        val reminders = call.argument<List<Map<String, Any?>>>("reminders") ?: emptyList()
                        ReminderScheduler.sync(this, reminders)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // UPI app handoff and app-settings shortcut for denied camera access
        MethodChannel(messenger, "monee/upi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openUpiPay" -> openUpiPay(call.argument<String>("uri"), call.argument<String>("package"), result)
                    "listUpiApps" -> result.success(listUpiApps())
                    "openAppSettings" -> {
                        try {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Share-to-Monee, launcher shortcut and home-screen widget bridge
        quickChannel = MethodChannel(messenger, "monee/quick").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPendingAction" -> result.success(takePendingAction())
                    "updateWidget" -> {
                        val label = call.argument<String>("label") ?: "Total balance"
                        val balance = call.argument<String>("balance") ?: "••••"
                        val subtitle = call.argument<String>("subtitle") ?: ""
                        val scanPayEnabled = call.argument<Boolean>("scanPayEnabled") ?: true
                        val accounts = call.argument<String>("accounts") ?: "[]"
                        getSharedPreferences(MoneeWidgets.PREFS, MODE_PRIVATE).edit()
                            .putString("label", label)
                            .putString("balance", balance)
                            .putString("subtitle", subtitle)
                            .putBoolean("scan_pay_enabled", scanPayEnabled)
                            .putString("accounts", accounts)
                            .apply()
                        MoneeWidgets.updateAll(this)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }
}
