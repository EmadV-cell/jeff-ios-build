package ir.jefflab.app.jeff

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.SystemUpdate
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.FileProvider
import ir.jefflab.app.BuildConfig
import ir.jefflab.app.ui.jeff.JeffI18n
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.security.MessageDigest
import java.util.Locale

data class JeffMandatoryUpdateInfo(
    val version: String,
    val downloadUrl: String,
    val sizeBytes: Long,
    val sizeLabelFa: String,
    val sizeLabelEn: String,
    val sha256: String,
    val releaseNotes: String,
)

object JeffAutoUpdateManager {
    private const val PREFS = "jeff_auto_update_prefs_v1"
    private const val KEY_AUTO_CHECK = "auto_update_enabled"
    private const val FEED_URL = "https://jefflab.ir/api/v1/app/releases/latest"
    private const val WEBSITE_DOWNLOAD_URL = "https://jefflab.ir/#download"
    private val ALLOWED_HOSTS = setOf("jefflab.ir", "www.jefflab.ir", "api.jefflab.ir")
    private val HEX64_RE = Regex("^[a-f0-9]{64}$", RegexOption.IGNORE_CASE)
    private val VER_RE = Regex("^[vV]?(\\d+(?:\\.\\d+){0,3})$")

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    private val _autoCheckEnabled = MutableStateFlow(true)
    val autoCheckEnabled: StateFlow<Boolean> = _autoCheckEnabled.asStateFlow()

    private val _pendingUpdate = MutableStateFlow<JeffMandatoryUpdateInfo?>(null)
    val pendingUpdate: StateFlow<JeffMandatoryUpdateInfo?> = _pendingUpdate.asStateFlow()

    private val _latestVersion = MutableStateFlow<String?>(null)
    val latestVersion: StateFlow<String?> = _latestVersion.asStateFlow()

    private val _checking = MutableStateFlow(false)
    val checking: StateFlow<Boolean> = _checking.asStateFlow()

    private val _lastStatusMsg = MutableStateFlow<String?>(null)
    val lastStatusMsg: StateFlow<String?> = _lastStatusMsg.asStateFlow()

    private val _downloading = MutableStateFlow(false)
    val downloading: StateFlow<Boolean> = _downloading.asStateFlow()

    private val _progress = MutableStateFlow(0f)
    val progress: StateFlow<Float> = _progress.asStateFlow()

    private val _errorMsg = MutableStateFlow<String?>(null)
    val errorMsg: StateFlow<String?> = _errorMsg.asStateFlow()

    private val _readyApk = MutableStateFlow<File?>(null)
    val readyApk: StateFlow<File?> = _readyApk.asStateFlow()

    private val _dismissedForSession = MutableStateFlow(false)
    val dismissedForSession: StateFlow<Boolean> = _dismissedForSession.asStateFlow()

    @Volatile private var lastCheckMs: Long = 0L
    @Volatile private var prefsLoaded = false

    fun init(context: Context) {
        if (prefsLoaded) return
        prefsLoaded = true
        val enabled = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(KEY_AUTO_CHECK, true)
        _autoCheckEnabled.value = enabled
    }

    fun setAutoCheckEnabled(context: Context, enabled: Boolean) {
        prefsLoaded = true
        _autoCheckEnabled.value = enabled
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putBoolean(KEY_AUTO_CHECK, enabled).apply()
        if (enabled) checkForUpdate(context, force = true, manual = false)
    }

    fun isSafeUrl(raw: String): Boolean {
        return runCatching {
            val uri = URI(raw.trim())
            val scheme = uri.scheme?.lowercase(Locale.ROOT)
            val host = uri.host?.lowercase(Locale.ROOT)
            scheme == "https" && host != null && host in ALLOWED_HOSTS
        }.getOrDefault(false)
    }

    private fun parseVersionParts(raw: String): List<Int>? {
        val m = VER_RE.matchEntire(raw.trim()) ?: return null
        return m.groupValues[1].split('.').mapNotNull { it.toIntOrNull() }
    }

    fun compareVersions(a: String, b: String): Int {
        val pa = parseVersionParts(a) ?: listOf(0)
        val pb = parseVersionParts(b) ?: listOf(0)
        val n = maxOf(pa.size, pb.size)
        for (i in 0 until n) {
            val va = pa.getOrElse(i) { 0 }
            val vb = pb.getOrElse(i) { 0 }
            if (va != vb) return va.compareTo(vb)
        }
        return 0
    }

    fun showUpdatePopupNow() {
        _dismissedForSession.value = false
    }

    fun checkForUpdate(context: Context, force: Boolean = false, manual: Boolean = false) {
        init(context)
        if (!manual && !_autoCheckEnabled.value) return
        if (_checking.value) return
        val now = System.currentTimeMillis()
        if (!force && !manual && now - lastCheckMs < 60_000L && _pendingUpdate.value == null) return
        lastCheckMs = now
        val appCtx = context.applicationContext
        val isFa = JeffI18n.isPersian(appCtx)
        _checking.value = true
        if (manual) _lastStatusMsg.value = null

        scope.launch {
            try {
                val conn = (URL(FEED_URL).openConnection() as HttpURLConnection).apply {
                    connectTimeout = 10_000
                    readTimeout = 12_000
                    requestMethod = "GET"
                    setRequestProperty("Accept", "application/json")
                    setRequestProperty("Cache-Control", "no-store")
                    setRequestProperty("User-Agent", "JeffApp-Android/${BuildConfig.VERSION_NAME}")
                    instanceFollowRedirects = false
                }
                try {
                    if (conn.responseCode !in 200..299) {
                        if (manual) _lastStatusMsg.value = if (isFa) "خطا در ارتباط با سرور (${conn.responseCode})" else "Server error (${conn.responseCode})"
                        return@launch
                    }
                    val raw = conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText() }
                    val root = JSONObject(raw)
                    if (!root.optBoolean("ok", false)) return@launch
                    val andObj = root.optJSONObject("platforms")?.optJSONObject("android") ?: return@launch
                    val avail = andObj.optBoolean("available", false)
                    val srvVer = andObj.optString("version", "").trim()
                    val dlUrl = andObj.optString("url", "").trim()
                    if (srvVer.isNotEmpty()) _latestVersion.value = srvVer
                    if (!avail || srvVer.isEmpty() || !isSafeUrl(dlUrl)) {
                        if (manual) _lastStatusMsg.value = if (isFa) "نسخه جدیدی ثبت نشده است." else "No release available right now."
                        return@launch
                    }
                    val curVer = BuildConfig.VERSION_NAME
                    if (compareVersions(srvVer, curVer) > 0) {
                        _dismissedForSession.value = false
                        _pendingUpdate.value = JeffMandatoryUpdateInfo(
                            version = srvVer,
                            downloadUrl = dlUrl,
                            sizeBytes = andObj.optLong("size_bytes", 0L),
                            sizeLabelFa = andObj.optString("size_fa", ""),
                            sizeLabelEn = andObj.optString("size_en", ""),
                            sha256 = andObj.optString("sha256", "").trim().lowercase(Locale.ROOT),
                            releaseNotes = andObj.optString("release_notes", "").trim(),
                        )
                        _lastStatusMsg.value = if (isFa) "نسخه جدید $srvVer آماده است!" else "New version $srvVer is available!"
                    } else {
                        _pendingUpdate.value = null
                        _readyApk.value = null
                        _errorMsg.value = null
                        if (manual) _lastStatusMsg.value = if (isFa) "برنامه روی آخرین نسخه ($curVer) است." else "You're up to date (v$curVer)."
                    }
                } finally {
                    conn.disconnect()
                }
            } catch (_: Throwable) {
                if (manual) _lastStatusMsg.value = if (isFa) "اتصال به jefflab.ir برقرار نشد." else "Could not reach jefflab.ir."
            } finally {
                _checking.value = false
            }
        }
    }

    private fun openSafeConnection(startUrl: String): HttpURLConnection? {
        var cur = startUrl
        repeat(4) {
            if (!isSafeUrl(cur)) return null
            val conn = (URL(cur).openConnection() as HttpURLConnection).apply {
                connectTimeout = 20_000
                readTimeout = 120_000
                setRequestProperty("User-Agent", "JeffApp-Android/${BuildConfig.VERSION_NAME}")
                setRequestProperty("Accept", "application/vnd.android.package-archive, application/octet-stream, */*")
                instanceFollowRedirects = false
            }
            val code = conn.responseCode
            if (code in 301..308) {
                val loc = conn.getHeaderField("Location")
                conn.disconnect()
                if (loc.isNullOrBlank()) return null
                cur = URL(URL(cur), loc).toString()
            } else {
                return conn
            }
        }
        return null
    }

    private fun sha256Hex(file: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buf)
                if (n <= 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private fun verifyApkSignatureAndPackage(context: Context, apk: File): String? {
        val isFa = JeffI18n.isPersian(context)
        val pm = context.packageManager
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val archiveInfo = runCatching { pm.getPackageArchiveInfo(apk.absolutePath, flags) }.getOrNull()
            ?: return if (isFa) "فایل دانلودشده یک بسته معتبر APK نیست." else "Downloaded file is not a valid APK."
        if (archiveInfo.packageName != context.packageName) {
            return if (isFa) "شناسه بسته آپدیت با این برنامه مطابقت ندارد." else "Update package ID does not match this app."
        }
        val curInfo = runCatching { pm.getPackageInfo(context.packageName, flags) }.getOrNull() ?: return null
        val curSigs: Set<String>
        val newSigs: Set<String>
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            curSigs = curInfo.signingInfo?.apkContentsSigners?.map { it.toCharsString() }?.toSet().orEmpty()
            newSigs = archiveInfo.signingInfo?.apkContentsSigners?.map { it.toCharsString() }?.toSet().orEmpty()
        } else {
            curSigs = curInfo.signatures?.map { it.toCharsString() }?.toSet().orEmpty()
            newSigs = archiveInfo.signatures?.map { it.toCharsString() }?.toSet().orEmpty()
        }
        if (curSigs.isNotEmpty() && newSigs.isNotEmpty() && curSigs.intersect(newSigs).isEmpty()) {
            return if (isFa) {
                "کلید امضای نسخه جدید با نسخه فعلی متفاوت است؛ از دکمه «دانلود از سایت» استفاده کنید و پس از بکاپ یک‌بار نصب نمایید."
            } else {
                "The new release uses a different signing key. Download from the website and reinstall once after backing up."
            }
        }
        return null
    }

    fun startDownloadAndInstall(context: Context, info: JeffMandatoryUpdateInfo) {
        if (_downloading.value) return
        val appCtx = context.applicationContext
        val isFa = JeffI18n.isPersian(appCtx)

        val existing = _readyApk.value
        if (existing != null && existing.exists() && existing.length() > 0L) {
            if (launchInstaller(appCtx, existing)) return
        }

        _downloading.value = true
        _progress.value = 0f
        _errorMsg.value = null
        scope.launch {
            val dir = File(appCtx.filesDir, "updates").apply { mkdirs() }
            val tmp = File(dir, "jefflab-update.apk.tmp")
            val dst = File(dir, "jefflab-update.apk")
            try {
                if (!isSafeUrl(info.downloadUrl)) {
                    throw IllegalStateException(if (isFa) "لینک دانلود ناامن است." else "Untrusted download URL.")
                }
                val conn = openSafeConnection(info.downloadUrl)
                    ?: throw IllegalStateException(if (isFa) "اتصال امن به سرور برقرار نشد." else "Could not open secure download connection.")
                try {
                    if (conn.responseCode !in 200..299) {
                        throw IllegalStateException(if (isFa) "خطا در دریافت فایل (کد ${conn.responseCode})." else "Download failed (HTTP ${conn.responseCode}).")
                    }
                    val total = conn.contentLengthLong.takeIf { it > 0L } ?: info.sizeBytes
                    var got = 0L
                    conn.inputStream.use { input ->
                        tmp.outputStream().use { out ->
                            val buf = ByteArray(64 * 1024)
                            while (true) {
                                val r = input.read(buf)
                                if (r <= 0) break
                                out.write(buf, 0, r)
                                got += r
                                if (total > 0L) _progress.value = (got.toFloat() / total.toFloat()).coerceIn(0f, 1f)
                            }
                        }
                    }
                } finally {
                    conn.disconnect()
                }
                val head = ByteArray(4)
                val hn = tmp.inputStream().use { it.read(head) }
                if (hn < 4 || head[0] != 0x50.toByte() || head[1] != 0x4B.toByte() || head[2] != 0x03.toByte() || head[3] != 0x04.toByte()) {
                    throw IllegalStateException(if (isFa) "فایل دریافتی نامعتبر است." else "Downloaded file is corrupted.")
                }
                if (HEX64_RE.matches(info.sha256)) {
                    val actual = sha256Hex(tmp)
                    if (!actual.equals(info.sha256, ignoreCase = true)) {
                        throw IllegalStateException(if (isFa) "بررسی امنیتی SHA-256 ناموفق بود." else "Security SHA-256 verification failed.")
                    }
                }
                val pkgErr = verifyApkSignatureAndPackage(appCtx, tmp)
                if (pkgErr != null) throw IllegalStateException(pkgErr)
                if (dst.exists()) dst.delete()
                if (!tmp.renameTo(dst)) {
                    tmp.copyTo(dst, overwrite = true)
                    tmp.delete()
                }
                _readyApk.value = dst
                _progress.value = 1f
                withContext(Dispatchers.Main) { launchInstaller(appCtx, dst) }
            } catch (t: Throwable) {
                runCatching { if (tmp.exists()) tmp.delete() }
                _errorMsg.value = t.message ?: if (isFa) "خطا در دانلود آپدیت." else "Update download failed."
            } finally {
                _downloading.value = false
            }
        }
    }

    private fun launchInstaller(context: Context, apk: File): Boolean {
        val isFa = JeffI18n.isPersian(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            _errorMsg.value = if (isFa) {
                "لطفاً مجوز «نصب برنامه‌های ناشناس» را برای Jeff فعال کنید و دوباره دکمه نصب را بزنید."
            } else {
                "Please allow 'Install unknown apps' for Jeff, then tap Install again."
            }
            val sIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${context.packageName}")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            runCatching { context.startActivity(sIntent) }
            return false
        }
        return runCatching {
            val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apk)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        }.getOrElse {
            _errorMsg.value = if (isFa) "اجرای نصب‌کننده سیستم ناموفق بود؛ از سایت دانلود کنید." else "Could not launch installer; please download from website."
            false
        }
    }

    fun openWebsiteDownload(context: Context, url: String = WEBSITE_DOWNLOAD_URL) {
        val target = if (isSafeUrl(url)) url else WEBSITE_DOWNLOAD_URL
        runCatching {
            context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(target)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            })
        }
    }
}

@Composable
fun JeffMandatoryUpdateOverlay() {
    val info by JeffAutoUpdateManager.pendingUpdate.collectAsState()
    val dismissed by JeffAutoUpdateManager.dismissedForSession.collectAsState()
    val current = info ?: return
    if (dismissed) return
    val context = LocalContext.current
    val isFa = JeffI18n.isPersian(context)
    val downloading by JeffAutoUpdateManager.downloading.collectAsState()
    val progress by JeffAutoUpdateManager.progress.collectAsState()
    val err by JeffAutoUpdateManager.errorMsg.collectAsState()
    val ready by JeffAutoUpdateManager.readyApk.collectAsState()
    val sizeText = if (isFa) current.sizeLabelFa else current.sizeLabelEn

    Dialog(
        onDismissRequest = {},
        properties = DialogProperties(dismissOnBackPress = false, dismissOnClickOutside = false, usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(22.dp),
            color = MaterialTheme.colorScheme.surfaceContainerHigh,
            tonalElevation = 8.dp,
            modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp),
        ) {
            Column(modifier = Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Icon(Icons.Default.SystemUpdate, contentDescription = null, tint = MaterialTheme.colorScheme.onSurface, modifier = Modifier.size(26.dp))
                    Text(
                        text = if (isFa) "بروزرسانی جدید در دسترس است" else "Update Available",
                        fontSize = 17.sp, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.onSurface,
                    )
                }
                Text(
                    text = if (isFa) {
                        "نسخه جدید (${current.version}) منتشر شده است. برای ادامه استفاده ایمن، به آخرین نسخه بروزرسانی کنید." +
                            if (sizeText.isNotBlank()) "\nحجم: $sizeText" else ""
                    } else {
                        "Version ${current.version} is now available. Please update to continue using Jeff safely." +
                            if (sizeText.isNotBlank()) "\nSize: $sizeText" else ""
                    },
                    fontSize = 13.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant, lineHeight = 20.sp,
                )
                if (current.releaseNotes.isNotBlank()) {
                    Text(
                        text = current.releaseNotes,
                        fontSize = 12.5.sp, color = MaterialTheme.colorScheme.onSurface,
                        modifier = Modifier.fillMaxWidth()
                            .background(MaterialTheme.colorScheme.onSurface.copy(alpha = 0.06f), RoundedCornerShape(12.dp))
                            .padding(12.dp),
                    )
                }
                if (downloading) {
                    LinearProgressIndicator(progress = { progress.coerceIn(0f, 1f) }, modifier = Modifier.fillMaxWidth().height(6.dp))
                    Text("${(progress * 100).toInt()}%", fontSize = 12.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (!err.isNullOrBlank()) {
                    Text(err.orEmpty(), fontSize = 12.sp, color = MaterialTheme.colorScheme.error)
                }
                Button(
                    onClick = { JeffAutoUpdateManager.startDownloadAndInstall(context, current) },
                    enabled = !downloading,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    if (downloading) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                        Spacer(Modifier.width(8.dp))
                    }
                    Text(
                        when {
                            downloading -> if (isFa) "در حال دانلود امن..." else "Downloading..."
                            ready != null -> if (isFa) "نصب نسخه ${current.version}" else "Install v${current.version}"
                            else -> if (isFa) "دانلود و نصب مستقیم" else "Download & Install"
                        },
                        fontWeight = FontWeight.SemiBold,
                    )
                }
                OutlinedButton(
                    onClick = { JeffAutoUpdateManager.openWebsiteDownload(context) },
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(if (isFa) "دانلود از سایت (jefflab.ir)" else "Download from Website")
                }
            }
        }
    }
}

@Composable
fun JeffUpdatesSettingsDialog(onDismiss: () -> Unit) {
    val context = LocalContext.current
    val isFa = JeffI18n.isPersian(context)
    val autoOn by JeffAutoUpdateManager.autoCheckEnabled.collectAsState()
    val checking by JeffAutoUpdateManager.checking.collectAsState()
    val latest by JeffAutoUpdateManager.latestVersion.collectAsState()
    val pending by JeffAutoUpdateManager.pendingUpdate.collectAsState()
    val statusMsg by JeffAutoUpdateManager.lastStatusMsg.collectAsState()

    Dialog(onDismissRequest = onDismiss) {
        Surface(shape = RoundedCornerShape(20.dp), color = MaterialTheme.colorScheme.surfaceContainerHigh, modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(if (isFa) "بروزرسانی‌ها (Updates)" else "Updates", fontSize = 17.sp, fontWeight = FontWeight.Bold)
                Text(
                    if (isFa) "نسخه فعلی: ${BuildConfig.VERSION_NAME}" + (latest?.let { "\nآخرین نسخه روی سرور: $it" } ?: "")
                    else "Current version: ${BuildConfig.VERSION_NAME}" + (latest?.let { "\nLatest on server: $it" } ?: ""),
                    fontSize = 13.sp, color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(if (isFa) "بررسی خودکار آپدیت" else "Auto-Updates", fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                        Text(if (isFa) "بررسی خودکار نسخه جدید از jefflab.ir" else "Automatically check jefflab.ir for updates", fontSize = 11.5.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    Switch(checked = autoOn, onCheckedChange = { JeffAutoUpdateManager.setAutoCheckEnabled(context, it) })
                }
                if (!statusMsg.isNullOrBlank()) {
                    Text(statusMsg.orEmpty(), fontSize = 12.5.sp, color = MaterialTheme.colorScheme.onSurface)
                }
                Button(
                    onClick = { JeffAutoUpdateManager.checkForUpdate(context, force = true, manual = true) },
                    enabled = !checking,
                    shape = RoundedCornerShape(12.dp),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    if (checking) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp)
                        Spacer(Modifier.width(8.dp))
                    }
                    Text(if (checking) (if (isFa) "در حال بررسی..." else "Checking...") else (if (isFa) "بررسی نسخه جدید" else "Check for Updates"))
                }
                pending?.let { p ->
                    OutlinedButton(
                        onClick = {
                            onDismiss()
                            JeffAutoUpdateManager.showUpdatePopupNow()
                        },
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(if (isFa) "نصب نسخه ${p.version}" else "Update to v${p.version}")
                    }
                }
                TextButton(onClick = onDismiss, modifier = Modifier.align(Alignment.End)) {
                    Text(if (isFa) "بستن" else "Close")
                }
            }
        }
    }
}
